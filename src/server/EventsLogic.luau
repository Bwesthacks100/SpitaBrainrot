--!strict
-- Pure Events rules, server authority, server time only (every function takes `now`):
-- free chest, daily login and 7-day streak, playtime rewards, daily/weekly missions, the 21-day
-- calendar with missed-day recovery, the welcome-back reward and the final reward of a world event.
-- Every claim is flagged in the profile first-class, so a duplicate request or a replay after a
-- rejoin pays nothing twice, and a failed grant restores the profile. tests/node/eventsmirror.js mirrors it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EventsMath = require(Shared:WaitForChild("EventsMath"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))
local Types = require(Shared:WaitForChild("Types"))
local Util = require(Shared:WaitForChild("Util"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local EconomyLogic = require(script.Parent:WaitForChild("EconomyLogic"))
local ProgressionLogic = require(script.Parent:WaitForChild("ProgressionLogic"))

local E = Config.Events
local EventsLogic = {}

export type Result = { ok: boolean, reason: string?, [string]: any }
export type Ctx = { now: number, newId: () -> string, fault: (() -> ())? }

local function fail(reason: string, extra: any?): Result
	local r: Result = { ok = false, reason = reason }
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end

local function transact(profile: any, fn: () -> Result): Result
	local backup = Util.deepCopy(profile)
	local ok, result = pcall(fn)
	if ok then
		return result :: Result
	end
	Util.restoreInto(profile, backup)
	return fail("failed")
end

-- ---- rewards ----

-- Pays one reward table. Money is the larger of the floor and `Seconds` of the player's own income.
function EventsLogic.grant(profile: any, r: any, ctx: Ctx): { [string]: any }
	local out: { [string]: any } = { money = 0, shards = 0, items = {}, cosmetic = nil, pack = nil }
	local rate = EconomyLogic.totalRate(profile)
	local money = math.max(r.Money or 0, math.floor((r.Seconds or 0) * rate))
	profile.money += money
	out.money = money
	local shards = r.Shards or 0
	local subShards = 0
	if r.Pack then
		for _, p in Config.Packs do
			if p.Id == r.Pack then
				local sub = EventsLogic.grant(profile, { Money = p.Money, Seconds = p.Seconds, Shards = p.Shards }, ctx)
				out.money += sub.money
				subShards += sub.shards -- already paid by the nested grant
				out.pack = p.Name
			end
		end
	end
	if r.Cosmetic then
		profile.cosmetics[r.Cosmetic] = true
		out.cosmetic = r.Cosmetic
	end
	local function give(name: string, mutation: string?, exclusive: boolean?)
		local entry = WorldData.entry(name)
		if not entry then
			error("unknown creature " .. name)
		end
		local item: Types.InventoryItem = { id = ctx.newId(), creature = entry.name, rarity = entry.rarity, distance = 0, acquired = ctx.now, mutation = mutation, exclusive = exclusive }
		table.insert(profile.inventory, item) -- a reward is not blocked by Storage
		ProgressionLogic.discover(profile, item, ctx.now)
		table.insert(out.items, { creature = entry.name, mutation = mutation or "Normal" })
	end
	if r.Creature then
		give(r.Creature, r.Mutation, nil)
	end
	if r.Exclusive then
		local id = WorldData.slug(r.Exclusive)
		if profile.progression.claimed[id] then
			shards += E.ExclusiveRepeatShards -- an exclusive is never granted twice
		else
			profile.progression.claimed[id] = true
			give(r.Exclusive, nil, true)
		end
	end
	profile.progression.shards += shards
	out.shards = shards + subShards
	return out
end

-- `mark` flags the claim INSIDE the transaction, so a failed grant takes the flag back with it.
local function payout(profile: any, r: any, ctx: Ctx, extra: { [string]: any }, mark: (() -> ())?): Result
	return transact(profile, function()
		if mark then
			mark()
		end
		local got = EventsLogic.grant(profile, r, ctx)
		if ctx.fault then
			ctx.fault()
		end
		local res: Result = { ok = true, reward = got }
		for k, v in extra do
			res[k] = v
		end
		return res
	end)
end

-- ---- free chest ----

-- Seconds until the chest opens; the panel and the claim both use this, so a green button is always accepted.
-- A stamp more than a whole period in the future is damage (the clock went far back) and frees the chest; a few
-- seconds of clock difference between servers after a rejoin does not.
function EventsLogic.chestWait(profile: any, now: number): number
	local at = profile.events.chestAt
	if at > now + E.ChestSeconds then
		return 0
	end
	return math.max(0, at + E.ChestSeconds - now)
end

function EventsLogic.chest(profile: any, ctx: Ctx): Result
	local wait = EventsLogic.chestWait(profile, ctx.now)
	if wait > 0 then
		return fail("wait", { wait = wait })
	end
	return payout(profile, { Money = E.ChestMoney, Seconds = E.ChestIncomeSeconds }, ctx, {}, function()
		profile.events.chestAt = ctx.now
	end)
end

-- ---- daily login, seven-day streak ----

function EventsLogic.loginState(profile: any, now: number): { claimed: boolean, streak: number, next: number }
	local day = EventsMath.dayOf(now)
	local l = profile.events.login
	local claimed = l.day == day
	local alive = l.day == day - 1 or claimed
	local streak = if alive then l.streak else 0
	return { claimed = claimed, streak = streak, next = if claimed then streak else streak + 1 }
end

function EventsLogic.login(profile: any, ctx: Ctx): Result
	local day = EventsMath.dayOf(ctx.now)
	local l = profile.events.login
	if EventsLogic.loginState(profile, ctx.now).claimed then
		return fail("claimed")
	end
	local streak = if l.day == day - 1 then l.streak + 1 else 1 -- a missed day starts the streak again
	local reward = EventsMath.loginReward(streak)
	return payout(profile, reward, ctx, { streak = streak, position = (streak - 1) % #Config.LoginRewards + 1 }, function()
		l.day, l.streak = day, streak
	end)
end

-- ---- playtime ----

local function rollPlaytime(p: any, day: number)
	if p.day ~= day then
		p.day, p.seconds, p.claimed = day, 0, {}
	end
end

function EventsLogic.addPlaytime(profile: any, seconds: number, now: number)
	if not Util.isFiniteNumber(seconds) or seconds <= 0 then
		return
	end
	local p = profile.events.playtime
	rollPlaytime(p, EventsMath.dayOf(now))
	p.seconds += math.min(seconds, E.PlaytimeCreditMax)
end

function EventsLogic.playtimeState(profile: any, now: number): { seconds: number, rewards: { any } }
	local p = profile.events.playtime
	rollPlaytime(p, EventsMath.dayOf(now))
	local list = {}
	for _, r in Config.PlaytimeRewards do
		table.insert(list, { id = r.Id, minutes = r.Minutes, ready = p.seconds >= r.Minutes * 60, claimed = p.claimed[r.Id] ~= nil, reward = r })
	end
	return { seconds = p.seconds, rewards = list }
end

function EventsLogic.claimPlaytime(profile: any, id: any, ctx: Ctx): Result
	local p = profile.events.playtime
	rollPlaytime(p, EventsMath.dayOf(ctx.now))
	for _, r in Config.PlaytimeRewards do
		if r.Id == id then
			if p.claimed[r.Id] ~= nil then
				return fail("claimed")
			end
			if p.seconds < r.Minutes * 60 then
				return fail("not_yet")
			end
			return payout(profile, r, ctx, {}, function()
				p.claimed[r.Id] = ctx.now
			end)
		end
	end
	return fail("unknown")
end

-- ---- missions ----

local function baseFor(stats: { [string]: number }, list: { any }): { [string]: number }
	local base = {}
	for _, m in list do
		base[m.Stat] = stats[m.Stat] or 0
	end
	return base
end

-- Deals today's and this week's missions when the day or week changed; progress starts from now.
function EventsLogic.rollMissions(profile: any, stats: { [string]: number }, now: number)
	local m = profile.events.missions
	local day = EventsMath.dayOf(now)
	local week = EventsMath.weekOf(day)
	if m.day ~= day then
		local picked = EventsMath.pick(Config.DailyMissions, day, E.MissionDailyCount)
		m.day, m.daily, m.base = day, {}, baseFor(stats, picked)
		for _, x in picked do
			table.insert(m.daily, x.Id)
			m.claimed[x.Id] = nil
		end
	end
	if m.week ~= week then
		local picked = EventsMath.pick(Config.WeeklyMissions, week, E.MissionWeeklyCount)
		m.week, m.weekly, m.wbase = week, {}, baseFor(stats, picked)
		for _, x in picked do
			table.insert(m.weekly, x.Id)
			m.claimed[x.Id] = nil
		end
	end
end

function EventsLogic.missionList(profile: any, stats: { [string]: number }, now: number): { any }
	EventsLogic.rollMissions(profile, stats, now)
	local m = profile.events.missions
	local out = {}
	for _, kind in { "daily", "weekly" } do
		local base = if kind == "daily" then m.base else m.wbase
		for _, id in if kind == "daily" then m.daily else m.weekly do
			local def = EventsMath.missionById(id)
			if def then
				local progress = math.min(def.Goal, math.max(0, (stats[def.Stat] or 0) - (base[def.Stat] or 0)))
				table.insert(out, { kind = kind, id = id, name = def.Name, goal = def.Goal, progress = progress, ready = progress >= def.Goal, claimed = m.claimed[id] ~= nil, reward = def })
			end
		end
	end
	return out
end

function EventsLogic.claimMission(profile: any, id: any, stats: { [string]: number }, ctx: Ctx): Result
	for _, mi in EventsLogic.missionList(profile, stats, ctx.now) do
		if mi.id == id then
			if mi.claimed then
				return fail("claimed")
			end
			if not mi.ready then
				return fail("not_yet")
			end
			local m = profile.events.missions
			return payout(profile, mi.reward, ctx, {}, function()
				m.claimed[id] = ctx.now
			end)
		end
	end
	return fail("unknown")
end

-- ---- 21-day calendar ----

-- Starts a new cycle today when none is running (first visit, finished, or past the recovery window).
function EventsLogic.calendarOpen(profile: any, now: number): any
	local cal = profile.events.calendar
	local today = EventsMath.dayOf(now)
	if EventsMath.calendarStale(cal, today) then
		cal.start, cal.claimed = today, {}
	end
	return cal
end

function EventsLogic.calendarView(profile: any, now: number): { index: number, days: { any }, start: number }
	local cal = EventsLogic.calendarOpen(profile, now)
	local today = EventsMath.dayOf(now)
	local days = {}
	for d = 1, E.CalendarDays do
		local rew = EventsMath.calendarReward(d)
		table.insert(days, { day = d, status = EventsMath.calendarStatus(cal, today, d), reward = rew, date = cal.start + d - 1 })
	end
	return { index = today - cal.start + 1, days = days, start = cal.start }
end

function EventsLogic.claimCalendar(profile: any, day: any, ctx: Ctx): Result
	if type(day) ~= "number" or day ~= math.floor(day) or day < 1 or day > E.CalendarDays then
		return fail("bad_day")
	end
	local cal = EventsLogic.calendarOpen(profile, ctx.now)
	local status = EventsMath.calendarStatus(cal, EventsMath.dayOf(ctx.now), day)
	if status ~= "today" and status ~= "missed" then
		return fail(status)
	end
	local reward = EventsMath.calendarReward(day)
	if not reward then
		return fail("bad_day")
	end
	local key = tostring(day)
	return payout(profile, reward, ctx, { day = day, recovered = status == "missed" }, function()
		cal.claimed[key] = ctx.now
	end)
end

-- ---- welcome back ----

-- Marks a welcome-back reward ready once per logout stamp when the player was away long enough.
function EventsLogic.checkReturn(profile: any, now: number): boolean
	local r = profile.events.returning
	local last = profile.lastLogout
	if not Util.isFiniteNumber(last) or last <= 0 or r.accounted == last then
		return r.ready
	end
	r.accounted = last
	if now - last >= E.ReturnDays * E.DaySeconds then
		r.ready = true
	end
	return r.ready
end

function EventsLogic.claimReturn(profile: any, ctx: Ctx): Result
	local r = profile.events.returning
	if not r.ready then
		return fail("nothing")
	end
	return payout(profile, { Money = E.ReturnMoney, Seconds = E.ReturnIncomeSeconds, Shards = E.ReturnShards }, ctx, {}, function()
		r.ready = false
	end)
end

-- ---- scheduled world events ----

-- Credits time spent present while an event runs (the final reward needs WorldMinSeconds of it).
function EventsLogic.worldTick(profile: any, slot: number, dt: number)
	if Util.isFiniteNumber(dt) and dt > 0 then
		local w = profile.events.world
		local k = tostring(slot)
		if w.claimed[k] == nil then
			w.seconds[k] = (w.seconds[k] or 0) + math.min(dt, E.PlaytimeCreditMax)
		end
	end
end

-- Pays the final reward of every event that has ended and was attended; each slot pays exactly once
-- (the claimed flag), also for a player who left before the end and comes back later.
function EventsLogic.worldSettle(profile: any, ctx: Ctx): { any }
	local w = profile.events.world
	local paid = {}
	local slots = {}
	for k in w.seconds do
		table.insert(slots, tonumber(k) :: number)
	end
	table.sort(slots)
	for _, slot in slots do
		local k = tostring(slot)
		local ev = EventsMath.eventOf(slot)
		if ctx.now >= ev.endsAt then
			local seconds = w.seconds[k]
			if w.claimed[k] == nil and seconds >= E.WorldMinSeconds then
				local res = payout(profile, ev.def, ctx, { slot = slot, id = ev.id, name = ev.def.Name }, function()
					w.claimed[k] = ctx.now
					w.seconds[k] = nil
				end)
				if res.ok then
					table.insert(paid, res)
				end
			else
				w.seconds[k] = nil -- not attended long enough, or already paid: nothing left to remember
			end
		end
	end
	local keys = {}
	for k in w.claimed do
		table.insert(keys, k)
	end
	if #keys > E.WorldClaimedKeep then
		table.sort(keys, function(a, b)
			return (tonumber(a) :: number) < (tonumber(b) :: number)
		end)
		for i = 1, #keys - E.WorldClaimedKeep do
			w.claimed[keys[i]] = nil
		end
	end
	return paid
end

function EventsLogic.stats(profile: any): { [string]: number }
	return SocialMath.stats(profile, 0)
end

return EventsLogic
