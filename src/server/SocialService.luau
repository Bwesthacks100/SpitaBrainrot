--!strict
-- Wires SocialLogic to the game. One validated, rate-limited `SocialRequest(action, a, b)`:
--  sync, optIn(bool), visitsOpen(bool), invite(userId), accept, decline, offer(ids), approve(rev), unapprove,
--  cancel, gift(userId, itemId), claim(mailId), visit(userId), board(id).
-- Trades and gifts move creatures between two profiles with the durable protocol in SocialLogic
-- (prepare on both -> save -> decide -> apply once per owner -> save); an interrupted transfer is
-- reconciled when either player is next seen. The client only names ids; every rule runs here.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))
local Util = require(Shared:WaitForChild("Util"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyLogic = require(script.Parent:WaitForChild("EconomyLogic"))
local SocialLogic = require(script.Parent:WaitForChild("SocialLogic"))

local SocialService = {}

local S = Config.Social
local limiter = Util.newRateLimiter(S.SocialRateCount, S.SocialRateWindow)
local sessions: { [string]: SocialLogic.Session } = {}
local activeOf: { [number]: string } = {} -- userId -> id of the live session
local committing: { [string]: boolean } = {}
local lastGift: { [number]: number } = {}
local lastVisit: { [number]: number } = {}
local alerts: { { kind: string, text: string } } = {}
local hooks: { busy: (Player) -> boolean, changed: (Player) -> (), baseSpawn: (Player) -> BasePart? } = {
	busy = function() return false end, changed = function() end, baseSpawn = function() return nil end,
}

local ACTIONS = {
	sync = true, optIn = true, visitsOpen = true, invite = true, accept = true, decline = true, offer = true, approve = true, unapprove = true,
	cancel = true, gift = true, claim = true, visit = true, board = true,
}

local function ctx(): SocialLogic.Ctx
	return { now = os.time(), newId = function()
		return HttpService:GenerateGUID(false)
	end }
end

local function clock(): number
	return workspace:GetServerTimeNow()
end

local function reply(player: Player, action: string, ok: boolean, reason: string?, data: any?)
	Remotes.get("SocialReply"):FireClient(player, action, ok, reason, data)
end

local function usable(player: Player): any
	local profile = DataService.get(player)
	if profile and not DataService.isReadOnly(player) then
		return profile
	end
	return nil
end

-- ---- snapshots ----

local function incomeOf(profile: any): number
	return EconomyLogic.totalRate(profile)
end

local function statsOf(player: Player): { [string]: number }?
	local profile = DataService.get(player)
	return if profile then SocialMath.stats(profile, incomeOf(profile)) else nil
end

local function tradeView(s: SocialLogic.Session, player: Player): { [string]: any }
	local uid = player.UserId
	local otherId = SocialLogic.partnerOf(s, uid)
	local other = Players:GetPlayerByUserId(otherId)
	local mine, theirs = DataService.get(player), if other then DataService.get(other) else nil
	local function views(profile: any, ids: { string }): { any }
		local out = {}
		for _, id in ids do
			for _, item in if profile then profile.inventory else {} do
				if item.id == id then
					table.insert(out, SocialMath.itemView(item))
				end
			end
		end
		return out
	end
	return {
		id = s.id, state = s.state, reason = s.reason, rev = s.rev, incoming = s.state == "invited" and s.b == uid,
		partner = { userId = otherId, name = if other then other.DisplayName else "Player" },
		mine = views(mine, s.offers[uid]), theirs = views(theirs, s.offers[otherId]),
		myApproved = s.approved[uid], theirApproved = s.approved[otherId], countdownEnd = s.countdownEnd, now = clock(),
	}
end

function SocialService.snapshot(player: Player): { [string]: any }?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local mail = {}
	for _, m in profile.mailbox do
		table.insert(mail, { id = m.id, fromName = m.fromName, at = m.at, item = SocialMath.itemView(m.item) })
	end
	local stats = SocialMath.stats(profile, incomeOf(profile))
	local items = {}
	for _, item in profile.inventory do
		local v = SocialMath.itemView(item)
		v.block = SocialMath.blockReason(profile, item)
		table.insert(items, v)
	end
	local sid = activeOf[player.UserId]
	local s = if sid then sessions[sid] else nil
	local pending = 0
	for _ in profile.transfers do
		pending += 1
	end
	return {
		optIn = profile.social.tradeOptIn, visitsOpen = profile.social.visitsOpen, mailbox = mail, records = profile.records,
		achievements = SocialMath.achievementList(profile, stats), trade = if s then tradeView(s, player) else nil,
		friendsLuck = player:GetAttribute("FriendsLuck") or 0, pendingTransfers = pending, alerts = alerts,
		log = profile.trades.log, items = items,
	}
end

function SocialService.hasTradeOffer(player: Player): boolean
	local sid = activeOf[player.UserId]
	local s = if sid then sessions[sid] else nil
	local profile = DataService.get(player)
	return s ~= nil and profile ~= nil and SocialLogic.hasTradeOffer(s, player.UserId, profile)
end

function SocialService.sync(player: Player)
	local snap = SocialService.snapshot(player)
	if snap then
		Remotes.get("SocialSync"):FireClient(player, snap)
		player:SetAttribute("TradeOpen", snap.optIn)
	end
end

local function syncSession(s: SocialLogic.Session)
	for _, uid in { s.a, s.b } do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			SocialService.sync(p)
		end
	end
end

-- Forgets the session, then tells both players how it ended (the reply carries the reason).
local function release(s: SocialLogic.Session, ok: boolean?)
	for _, uid in { s.a, s.b } do
		if activeOf[uid] == s.id then
			activeOf[uid] = nil
		end
	end
	committing[s.id] = nil
	sessions[s.id] = nil
	for _, uid in { s.a, s.b } do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			SocialService.sync(p)
			Remotes.get("SocialReply"):FireClient(p, "trade", ok == true, s.reason, nil)
		end
	end
end

local function finish(s: SocialLogic.Session, reason: string)
	if SocialLogic.isLive(s) then
		SocialLogic.cancel(s, s.a, reason)
	end
	release(s)
end

-- ---- announcements ----

local function announceLocal(kind: string, text: string, data: any?)
	table.insert(alerts, { kind = kind, text = text })
	while #alerts > S.AnnounceMax do
		table.remove(alerts, 1)
	end
	Remotes.get("SocialAnnounce"):FireAllClients(kind, text, data)
end

function SocialService.announce(kind: string, text: string, data: any?)
	announceLocal(kind, text, data)
end

local function announceGlobal(text: string, data: any)
	pcall(function()
		MessagingService:PublishAsync(S.GlobalTopic, { job = game.JobId, text = text, data = data })
	end)
end

-- ---- durable transfers ----

local function saveBoth(a: Player, b: Player): boolean
	local okA = DataService.save(a)
	local okB = DataService.save(b)
	return okA and okB
end

-- Moves creatures between two owners. `specA` / `specB` describe what each side gives and gets.
-- Returns ok or the reason it did not happen; nothing moves unless both recovery records are saved.
local function transfer(pa: Player, pb: Player, specA: SocialLogic.Spec, specB: SocialLogic.Spec): (boolean, string?)
	local profA, profB = usable(pa), usable(pb)
	if not profA or not profB then
		return false, "read_only"
	end
	local txn = specA.txn
	local c = ctx()
	local ra = SocialLogic.prepare(profA, specA, c.now)
	if not ra.ok then
		return false, ra.reason
	end
	local rb = SocialLogic.prepare(profB, specB, c.now)
	if not rb.ok then
		SocialLogic.rollback(profA, txn)
		return false, rb.reason
	end
	local function undo(reason: string): (boolean, string?)
		SocialLogic.rollback(profA, txn)
		SocialLogic.rollback(profB, txn)
		saveBoth(pa, pb) -- best effort: a record that stays in a store is rolled back after the timeout
		return false, reason
	end
	if not saveBoth(pa, pb) then
		return undo("save_failed")
	end
	local d = SocialLogic.decide(profA, txn, os.time())
	if not d.ok then
		return undo(d.reason or "too_late")
	end
	-- From here the commit is decided: it is only ever rolled forward, never back. If this save
	-- fails the decision stays in memory and the next autosave (or the partner's reconcile) finishes it.
	DataService.save(pa)
	c.now = os.time()
	local aa = SocialLogic.apply(profA, txn, c)
	local ab = SocialLogic.apply(profB, txn, c)
	DataService.markDirty(pa)
	DataService.markDirty(pb)
	DataService.save(pa)
	DataService.save(pb)
	if not aa.ok or not ab.ok then
		warn(("[Spit] transfer %s applied with problems (%s / %s); it will be reconciled"):format(txn, tostring(aa.reason), tostring(ab.reason)))
	end
	return true, nil
end

local checkAchievementsFor: ({ Player }) -> ()

local function commitTrade(s: SocialLogic.Session)
	if committing[s.id] then
		return
	end
	committing[s.id] = true
	local pa, pb = Players:GetPlayerByUserId(s.a), Players:GetPlayerByUserId(s.b)
	local profA, profB = if pa then usable(pa) else nil, if pb then usable(pb) else nil
	if not pa or not pb or not profA or not profB then
		return finish(s, "left")
	end
	local v = SocialLogic.validate(s, profA, profB)
	if not v.ok then
		-- something changed under the offers: back to the open trade, approvals cleared
		s.approved[s.a], s.approved[s.b], s.countdownEnd, s.state = false, false, 0, "open"
		s.rev += 1
		s.touchedAt = clock()
		committing[s.id] = nil
		syncSession(s)
		reply(pa, "trade", false, v.reason)
		reply(pb, "trade", false, v.reason)
		return
	end
	local txn = HttpService:GenerateGUID(false)
	local function view(items: { string }, p: any): { any }
		local out = {}
		for _, id in items do
			for _, it in p.inventory do
				if it.id == id then
					table.insert(out, it)
				end
			end
		end
		return out
	end
	local giveA, giveB = s.offers[s.a], s.offers[s.b]
	local getA, getB = view(giveB, profB), view(giveA, profA)
	local ok, reason = transfer(pa, pb,
		{ txn = txn, partner = s.b, kind = "trade", give = giveA, get = getA, deliver = "inventory", note = "", fromName = pb.DisplayName },
		{ txn = txn, partner = s.a, kind = "trade", give = giveB, get = getB, deliver = "inventory", note = "", fromName = pa.DisplayName })
	if ok then
		s.state, s.reason = "done", "done"
	else
		s.state, s.reason = "closed", reason
	end
	release(s, ok)
	for _, p in { pa, pb } do
		hooks.changed(p)
	end
	checkAchievementsFor({ pa, pb })
end

-- Finishes or rolls back transfers a profile still carries (a crash, a failed save, a rejoin).
function SocialService.reconcile(player: Player)
	local profile = DataService.get(player)
	if not profile or DataService.isReadOnly(player) or next(profile.transfers) == nil then
		return
	end
	local function lookup(partnerId: number, txn: string): string
		local other = Players:GetPlayerByUserId(partnerId)
		local online: any = if other then DataService.get(other) else nil
		local readOnly = other == nil or DataService.isReadOnly(other)
		local peeked: any = nil
		if online == nil or readOnly then
			peeked = DataService.peek(partnerId)
		end
		return SocialLogic.lookupState(online, readOnly, peeked, txn)
	end
	local done = SocialLogic.reconcile(profile, lookup, ctx())
	local any = false
	for _, what in done do
		if what == "applied" or what == "rolledback" then
			any = true
		end
	end
	if any then
		DataService.markDirty(player)
		DataService.save(player)
		SocialService.sync(player)
		hooks.changed(player)
	end
end

-- ---- achievements and records ----

-- Pays every achievement just reached, once each (the profile flags it). A read-only profile earns nothing: it would
-- not be saved, and the next saved session pays it from the same records. Returns what was paid.
local function checkAchievements(player: Player): { any }
	local profile = DataService.get(player)
	if not profile or DataService.isReadOnly(player) then
		return {}
	end
	local stats = SocialMath.stats(profile, incomeOf(profile))
	local got = SocialLogic.checkAchievements(profile, stats, os.time())
	if #got == 0 then
		return got
	end
	DataService.markDirty(player)
	for _, a in got do
		Remotes.get("SocialAnnounce"):FireClient(player, "achievement", ("Achievement: %s (+$%d)%s"):format(a.name, a.reward, if a.title then ", title " .. a.title else ""), a)
	end
	SocialService.sync(player)
	hooks.changed(player)
	return got
end
SocialService.checkAchievements = checkAchievements

checkAchievementsFor = function(players: { Player })
	for _, p in players do
		checkAchievements(p)
	end
end

-- ---- leaderboards ----

export type BoardBackend = {
	set: (boardId: string, userId: number, score: number) -> boolean,
	top: (boardId: string, n: number) -> { SocialMath.Entry }?,
}

-- Display names of stored entries, looked up once per user per server: a top 100 refreshed every minute would
-- otherwise make 100 web calls per board per refresh (ASK-54).
local nameCache: { [number]: string } = {}
local function names(userId: number): string
	local known = nameCache[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and type(name) == "string" then
		nameCache[userId] = name
		return name
	end
	return "Player " .. userId
end

local function realBoards(): BoardBackend
	local stores: { [string]: OrderedDataStore? } = {}
	local function store(id: string): OrderedDataStore?
		if stores[id] == nil then
			local dev = game:GetService("RunService"):IsStudio() or game.PlaceId == 0
			local ok, s = pcall(function()
				return DataStoreService:GetOrderedDataStore(S.BoardStoreName .. (if dev then Config.Data.DevSuffix else "") .. "_" .. id)
			end)
			stores[id] = if ok then s else nil
		end
		return stores[id]
	end
	return {
		set = function(id, userId, score)
			local st = store(id)
			if not st then
				return false
			end
			return (pcall(function()
				st:UpdateAsync(tostring(userId), function(old)
					if old ~= nil and old >= score then
						return nil -- boards keep the best ever reached
					end
					return score
				end)
			end))
		end,
		top = function(id, n)
			local st = store(id)
			if not st then
				return nil
			end
			local ok, page = pcall(function()
				return st:GetSortedAsync(false, n):GetCurrentPage()
			end)
			if not ok then
				return nil
			end
			local out = {}
			for _, row in page do
				local uid = tonumber(row.key)
				if uid then
					table.insert(out, { userId = uid, name = names(uid), score = row.value })
				end
			end
			return out
		end,
	}
end

local boards: BoardBackend? = nil
local boardCache: { [string]: { at: number, entries: { SocialMath.Entry } } } = {}
local pushed: { [number]: { [string]: number } } = {}

function SocialService.setBoardBackend(b: BoardBackend?)
	boards = b
	boardCache = {}
	pushed = {}
end

local function liveEntries(boardId: string): { SocialMath.Entry }
	local def = SocialMath.boardById(boardId)
	local out = {}
	for _, p in Players:GetPlayers() do
		local stats = statsOf(p)
		if stats and def then
			table.insert(out, { userId = p.UserId, name = p.DisplayName, score = SocialMath.boardScore(stats[def.Stat]) })
		end
	end
	return out
end

-- Pushes every online player's current scores (only the ones that rose).
function SocialService.pushBoards()
	local b = boards or realBoards()
	boards = b
	for _, p in Players:GetPlayers() do
		local stats = statsOf(p)
		if stats and not DataService.isReadOnly(p) then
			local mine = pushed[p.UserId] or {}
			pushed[p.UserId] = mine
			for _, def in S.Boards do
				local score = SocialMath.boardScore(stats[def.Stat])
				if score > (mine[def.Id] or 0) then
					if b.set(def.Id, p.UserId, score) then
						mine[def.Id] = score
					end
				end
			end
		end
	end
end

-- The best of the stored board and the players here right now, cached for BoardRefreshSeconds.
function SocialService.board(boardId: string): { SocialMath.Entry }
	local b = boards or realBoards()
	boards = b
	local c = boardCache[boardId]
	if not c or os.clock() - c.at > S.BoardRefreshSeconds then
		local stored = b.top(boardId, S.BoardTop) or {}
		c = { at = os.clock(), entries = stored }
		boardCache[boardId] = c
	end
	return SocialMath.merge(c.entries, liveEntries(boardId), S.BoardTop)
end

-- ---- player list and the plaza board (ASK-54) ----

-- Keeps "leaderstats" (the player list) on the Config.Social.Leaderstats stats. Called on join and on every sync.
function SocialService.leaderstats(player: Player)
	local stats = statsOf(player)
	if not stats then
		return
	end
	local folder = player:FindFirstChild("leaderstats")
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = player
		folder = f
	end
	for i, def in S.Leaderstats do
		local iv = (folder :: Instance):FindFirstChild(def.Label) :: IntValue?
		if not iv then
			local made = Instance.new("IntValue")
			made.Name = def.Label
			made:SetAttribute("Order", i)
			made.Parent = folder
			iv = made
		end
		local value = iv :: IntValue
		value.Value = SocialMath.boardScore(stats[def.Stat])
	end
end

-- One row of the plaza board: "1. Name   12.3K".
function SocialService.boardRow(rank: number, e: SocialMath.Entry): string
	return ("%d. %s   %s"):format(rank, e.name, EconomyText.abbrev(e.score))
end

-- Writes headline board `index` (1..HeadlineBoards) onto the plaza Rankings board. Returns the board id written.
function SocialService.showOnRankingsBoard(index: number): string?
	local lobby = workspace:FindFirstChild("Lobby")
	local board = lobby and lobby:FindFirstChild("RankingsBoard")
	local gui = board and board:FindFirstChild("Gui")
	local list = gui and gui:FindFirstChild("List")
	local def = S.Boards[index]
	if not (gui and list and def) then
		return nil
	end
	local entries = SocialService.board(def.Id)
	local title = gui:FindFirstChild("Title") :: TextLabel?
	if title then
		title.Text = ("TOP %d  -  %s"):format(S.BoardTop, def.Name:upper())
	end
	for i = 1, S.BoardTop do
		local row = list:FindFirstChild("Row" .. i) :: TextLabel?
		if row then
			local e = entries[i]
			row.Text = if e then SocialService.boardRow(i, e) else ""
			row.Visible = e ~= nil
		end
	end
	-- Only filled rows take room, so a short board does not scroll through empty ones.
	local frame = list :: ScrollingFrame
	frame.CanvasSize = UDim2.fromOffset(0, math.max(1, #entries) * Config.RankingsBoard.RankBoardRowPx)
	return def.Id
end

-- ---- requests ----

local function friendsInServer(player: Player): number
	local n = 0
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(function()
				return player:IsFriendsWith(other.UserId)
			end)
			if ok and isFriend then
				n += 1
			end
		end
	end
	return n
end

local function refreshFriends()
	for _, p in Players:GetPlayers() do
		p:SetAttribute("FriendsLuck", SocialMath.friendsLuck(friendsInServer(p)))
	end
end

local function target(a: any, player: Player): Player?
	if type(a) ~= "number" or a ~= math.floor(a) then
		return nil
	end
	local t = Players:GetPlayerByUserId(a)
	return if t and t ~= player then t else nil
end

local function handle(player: Player, action: string, a: any, b: any)
	local profile = usable(player)
	if action == "sync" then
		return SocialService.sync(player)
	end
	if action == "board" then
		local def = SocialMath.boardById(a)
		if not def then
			return reply(player, action, false, "bad_board")
		end
		return reply(player, action, true, nil, { id = def.Id, entries = SocialService.board(def.Id) })
	end
	if not profile then
		return reply(player, action, false, "no_profile")
	end
	local uid = player.UserId
	local sid = activeOf[uid]
	local s = if sid then sessions[sid] else nil
	if action == "optIn" then
		if type(a) ~= "boolean" then
			return reply(player, action, false, "bad_value")
		end
		profile.social.tradeOptIn = a
		DataService.markDirty(player)
		if not a and s then
			finish(s, "opted_out")
		end
		SocialService.sync(player)
		return reply(player, action, true)
	elseif action == "visitsOpen" then
		if type(a) ~= "boolean" then
			return reply(player, action, false, "bad_value")
		end
		profile.social.visitsOpen = a
		DataService.markDirty(player)
		SocialService.sync(player)
		return reply(player, action, true)
	elseif action == "claim" then
		if hooks.busy(player) then
			return reply(player, action, false, "run_active")
		end
		local r = SocialLogic.claim(profile, a, ctx())
		if r.ok then
			DataService.markDirty(player)
			SocialService.sync(player)
			hooks.changed(player)
		end
		return reply(player, action, r.ok, r.reason)
	elseif action == "visit" then
		local t = target(a, player)
		local tp = if t then usable(t) else nil
		if not t or not tp then
			return reply(player, action, false, "unknown_player")
		end
		if hooks.busy(player) then
			return reply(player, action, false, "run_active")
		end
		if os.clock() - (lastVisit[uid] or -1e9) < S.VisitCooldownSeconds then
			return reply(player, action, false, "cooldown")
		end
		local spawn = hooks.baseSpawn(t)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not spawn or not root then
			return reply(player, action, false, "unavailable")
		end
		local v = SocialLogic.visit(profile, tp)
		if not v.ok then
			return reply(player, action, false, v.reason)
		end
		lastVisit[uid] = os.clock()
		local toPlaza = (Config.World.PlazaCenter - spawn.Position) * Vector3.new(1, 0, 1)
		local at = spawn.Position + toPlaza.Unit * S.VisitStandoff + Vector3.new(0, 4, 0)
		root.CFrame = CFrame.lookAt(at, Vector3.new(spawn.Position.X, at.Y, spawn.Position.Z))
		DataService.markDirty(player)
		DataService.markDirty(t)
		checkAchievements(t)
		SocialService.sync(t)
		return reply(player, action, true)
	elseif action == "gift" then
		local t = target(a, player)
		local tp = if t then usable(t) else nil
		if not t or not tp then
			return reply(player, action, false, "unknown_player")
		end
		if not tp.social.tradeOptIn then
			return reply(player, action, false, "not_opted_in")
		end
		if hooks.busy(player) then
			return reply(player, action, false, "run_active")
		end
		if os.clock() - (lastGift[uid] or -1e9) < S.GiftCooldownSeconds then
			return reply(player, action, false, "cooldown")
		end
		if type(b) ~= "string" then
			return reply(player, action, false, "unknown_item")
		end
		local item: any = nil
		for _, it in profile.inventory do
			if it.id == b then
				item = it
			end
		end
		if not item then
			return reply(player, action, false, "unknown_item")
		end
		lastGift[uid] = os.clock()
		local txn = HttpService:GenerateGUID(false)
		local ok, reason = transfer(player, t,
			{ txn = txn, partner = t.UserId, kind = "gift", give = { item.id }, get = {}, deliver = "mailbox", note = "", fromName = player.DisplayName },
			{ txn = txn, partner = uid, kind = "gift", give = {}, get = { item }, deliver = "mailbox", note = "", fromName = player.DisplayName })
		if ok then
			checkAchievements(player)
			SocialService.sync(player)
			SocialService.sync(t)
			hooks.changed(player)
			Remotes.get("SocialAnnounce"):FireClient(t, "gift", player.DisplayName .. " sent you a creature - check your mailbox", nil)
		end
		return reply(player, action, ok, reason)
	elseif action == "invite" then
		local t = target(a, player)
		local tp = if t then usable(t) else nil
		if not t or not tp then
			return reply(player, action, false, "unknown_player")
		end
		if s or activeOf[t.UserId] then
			return reply(player, action, false, "busy")
		end
		if hooks.busy(player) or hooks.busy(t) then
			return reply(player, action, false, "run_active")
		end
		local ns, why = SocialLogic.invite(HttpService:GenerateGUID(false), profile, tp, uid, t.UserId, clock())
		if not ns then
			return reply(player, action, false, why)
		end
		sessions[ns.id] = ns
		activeOf[uid], activeOf[t.UserId] = ns.id, ns.id
		syncSession(ns)
		return reply(player, action, true)
	end
	-- everything below acts on the player's live trade
	if not s then
		return reply(player, action, false, "no_trade")
	end
	if committing[s.id] then
		return reply(player, action, false, "busy")
	end
	local r: SocialLogic.Result
	local t = clock()
	if action == "accept" then
		r = SocialLogic.accept(s, uid, t)
	elseif action == "decline" then
		r = SocialLogic.decline(s, uid)
	elseif action == "cancel" then
		r = SocialLogic.cancel(s, uid, "cancelled")
	elseif action == "offer" then
		r = SocialLogic.setOffer(s, uid, profile, a, t)
	elseif action == "approve" then
		r = SocialLogic.approve(s, uid, a, t)
	else -- unapprove
		r = SocialLogic.unapprove(s, uid, t)
	end
	if r.ok and s.state == "closed" then
		release(s)
	elseif r.ok then
		syncSession(s)
	end
	reply(player, action, r.ok, r.reason)
end

-- ---- events from the rest of the game ----

local function describe(item: any): string
	return (if item.mutation and item.mutation ~= "Normal" then item.mutation .. " " else "") .. item.creature
end

local function onResolved(player: Player, outcome: string, item: any?)
	if outcome == "success" and item then
		local level = SocialMath.alertLevel(item.rarity)
		if level then
			local text = ("%s found %s (%s)!"):format(player.DisplayName, describe(item), item.rarity)
			announceLocal("find", text, { rarity = item.rarity })
			if level == "global" then
				announceGlobal(text, { rarity = item.rarity })
			end
		end
	end
	checkAchievements(player)
	SocialService.sync(player)
end

function SocialService.onJoin(player: Player)
	SocialService.reconcile(player)
	SocialService.sync(player)
	SocialService.leaderstats(player)
	task.spawn(function()
		player:SetAttribute("FriendsLuck", SocialMath.friendsLuck(friendsInServer(player)))
	end)
end

function SocialService.start(h: { busy: (Player) -> boolean, changed: (Player) -> (), baseSpawn: (Player) -> BasePart? }, chase: { listen: ((Player, any, any) -> ()) -> () })
	hooks = h
	chase.listen(onResolved)
	Remotes.get("SocialRequest").OnServerEvent:Connect(function(player, action: any, a: any, b: any)
		if type(action) ~= "string" or not ACTIONS[action] or not limiter:allow(player, os.clock()) then
			return
		end
		handle(player, action, a, b)
	end)
	Players.PlayerRemoving:Connect(function(p)
		local sid = activeOf[p.UserId]
		local s = if sid then sessions[sid] else nil
		if s and not committing[s.id] then
			finish(s, "left")
		end
		limiter:forget(p)
		lastGift[p.UserId], lastVisit[p.UserId], pushed[p.UserId] = nil, nil, nil
		task.defer(refreshFriends)
	end)
	Players.PlayerAdded:Connect(function()
		task.defer(refreshFriends)
	end)
	-- Sessions: countdown, expiry, commit.
	task.spawn(function()
		local sweep = 0
		while true do
			task.wait(S.SessionPollSeconds)
			local t = clock()
			for _, s in sessions do
				if not committing[s.id] then
					local what = SocialLogic.tick(s, t)
					if what == "ready" then
						task.spawn(commitTrade, s)
					elseif what then
						finish(s, what)
					end
				end
			end
			sweep += S.SessionPollSeconds
			if sweep >= S.SweepSeconds then
				sweep = 0
				for _, p in Players:GetPlayers() do
					task.spawn(function()
						SocialService.reconcile(p)
						checkAchievements(p)
					end)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(S.BoardRefreshSeconds)
			SocialService.pushBoards()
		end
	end)
	-- The plaza board rotates through the headline boards (each read through the BoardRefreshSeconds cache).
	task.spawn(function()
		local index = 0
		while true do
			index = index % math.min(S.HeadlineBoards, #S.Boards) + 1
			local ok, err = pcall(SocialService.showOnRankingsBoard, index)
			if not ok then
				warn("[Spit] rankings board failed: " .. tostring(err))
			end
			task.wait(S.BoardDisplaySeconds)
		end
	end)
	-- SubscribeAsync can block for a long time (or forever in an unpublished place): never on the bootstrap thread.
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(S.GlobalTopic, function(msg)
				local d = msg.Data
				if type(d) == "table" and d.job ~= game.JobId and type(d.text) == "string" then
					announceLocal("global", "Worldwide: " .. d.text, d.data)
				end
			end)
		end)
	end)
end

return SocialService
