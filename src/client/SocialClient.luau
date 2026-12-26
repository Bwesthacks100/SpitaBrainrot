--!strict
-- Social menu: trading (invitations, item details, two approvals, countdown), gifts and the mailbox,
-- visits, leaderboards, achievements and the alert log. Display and requests only: SocialService
-- validates every action. The rail button shows a badge for unread mail and invitations.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local SocialClient = {}

local C = UiKit.colors
local fmt = UiKit.fmt
local snap: { [string]: any } = {}
local receivedAt = os.clock()
local panel: PanelKit.Panel? = nil
local giftTarget: number? = nil -- picking a creature to send to this user id
local boardIndex = 1
local boardData: { [string]: any } = {}
local alertLog: { { kind: string, text: string } } = {}

local REASONS: { [string]: string } = {
	not_opted_in = "Both players must turn trading on", self = "That is you", busy = "One of you is already trading", unknown_player = "Player not found",
	run_active = "Finish your run first", favorite = "Unfavourite it first", locked = "That creature cannot be traded", placed = "Take it off its pad first",
	reserved = "That creature is part of an unfinished trade", unknown_item = "You no longer have that creature", too_many = "Too many creatures offered",
	changed = "The offer changed - look again, then approve", empty = "Offer at least one creature", no_room = "Not enough storage room",
	mailbox_full = "Their mailbox is full", cooldown = "Wait a moment", closed = "They are not taking visitors", unavailable = "Cannot go there right now",
	storage_full = "Storage is full - sell or upgrade first", unknown_mail = "That mail is already gone", save_failed = "Could not save safely - nothing moved",
	read_only = "Your data is read-only right now", expired = "The invitation ran out", declined = "They said no", cancelled = "Trade cancelled", left = "They left",
	idle = "The trade timed out", opted_out = "Trading was switched off", too_late = "Too slow - nothing moved", failed = "Something went wrong - nothing was changed",
	no_trade = "No trade is open", bad_board = "Unknown board", repeat_ = "Already done", no_profile = "Still loading",
}

local function say(text: string)
	Hud.notice(text)
	local p = panel
	if p then
		p:setStatus(text)
	end
end

local function request(action: string, a: any?, b: any?)
	Remotes.get("SocialRequest"):FireServer(action, a, b)
end

local function refresh()
	local p = panel
	if p and Menus.current() == "social" then
		p:refresh()
	end
end

local function name(userId: number): string
	local p = Players:GetPlayerByUserId(userId)
	return if p then p.DisplayName else "Player"
end

local function itemText(v: any): string
	return ("%s%s (%s)"):format(if v.mutation ~= "Normal" then v.mutation .. " " else "", v.creature, v.rarity)
end

local function itemSub(v: any): string
	return ("$%s/s  -  sells for $%s"):format(EconomyText.abbrev(v.income), EconomyText.abbrev(v.sale))
end

local function offerIds(t: any, mine: boolean): { string }
	local out = {}
	for _, v in if mine then t.mine else t.theirs do
		table.insert(out, v.id)
	end
	return out
end

local function withToggled(ids: { string }, id: string): { string }
	local out, found = {}, false
	for _, x in ids do
		if x == id then
			found = true
		else
			table.insert(out, x)
		end
	end
	if not found then
		table.insert(out, id)
	end
	return out
end

local function remaining(t: any): number
	return math.max(0, t.countdownEnd - (t.now + (os.clock() - receivedAt)))
end

-- A giftable creature picker (also used to choose what to send).
local function giftPicker(list: ScrollingFrame, target: number)
	PanelKit.heading(list, "Send a creature to " .. name(target))
	PanelKit.row(list, "giftcancel", { text = "Choose a creature below", buttons = { { label = "Back", color = C.bad, fn = function()
		giftTarget = nil
		refresh()
	end } } })
	local any = false
	for _, v in snap.items or {} do
		if v.block == nil then
			any = true
			PanelKit.row(list, "gift" .. v.id, { text = itemText(v), sub = itemSub(v), buttons = { { label = "Send", color = C.good, fn = function()
				request("gift", target, v.id)
				giftTarget = nil
			end } } })
		end
	end
	if not any then
		PanelKit.row(list, "giftnone", { text = "No creature can be sent right now (placed, favourite and locked ones stay home)" })
	end
end

