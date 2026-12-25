--!strict
-- Wires EventsLogic to the game and runs the world-event schedule from SERVER time. One validated,
-- rate-limited `EventsRequest(action, a)`: sync, chest, login, playtime(id), mission(id), calendar(day), returning.
-- World events: the schedule is a pure function of the time (EventsMath), so every server agrees.
-- A running event sets the BonusLogic effect, player attributes (EventLuck / EventMutation) and the
-- workspace attributes the client draws from; when it ends every one of those is cleared and each
-- attendee gets the final reward exactly once.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EventsMath = require(Shared:WaitForChild("EventsMath"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))

local BonusLogic = require(script.Parent:WaitForChild("BonusLogic"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local EventsLogic = require(script.Parent:WaitForChild("EventsLogic"))

local EventsService = {}

local E = Config.Events
local limiter = Util.newRateLimiter(E.EventsRateCount, E.EventsRateWindow)
local hooks: { changed: (Player) -> (), announce: (string, string, any?) -> () } = { changed = function() end, announce = function() end }
local currentSlot: number? = nil
local warnedSlot: number? = nil
local lastTick = os.clock()
local ACTIONS = { sync = true, chest = true, login = true, playtime = true, mission = true, calendar = true, returning = true }

local function ctx(): EventsLogic.Ctx
	return { now = os.time(), newId = function()
		return HttpService:GenerateGUID(false)
	end }
end

local function usable(player: Player): any
	local profile = DataService.get(player)
	if profile and not DataService.isReadOnly(player) then
		return profile
	end
	return nil
end

local function reply(player: Player, action: string, ok: boolean, reason: string?, data: any?)
	Remotes.get("EventsReply"):FireClient(player, action, ok, reason, data)
end

-- ---- snapshot ----

function EventsService.snapshot(player: Player): { [string]: any }?
	local profile = DataService.get(player)
	if not profile then
		return nil
	end
	local now = os.time()
	local stats = EventsLogic.stats(profile)
	local login = EventsLogic.loginState(profile, now)
	local missions = EventsLogic.missionList(profile, stats, now)
	local play = EventsLogic.playtimeState(profile, now)
	local cal = EventsLogic.calendarView(profile, now)
	local chestWait = EventsLogic.chestWait(profile, now)
	local claimable = (if chestWait == 0 then 1 else 0) + (if login.claimed then 0 else 1) + (if profile.events.returning.ready then 1 else 0)
	for _, m in missions do
		if m.ready and not m.claimed then
			claimable += 1
		end
	end
	for _, r in play.rewards do
		if r.ready and not r.claimed then
			claimable += 1
		end
	end
	for _, d in cal.days do
		if d.status == "today" or d.status == "missed" then
			claimable += 1
		end
	end
	local active = EventsMath.activeEvent(now)
	local nextEv = EventsMath.upcoming(now)
	local bonus = EventsMath.bonus(now)
	return {
		now = now, chestWait = chestWait, login = login, loginRewards = Config.LoginRewards, playtime = play, missions = missions, calendar = cal,
		returning = profile.events.returning.ready, claimable = claimable, season = bonus.names, seasonBonus = bonus,
		world = {
			active = if active then { id = active.id, name = active.def.Name, endsAt = active.endsAt, income = active.def.Income, luck = active.def.Luck, mutation = active.def.Mutation } else nil,
			next = { id = nextEv.id, name = nextEv.def.Name, startsAt = nextEv.startsAt },
		},
	}
end

function EventsService.sync(player: Player)
	local snap = EventsService.snapshot(player)
	if snap then
		Remotes.get("EventsSync"):FireClient(player, snap)
	end
end

-- ---- requests ----

local function handle(player: Player, action: string, a: any)
	local profile = usable(player)
	if action == "sync" then
		return EventsService.sync(player)
	end
	if not profile then
		return reply(player, action, false, "no_profile")
	end
	local c = ctx()
	local r: EventsLogic.Result
	if action == "chest" then
		r = EventsLogic.chest(profile, c)
	elseif action == "login" then
		r = EventsLogic.login(profile, c)
	elseif action == "playtime" then
		r = EventsLogic.claimPlaytime(profile, a, c)
	elseif action == "mission" then
		r = EventsLogic.claimMission(profile, a, EventsLogic.stats(profile), c)
	elseif action == "calendar" then
		r = EventsLogic.claimCalendar(profile, a, c)
	else -- returning
		r = EventsLogic.claimReturn(profile, c)
	end
	if r.ok then
		DataService.markDirty(player)
		hooks.changed(player)
		EventsService.sync(player)
	end
	reply(player, action, r.ok, r.reason, r)
end

-- ---- world events ----

local lastBonus = ""

local function applyAttributes()
	local luck, mutation = BonusLogic.luck(), BonusLogic.mutation()
	lastBonus = ("%.6f|%.6f"):format(luck, mutation)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("EventLuck", luck)
		p:SetAttribute("EventMutation", mutation)
	end
end

-- Applies the season and weekend bonus of server time `t`. When the luck or mutation chance changed
-- (a season or weekend ended or began, with or without a world event running) every player's
-- attributes are refreshed at once; returns whether they were.
function EventsService.refreshBonuses(t: number): boolean
	local b = EventsMath.bonus(t)
	BonusLogic.setSeason(b.income, b.luck, b.mutation)
	workspace:SetAttribute("Season", table.concat(b.names, " + "))
	local sig = ("%.6f|%.6f"):format(BonusLogic.luck(), BonusLogic.mutation())
	if sig ~= lastBonus then
		applyAttributes()
		return true
	end
	return false
end

-- Every open Events panel gets the new active / next event at once, so its countdown never sits at 0:00.
local function syncAll()
	for _, p in Players:GetPlayers() do
		EventsService.sync(p)
	end
end

local function startEvent(ev: any)
	local d = ev.def
	BonusLogic.setWorld(d.Income, d.Luck, d.Mutation)
	workspace:SetAttribute("WorldEventName", d.Name)
	workspace:SetAttribute("WorldEventEnds", ev.endsAt)
	workspace:SetAttribute("WorldEvent", ev.id)
	applyAttributes()
	syncAll()
	hooks.announce("event", ("%s has begun! It lasts %d minutes."):format(d.Name, math.floor(E.WorldDuration / 60)), { id = ev.id })
end

-- Everything an event changed is put back; attendees are paid once.
local function endEvent(ev: any)
	BonusLogic.setWorld(1, 0, 0)
	workspace:SetAttribute("WorldEvent", nil)
	workspace:SetAttribute("WorldEventName", nil)
	workspace:SetAttribute("WorldEventEnds", nil)
	applyAttributes()
	syncAll()
	hooks.announce("event", ev.def.Name .. " has ended.", { id = ev.id })
end

local function settlePlayer(player: Player)
	local profile = usable(player)
	if not profile then
		return
	end
	local paid = EventsLogic.worldSettle(profile, ctx())
	if #paid > 0 then
		DataService.markDirty(player)
		for _, res in paid do
			local got = res.reward
			Remotes.get("SocialAnnounce"):FireClient(player, "event", ("%s reward: $%d%s"):format(res.name, got.money, if got.shards > 0 then (" and %d shards"):format(got.shards) else ""), nil)
		end
		hooks.changed(player)
		EventsService.sync(player)
	end
end

function EventsService.onJoin(player: Player)
	local profile = usable(player)
	if profile then
		if EventsLogic.checkReturn(profile, os.time()) then
			DataService.markDirty(player)
		end
		settlePlayer(player)
	end
	player:SetAttribute("EventLuck", BonusLogic.luck())
	player:SetAttribute("EventMutation", BonusLogic.mutation())
	EventsService.sync(player)
end


local function tick()
	local t = os.time()
	local dt = os.clock() - lastTick
	lastTick = os.clock()
	EventsService.refreshBonuses(t)
	local ev = EventsMath.activeEvent(t)
	local slot = if ev then ev.slot else nil
	if slot ~= currentSlot then
		if currentSlot ~= nil then
			local old = EventsMath.eventOf(currentSlot)
			endEvent(old)
			for _, p in Players:GetPlayers() do
				task.spawn(settlePlayer, p)
			end
		end
		currentSlot = slot
		if ev then
			startEvent(ev)
		end
	end
	if not ev then
		local nextEv = EventsMath.upcoming(t)
		if nextEv.startsAt - t <= E.WorldWarnSeconds and warnedSlot ~= nextEv.slot then
			warnedSlot = nextEv.slot
			hooks.announce("event", ("%s starts in about %d seconds."):format(nextEv.def.Name, nextEv.startsAt - t), { id = nextEv.id })
		end
	end
	for _, p in Players:GetPlayers() do
		local profile = usable(p)
		if profile then
			EventsLogic.addPlaytime(profile, dt, t)
			if ev then
				EventsLogic.worldTick(profile, ev.slot, dt)
			end
		end
	end
end

function EventsService.start(h: { changed: (Player) -> (), announce: (string, string, any?) -> () })
	hooks = h
	Remotes.get("EventsRequest").OnServerEvent:Connect(function(player, action: any, a: any)
		if type(action) ~= "string" or not ACTIONS[action] or not limiter:allow(player, os.clock()) then
			return
		end
		handle(player, action, a)
	end)
	Players.PlayerRemoving:Connect(function(p)
		limiter:forget(p)
	end)
	tick()
	task.spawn(function()
		local n = 0
		local syncEvery = math.max(1, math.floor(E.SyncSeconds / E.TickSeconds))
		while true do
			task.wait(E.TickSeconds)
			tick()
			n += 1
			if n % syncEvery == 0 then
				for _, p in Players:GetPlayers() do
					EventsService.sync(p)
				end
			end
		end
	end)
end

return EventsService
