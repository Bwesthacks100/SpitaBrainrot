--!strict
-- Studio only (npm run build:place adds it as EventsSpec): require(ServerScriptService.EventsSpec)().
-- Runs the REAL EventsMath / EventsLogic / BonusLogic / EconomyLogic: date rollover, missed days,
-- duplicate requests, the 21-day calendar, event end and rejoin, effect cleanup and exactly one final reward.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local EventsMath = require(RS.Shared.EventsMath)
local DataService = require(SSS.Server.DataService)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local EventsLogic = require(SSS.Server.EventsLogic)
local BonusLogic = require(SSS.Server.BonusLogic)
local EventsService = require(SSS.Server.EventsService)

return function(): number
	-- Neutral event multipliers while the spec runs; the live values come back before it returns.
	local liveBonus = BonusLogic.snapshot()
	BonusLogic.clear()
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local n = 0
	local function ctx(now: number, fault: (() -> ())?): EventsLogic.Ctx
		return { now = now, newId = function()
			n += 1
			return "ev" .. n
		end, fault = fault }
	end
	local DAY = Config.Events.DaySeconds
	local function at(y: number, m: number, d: number, h: number?): number
		return EventsMath.daysFromCivil(y, m, d) * DAY + (h or 12) * 3600
	end
	local function prof(): any
		return DataService.defaultProfile()
	end
	local function withPads(p: any, count: number, rarity: string): any
		for i = 1, count do
			table.insert(p.inventory, { id = "pad" .. i, creature = "Toasty Toado", rarity = rarity, distance = 1, acquired = 1, placed = true })
			p.placements[tostring(i)] = "pad" .. i
		end
		return p
	end
	local function same(a: any, b: any): boolean
		if type(a) == "table" and type(b) == "table" then
			for k, v in a do
				if not same(v, b[k]) then
					return false
				end
			end
			for k in b do
				if a[k] == nil then
					return false
				end
			end
			return true
		end
		return a == b
	end
	local function copy(t: any): any
		return HttpService:JSONDecode(HttpService:JSONEncode(t))
	end

	-- dates and seasons
	local y, m, d = EventsMath.civil(EventsMath.daysFromCivil(2026, 12, 19))
	check("civil dates round trip; 2026-12-19 is a Saturday", y == 2026 and m == 12 and d == 19 and EventsMath.weekday(EventsMath.daysFromCivil(2026, 12, 19)) == 6)
	local em, ed = EventsMath.easter(2026)
	check("Easter 2026 is April 5 and moves in 2027", em == 4 and ed == 5 and select(1, EventsMath.easter(2027)) == 3)
	local function sid(yy: number, mm: number, dd: number): string
		local s = EventsMath.season(EventsMath.daysFromCivil(yy, mm, dd))
		return if s then s.Id else "none"
	end
	check("seasons: christmas, halloween, valentine, summer, new year wrap, easter", sid(2026, 12, 25) == "christmas" and sid(2026, 10, 31) == "halloween" and sid(2026, 2, 14) == "valentine" and sid(2026, 7, 15) == "summer" and sid(2027, 1, 2) == "newyear" and sid(2026, 4, 5) == "easter" and sid(2026, 4, 7) == "anniversary" and sid(2026, 5, 10) == "none")
	check("weekend rotation only on Saturday and Sunday", EventsMath.weekend(EventsMath.daysFromCivil(2026, 12, 18)) == nil and EventsMath.weekend(EventsMath.daysFromCivil(2026, 12, 19)) ~= nil)
	local seen: { [string]: boolean } = {}
	local inside = true
	for slot = 1000, 1400 do
		local ev = EventsMath.eventOf(slot)
		seen[ev.id] = true
		inside = inside and ev.startsAt >= slot * Config.Events.WorldPeriod + Config.Events.WorldWarnSeconds and ev.endsAt <= (slot + 1) * Config.Events.WorldPeriod
	end
	local count = 0
	for _ in seen do
		count += 1
	end
	check("the schedule uses all ten events and stays inside its slot", count == 10 and inside)

	-- chest, login rollover, missed days, duplicates
	local p = withPads(prof(), 3, "Epic")
	local t0 = at(2026, 12, 19)
	local c1 = EventsLogic.chest(p, ctx(t0))
	check("chest pays once; a duplicate request is refused", c1.ok and not EventsLogic.chest(p, ctx(t0 + 1)).ok and EventsLogic.chest(p, ctx(t0 + Config.Events.ChestSeconds)).ok)
	local q = prof()
	local l1 = EventsLogic.login(q, ctx(EventsMath.daysFromCivil(2026, 12, 14) * DAY + DAY - 2))
	local dup = EventsLogic.login(q, ctx(EventsMath.daysFromCivil(2026, 12, 14) * DAY + DAY - 1))
	local l2 = EventsLogic.login(q, ctx(EventsMath.daysFromCivil(2026, 12, 15) * DAY + 1))
	check("login: rollover at midnight continues the streak, a duplicate pays nothing", l1.ok and l1.streak == 1 and dup.reason == "claimed" and l2.ok and l2.streak == 2)
	local l3 = EventsLogic.login(q, ctx(at(2026, 12, 18)))
	check("login: a missed day restarts the streak", l3.ok and l3.streak == 1)
	for dd = 19, 24 do
		EventsLogic.login(q, ctx(at(2026, 12, dd)))
	end
	check("login: day seven pays shards", q.events.login.streak == 7 and q.progression.shards >= 2)

	-- calendar
	local cal = prof()
	local base = EventsMath.daysFromCivil(2026, 12, 1)
	local function T(k: number): number
		return (base + k) * DAY + 3600
	end
	local v = EventsLogic.calendarView(cal, T(0))
	check("calendar: 21 days, day 1 today, the rest locked", #v.days == 21 and v.days[1].status == "today" and v.days[2].status == "locked")
	check("calendar: claim once, duplicate and locked refused", EventsLogic.claimCalendar(cal, 1, ctx(T(0))).ok and EventsLogic.claimCalendar(cal, 1, ctx(T(0))).reason == "claimed" and EventsLogic.claimCalendar(cal, 2, ctx(T(0))).reason == "locked")
	local rec = EventsLogic.claimCalendar(cal, 2, ctx(T(3)))
	check("calendar: a missed day is recovered inside the window", rec.ok and rec.recovered == true)
	local far = T(2 + Config.Events.CalendarRecoveryDays + 2)
	check("calendar: it expires after the recovery window", EventsLogic.calendarView(cal, far).days[3].status == "expired" and EventsLogic.claimCalendar(cal, 3, ctx(far)).reason == "expired")
	local sp = withPads(prof(), 2, "Rare")
	local function on(day: number): number
		local now = T(day - 1)
		sp.events.calendar = { start = EventsMath.dayOf(now) - (day - 1), claimed = {} }
		return now
	end
	local s0 = sp.progression.shards
	local d5 = EventsLogic.claimCalendar(sp, 5, ctx(on(5)))
	check("day 5 gives the pack once (3 shards)", d5.ok and d5.reward.shards == 3 and sp.progression.shards == s0 + 3)
	local d7 = EventsLogic.claimCalendar(sp, 7, ctx(on(7)))
	check("day 7 gives the cosmetic and unlocks the spit style", d7.ok and EconomyLogic.spitUnlocked(sp, 3) and EconomyLogic.equipSpit(sp, "bubblegum").ok)
	EventsLogic.claimCalendar(sp, 14, ctx(on(14)))
	local panther: any = nil
	for _, it in sp.inventory do
		if it.creature == "Pancake Panther" then
			panther = it
		end
	end
	check("day 14 gives a Golden creature that is in the Index", panther ~= nil and panther.mutation == "Golden" and sp.discovered.pancake_panther ~= nil)
	EventsLogic.claimCalendar(sp, 21, ctx(on(21)))
	local cupcake: any = nil
	for _, it in sp.inventory do
		if it.creature == "Calendar Cupcake" then
			cupcake = it
		end
	end
	check("day 21 gives the exclusive creature once", cupcake ~= nil and cupcake.exclusive == true)
	local before = #sp.inventory
	EventsLogic.claimCalendar(sp, 21, ctx(on(21)))
	check("a second exclusive grant pays shards instead", #sp.inventory == before)

	-- failure recovery
	local f = withPads(prof(), 1, "Rare")
	EventsLogic.calendarOpen(f, 1e6)
	local snapshot = copy(f)
	local bad = EventsLogic.chest(f, ctx(1e6, function()
		error("boom")
	end))
	check("a failed grant restores the profile and can be retried", bad.reason == "failed" and same(f, snapshot) and EventsLogic.chest(f, ctx(1e6)).ok)

	-- missions
	local mp = prof()
	local zero = { runs = 0, escapes = 0, lifetimeMoney = 0, discoveries = 0, visitsMade = 0, tradeActions = 0 }
	local list = EventsLogic.missionList(mp, zero, T(0))
	check("missions: three daily and three weekly, no progress yet", #list == Config.Events.MissionDailyCount + Config.Events.MissionWeeklyCount and list[1].progress == 0)
	local first: any = list[1]
	local done = table.clone(zero)
	done[first.reward.Stat] = first.goal + 5
	check("missions: claim once", EventsLogic.claimMission(mp, first.id, zero, ctx(T(0))).reason == "not_yet" and EventsLogic.claimMission(mp, first.id, done, ctx(T(0))).ok and EventsLogic.claimMission(mp, first.id, done, ctx(T(0))).reason == "claimed")

	-- world events: effects, end, rejoin, exactly one final reward
	local ep = withPads(prof(), 2, "Rare")
	local baseRate = EconomyLogic.totalRate(ep)
	BonusLogic.setWorld(2, 0.1, 0.1)
	check("double income doubles the rate while it runs", math.abs(EconomyLogic.totalRate(ep) - 2 * baseRate) < 1e-6 and BonusLogic.luck() == 0.1)
	BonusLogic.clear()
	check("cleanup restores the rate and the chances", EconomyLogic.totalRate(ep) == baseRate and BonusLogic.luck() == 0 and BonusLogic.mutation() == 0)
	local ev = EventsMath.eventOf(7000)
	for _ = 1, 6 do
		EventsLogic.worldTick(ep, 7000, 10)
	end
	check("no final reward while the event runs", #EventsLogic.worldSettle(ep, ctx(ev.endsAt - 1)) == 0)
	local paid = EventsLogic.worldSettle(ep, ctx(ev.endsAt))
	check("one final reward at the end", #paid == 1 and paid[1].id == ev.id)
	local rejoined: any = DataService.migrate(copy(ep))
	check("a rejoin and a repeat pay nothing more", #EventsLogic.worldSettle(ep, ctx(ev.endsAt + 5)) == 0 and #EventsLogic.worldSettle(rejoined, ctx(ev.endsAt + 99999)) == 0)
	local left = prof()
	for _ = 1, 5 do
		EventsLogic.worldTick(left, 7100, 10)
	end
	local back: any = DataService.migrate(copy(left))
	check("a player who left before the end is paid on return, once", #EventsLogic.worldSettle(back, ctx(EventsMath.eventOf(7100).endsAt + 3600)) == 1 and #EventsLogic.worldSettle(back, ctx(EventsMath.eventOf(7100).endsAt + 3700)) == 0)
	local brief = prof()
	EventsLogic.worldTick(brief, 7200, 10)
	check("a brief visit earns no final reward", #EventsLogic.worldSettle(brief, ctx(EventsMath.eventOf(7200).endsAt)) == 0)

	-- review: a season/weekend rollover rewrites the bonus without any world-event transition
	BonusLogic.clear()
	EventsService.refreshBonuses(at(2026, 12, 20))
	local weekendMut = BonusLogic.mutation()
	local changed = EventsService.refreshBonuses(at(2026, 12, 21))
	check("the weekend bonus ends at the Monday rollover and the service reports the change", changed and BonusLogic.mutation() < weekendMut and not EventsService.refreshBonuses(at(2026, 12, 21, 13)))
	BonusLogic.clear()
	local parts = EventsMath.rewardParts(EventsMath.calendarReward(5) :: any)
	check("calendar day 5 spells out the pack contents", #parts == 1 and parts[1].icon == "🎁" and parts[1].text:find("3 shards") ~= nil and EventsMath.rewardText(EventsMath.calendarReward(21) :: any):find("x1") ~= nil)

	-- welcome back and profile v6
	local wb = withPads(prof(), 1, "Rare")
	wb.lastLogout = at(2026, 12, 1)
	local now = wb.lastLogout + Config.Events.ReturnDays * DAY
	check("welcome-back: ready after a week away, claimed once", EventsLogic.checkReturn(wb, now) and EventsLogic.claimReturn(wb, ctx(now)).ok and EventsLogic.claimReturn(wb, ctx(now)).reason == "nothing" and not EventsLogic.checkReturn(wb, now + 5))
	local v5 = copy(prof())
	v5.version = 5
	v5.events, v5.cosmetics = nil, nil
	local mig: any = DataService.migrate(v5)
	check("profile v6 migration adds events and cosmetics", mig ~= nil and mig.version == Config.Data.Version and mig.events.calendar.start == -1 and next(mig.cosmetics) == nil)

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	BonusLogic.restore(liveBonus)
	return failures
end