local function tradeTab(list: ScrollingFrame)
	local t = snap.trade
	PanelKit.row(list, "optin", { text = "Trading: " .. (if snap.optIn then "ON" else "OFF"), sub = "Others can invite you only while this is on", buttons = { { label = "Toggle", fn = function()
		request("optIn", not snap.optIn)
	end } } })
	PanelKit.row(list, "visits", { text = "Visitors: " .. (if snap.visitsOpen then "ALLOWED" else "OFF"), sub = "Friends can walk to your base", buttons = { { label = "Toggle", fn = function()
		request("visitsOpen", not snap.visitsOpen)
	end } } })
	if giftTarget then
		return giftPicker(list, giftTarget)
	end
	if t and t.state == "invited" then
		if t.incoming then
			PanelKit.row(list, "inv", { text = t.partner.name .. " invites you to trade", buttons = { { label = "Accept", color = C.good, fn = function()
				request("accept")
			end }, { label = "Decline", color = C.danger, fn = function()
				request("decline")
			end } } })
		else
			PanelKit.row(list, "inv", { text = "Waiting for " .. t.partner.name .. " ...", buttons = { { label = "Cancel", color = C.danger, fn = function()
				request("cancel")
			end } } })
		end
		return
	end
	if t then
		PanelKit.heading(list, "Trading with " .. t.partner.name)
		local label = if t.state == "countdown" then ("Trading in %ds - change anything to stop"):format(math.ceil(remaining(t))) else "Both players must approve the same offer"
		PanelKit.row(list, "state", { text = label, sub = ("You %s  -  they %s"):format(if t.myApproved then "approved" else "not yet", if t.theirApproved then "approved" else "not yet"), color = if t.state == "countdown" then C.warn else nil, buttons = {
			{ label = if t.myApproved then "Withdraw" else "Approve", color = if t.myApproved then C.bad else C.good, fn = function()
				if t.myApproved then
					request("unapprove")
				else
					request("approve", t.rev)
				end
			end },
			{ label = "Cancel", color = C.danger, fn = function()
				request("cancel")
			end },
		} })
		PanelKit.heading(list, ("They offer (%d)"):format(#t.theirs))
		for _, v in t.theirs do
			PanelKit.row(list, "their" .. v.id, { text = itemText(v), sub = itemSub(v) })
		end
		if #t.theirs == 0 then
			PanelKit.row(list, "theirnone", { text = "Nothing yet" })
		end
		PanelKit.heading(list, ("You offer (%d of %d)"):format(#t.mine, Config.Social.MaxOffer))
		local mine = offerIds(t, true)
		for _, v in snap.items or {} do
			local offered = table.find(mine, v.id) ~= nil
			if offered or v.block == nil then
				PanelKit.row(list, "mine" .. v.id, { text = itemText(v), sub = itemSub(v), color = if offered then C.good else nil, buttons = { { label = if offered then "Remove" else "Offer", color = if offered then C.bad else C.info, fn = function()
					request("offer", withToggled(mine, v.id))
				end } } })
			end
		end
		return
	end
	PanelKit.heading(list, "Players here")
	local others = 0
	for _, p in Players:GetPlayers() do
		if p ~= Players.LocalPlayer then
			others += 1
			local open = p:GetAttribute("TradeOpen") == true
			PanelKit.row(list, "pl" .. p.UserId, { text = p.DisplayName, sub = if open then "Trading on" else "Trading off", buttons = {
				{ label = "Trade", color = C.good, disabled = not (open and snap.optIn), fn = function()
					request("invite", p.UserId)
				end },
				{ label = "Gift", color = C.warn, disabled = not open, fn = function()
					giftTarget = p.UserId
					refresh()
				end },
				{ label = "Visit", color = C.info, fn = function()
					request("visit", p.UserId)
				end },
			} })
		end
	end
	if others == 0 then
		PanelKit.row(list, "alone", { text = "Nobody else is here yet - trades and gifts need another player" })
	end
end

local function mailTab(list: ScrollingFrame)
	if giftTarget then
		return giftPicker(list, giftTarget)
	end
	PanelKit.heading(list, ("Mailbox (%d)"):format(#(snap.mailbox or {})))
	for _, m in snap.mailbox or {} do
		PanelKit.row(list, "mail" .. m.id, { text = itemText(m.item), sub = ("From %s  -  %s"):format(m.fromName, itemSub(m.item)), buttons = { { label = "Claim", color = C.good, fn = function()
			request("claim", m.id)
		end } } })
	end
	if #(snap.mailbox or {}) == 0 then
		PanelKit.row(list, "nomail", { text = "No gifts waiting" })
	end
	if (snap.pendingTransfers or 0) > 0 then
		PanelKit.row(list, "pending", { text = "An interrupted transfer is being finished safely", sub = "Those creatures are held until it completes", color = C.warn })
	end
end

local function boardsTab(list: ScrollingFrame)
	local boards = Config.Social.Boards
	local def = boards[boardIndex]
	PanelKit.row(list, "boardsel", { text = def.Name, sub = "Best ever reached, this server and all servers", buttons = {
		{ label = "Prev", fn = function()
			boardIndex = (boardIndex - 2) % #boards + 1
			request("board", boards[boardIndex].Id)
			refresh()
		end },
		{ label = "Next", fn = function()
			boardIndex = boardIndex % #boards + 1
			request("board", boards[boardIndex].Id)
			refresh()
		end },
	} })
	local d = boardData[def.Id]
	if not d then
		PanelKit.row(list, "loading", { text = "Loading ..." })
		return
	end
	for i, e in d do
		PanelKit.row(list, "rank" .. i, { text = ("%d. %s"):format(i, e.name), sub = fmt(e.score), color = if e.userId == Players.LocalPlayer.UserId then C.good else nil })
	end
	if #d == 0 then
		PanelKit.row(list, "empty", { text = "Nobody is ranked yet" })
	end
end

local function awardsTab(list: ScrollingFrame)
	local r = snap.records or {}
	PanelKit.heading(list, "Your records")
	PanelKit.row(list, "rec1", { text = ("Escapes %s  -  win streak %s (best %s)"):format(fmt(r.escapes or 0), fmt(r.winStreak or 0), fmt(r.bestStreak or 0)), sub = ("Longest spit %s studs  -  lifetime money $%s"):format(fmt(r.longestSpit or 0), fmt(r.lifetimeMoney or 0)) })
	PanelKit.row(list, "rec2", { text = ("Trades %s  -  gifts %s"):format(fmt(r.trades or 0), fmt(r.gifts or 0)), sub = ("Visits made %s  -  received %s  -  friends luck +%d%%"):format(fmt(r.visitsMade or 0), fmt(r.visitsReceived or 0), math.floor((snap.friendsLuck or 0) * 100 + 0.5)) })
	PanelKit.heading(list, "Achievements")
	for _, a in snap.achievements or {} do
		PanelKit.row(list, "ach" .. a.id, { text = (if a.done then "✔ " else "") .. a.name, sub = ("%s / %s  -  reward $%s%s"):format(fmt(a.progress), fmt(a.goal), fmt(a.reward), if a.title then "  -  title " .. a.title else ""), color = if a.done then C.good else nil })
	end
end

local function alertsTab(list: ScrollingFrame)
	PanelKit.heading(list, "Alerts")
	local n = 0
	for i = #alertLog, 1, -1 do
		n += 1
		PanelKit.row(list, "al" .. n, { text = alertLog[i].text, icon = if alertLog[i].kind == "find" or alertLog[i].kind == "global" then "✨" else "•" })
	end
	if n == 0 then
		PanelKit.row(list, "noal", { text = "Nothing yet. Rare finds and achievements show up here" })
	end
end

local function unread(): number
	local n = #(snap.mailbox or {})
	local t = snap.trade
	if t and t.incoming then
		n += 1
	end
	return n
end

function SocialClient.start()
	panel = PanelKit.create("social", "Social", {
		{ id = "trade", label = "Trade" }, { id = "mail", label = "Mail" }, { id = "boards", label = "Boards" }, { id = "awards", label = "Awards" }, { id = "alerts", label = "Alerts" },
	}, function(tab, list)
		if tab == "trade" then
			tradeTab(list)
		elseif tab == "mail" then
			mailTab(list)
		elseif tab == "boards" then
			boardsTab(list)
		elseif tab == "awards" then
			awardsTab(list)
		else
			alertsTab(list)
		end
	end, function()
		request("sync")
		request("board", Config.Social.Boards[boardIndex].Id)
	end)
	Menus.registerButton({ id = "social", side = "left", label = "Trade", icon = "🤝", order = 40, available = function()
		return true
	end, badge = unread })
	-- Plaza stations (ASK-54): Trade, Mailbox and Rankings open this panel on their tab.
	local STATION_TAB: { [string]: string } = { Trade = "trade", Mailbox = "mail", Rankings = "boards" }
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		local tab = STATION_TAB[kind]
		local p = panel
		if tab and p then
			p:setTab(tab)
			Menus.open("social")
		end
	end)
	Remotes.get("SocialSync").OnClientEvent:Connect(function(s: any)
		local before = unread()
		snap = s
		receivedAt = os.clock()
		if unread() > before then
			Sfx.play("Open")
		end
		refresh()
	end)
	Remotes.get("SocialReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any?)
		if action == "board" and ok and data then
			boardData[data.id] = data.entries
			refresh()
			return
		end
		if action == "trade" then
			say(if ok then "Trade complete!" else (REASONS[reason or ""] or "Trade closed"))
			if ok then
				Sfx.play("Purchase")
			end
		elseif not ok then
			say(REASONS[reason or ""] or "Not possible right now")
			Sfx.play("Denied")
		elseif action == "gift" then
			say("Gift sent!")
		elseif action == "claim" then
			say("Added to your storage")
			Sfx.play("Purchase")
		end
		refresh()
	end)
	Remotes.get("SocialAnnounce").OnClientEvent:Connect(function(kind: string, text: string)
		table.insert(alertLog, { kind = kind, text = text })
		while #alertLog > Config.Social.AnnounceMax do
			table.remove(alertLog, 1)
		end
		Hud.notice(text)
		if kind == "find" or kind == "global" or kind == "achievement" then
			Sfx.play("Rebirth")
		end
		refresh()
	end)
	-- The countdown label ticks locally between syncs.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local t = snap.trade
			if t and t.state == "countdown" and Menus.current() == "social" then
				refresh()
			end
		end
	end)
	Players.PlayerAdded:Connect(refresh)
	Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end)
	request("sync")
end

return SocialClient
