--!strict
-- Studio only (npm run build:place adds it as RewardsSpec): require(game.ServerScriptService.RewardsSpec)() on the live
-- server of a SOLO playtest of the unpublished place, where DataService runs on the Studio session store (ASK-60).
-- Every reward goes through the REAL server path with the real player and DataService entry: EventsService.handle and
-- EventsService.request (what the EventsRequest remote runs), EventsService.step for the world-event schedule and
-- SocialService.checkAchievements. A rejoin is DataService.release + DataService.load + EventsService.onJoin.
-- The spec never yields while its clock is set, puts the player's own profile back at the end and returns failures.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local EventsMath = require(RS.Shared.EventsMath)
local Util = require(RS.Shared.Util)
local WorldData = require(RS.Shared.WorldData)
local DataService = require(SSS.Server.DataService)
local EventsService = require(SSS.Server.EventsService)
local SocialService = require(SSS.Server.SocialService)
local EconomyService = require(SSS.Server.EconomyService)
local ProgressionService = require(SSS.Server.ProgressionService)
local TrainingService = require(SSS.Server.TrainingService)

return function(): number
	local failures = 0
	local function check(name: string, cond: any)
		if not cond then
			failures += 1
		end
		print((if cond then "PASS " else "FAIL ") .. name)
	end
	local player = Players:GetPlayers()[1]
	if not player then
		print("FAIL RewardsSpec needs a player: run it in a solo playtest")
		return 1
	end
	local store = DataService.studioStore()
	if not store or DataService.mode(player) ~= "studio_memory" then
		print(("FAIL RewardsSpec needs the Studio session store (mode %s); it never writes a real DataStore"):format(DataService.mode(player)))
		return 1
	end
	local key = Config.Data.KeyPrefix .. player.UserId
	local DAY = Config.Events.DaySeconds
	local original = Util.deepCopy(DataService.get(player))

	-- Fake time starts tomorrow 10:00 UTC and stays within six days of the real clock wherever a rejoin follows, so the
	-- logout stamp a release writes (real time) never makes the welcome-back reward ready by itself.
	local function quiet(t: number): number
		while EventsMath.activeEvent(t) do
			t += 600
		end
		return t
	end
	local base = quiet((EventsMath.dayOf(os.time()) + 1) * DAY + 10 * 3600)
	local now = base
	local function setNow(t: number)
		now = t
	end

	local function profile(): any
		return DataService.get(player)
	end
	local function money(): number
		return profile().money
	end
	local function rejoin()
		DataService.release(player)
		DataService.load(player)
		EventsService.onJoin(player)
	end
	local function fresh(t: number)
		DataService.release(player)
		store[key] = nil
		DataService.load(player)
		setNow(quiet(t))
		EventsService.step(0) -- the schedule follows the clock first (no event running)
		EventsService.onJoin(player)
	end
	local function claim(action: string, a: any?): (boolean, string?, any?)
		return EventsService.handle(player, action, a)
	end
	-- One claim: the snapshot says it is ready, it pays exactly the reward it reports, a repeat and a rejoin pay nothing.
	local function once(name: string, action: string, a: any?, repeatReason: string, ready: (snap: any) -> boolean)
		local snap = EventsService.snapshot(player) :: any
		check(name .. ": the panel shows it claimable (green)", ready(snap) and snap.canClaim == true and snap.claimable > 0)
		local before = money()
		local ok, reason, data = claim(action, a)
		check(name .. ": claimed through the server", ok and data and data.reward and money() == before + data.reward.money)
		if not ok then
			print("   reason: " .. tostring(reason))
		end
		local paid = money()
		local ok2, reason2 = claim(action, a)
		check(name .. ": a double claim is refused (" .. repeatReason .. ")", not ok2 and reason2 == repeatReason and money() == paid)
		check(name .. ": the panel no longer shows it claimable", not ready(EventsService.snapshot(player)))
		rejoin()
		local ok3, reason3 = claim(action, a)
		check(name .. ": after a rejoin it is still refused and the money was kept", not ok3 and reason3 == repeatReason and money() == paid)
	end

	EventsService.setClock(function()
		return now
	end)
	local ran, err = pcall(function()
		-- login streak
		fresh(base)
		once("login day 1", "login", nil, "claimed", function(s)
			return not s.login.claimed
		end)
		check("login: streak 1 stored", profile().events.login.streak == 1)
		setNow(quiet(base + DAY))
		local ok, _, d = claim("login")
		check("login: the next UTC day continues the streak", ok and d.streak == 2)
		setNow(quiet(base + 3 * DAY))
		ok, _, d = claim("login")
		check("login: a missed day restarts at day 1", ok and d.streak == 1)

		-- free 4-hour chest
		fresh(base)
		once("free chest", "chest", nil, "wait", function(s)
			return s.chestWait == 0
		end)
		local start = now
		setNow(start + Config.Events.ChestSeconds - 1)
		local okw, rw, dw = claim("chest")
		check("chest: one second early is refused with the wait", not okw and rw == "wait" and dw.wait == 1 and (EventsService.snapshot(player) :: any).chestWait == 1)
		setNow(start + Config.Events.ChestSeconds)
		check("chest: opens again after 4 hours", (claim("chest")))

		-- 21-day calendar with missed-day recovery
		fresh(base)
		once("calendar day 1", "calendar", 1, "claimed", function(s)
			return s.calendar.days[1].status == "today"
		end)
		local _, lockedReason = claim("calendar", 2)
		check("calendar: tomorrow's day is locked", lockedReason == "locked")
		local calStart = profile().events.calendar.start
		setNow(quiet(base + 3 * DAY))
		local snap = EventsService.snapshot(player) :: any
		check("calendar: days 2 and 3 are missed (claimable), day 4 is today", snap.calendar.days[2].status == "missed" and snap.calendar.days[3].status == "missed" and snap.calendar.days[4].status == "today")
		once("calendar missed day 2", "calendar", 2, "claimed", function(s)
			return s.calendar.days[2].status == "missed"
		end)
		check("calendar: the cycle start survived the rejoins", profile().events.calendar.start == calStart)
		setNow(quiet(base + (3 + Config.Events.CalendarRecoveryDays) * DAY))
		local _, expired = claim("calendar", 3)
		check("calendar: a missed day expires after the recovery window", expired == "expired")
		local _, bad = claim("calendar", 99)
		check("calendar: an unknown day is refused", bad == "bad_day")

		-- playtime rewards
		fresh(base)
		local _, notYet = claim("playtime", "p5")
		check("playtime: not ready before 5 minutes", notYet == "not_yet" and not (EventsService.snapshot(player) :: any).playtime.rewards[1].ready)
		for _ = 1, 10 do
			EventsService.step(30) -- ten server ticks of 30 s present
		end
		once("playtime 5 min", "playtime", "p5", "claimed", function(s)
			return s.playtime.rewards[1].ready and not s.playtime.rewards[1].claimed
		end)
		local _, p15 = claim("playtime", "p15")
		check("playtime: the 15-minute reward is not ready yet", p15 == "not_yet")

		-- daily and weekly missions
		fresh(base)
		local list = (EventsService.snapshot(player) :: any).missions
		local daily, weekly
		for _, m in list do
			if m.kind == "daily" and not daily then
				daily = m
			elseif m.kind == "weekly" and not weekly then
				weekly = m
			end
		end
		local _, mNot = claim("mission", daily.id)
		check("missions: not ready without progress", mNot == "not_yet")
		local r = profile().records
		r.escapes += 100
		r.lifetimeMoney += 1e6
		r.visitsMade += 5
		r.trades += 5
		for i = 1, 10 do
			profile().discovered[WorldData.roster[i].id] = { first = now, mutations = { Normal = true } }
		end
		once("daily mission " .. daily.id, "mission", daily.id, "claimed", function(s)
			for _, m in s.missions do
				if m.id == daily.id then
					return m.ready and not m.claimed
				end
			end
			return false
		end)
		once("weekly mission " .. weekly.id, "mission", weekly.id, "claimed", function(s)
			for _, m in s.missions do
				if m.id == weekly.id then
					return m.ready and not m.claimed
				end
			end
			return false
		end)

		-- welcome back
		fresh(base)
		DataService.release(player)
		store[key].profile.lastLogout = now - (Config.Events.ReturnDays + 1) * DAY
		DataService.load(player)
		EventsService.onJoin(player)
		once("welcome back", "returning", nil, "nothing", function(s)
			return s.returning == true
		end)

		-- world event: the final reward is paid once to an attendee when the event ends
		fresh(base)
		local ev = EventsMath.upcoming(now)
		setNow(ev.startsAt + 1)
		EventsService.step(0)
		check("world: the event started on the server", workspace:GetAttribute("WorldEvent") == ev.id)
		EventsService.step(20)
		EventsService.step(20)
		local active = (EventsService.snapshot(player) :: any).world.active
		check("world: 40 s of presence counted", active and active.attended == 40)
		local before = money()
		setNow(ev.endsAt)
		EventsService.step(0) -- ends it and settles everyone (task.spawn runs at once: nothing yields)
		local paidMoney = money()
		check("world: the end reward was paid once", paidMoney >= before + ev.def.Money and profile().events.world.claimed[tostring(ev.slot)] ~= nil and workspace:GetAttribute("WorldEvent") == nil)
		EventsService.step(0)
		rejoin()
		check("world: another tick and a rejoin pay nothing more", money() == paidMoney)
		check("world: the panel shows the last paid reward", ((EventsService.snapshot(player) :: any).world.lastPaid or {}).name == ev.def.Name)

		-- achievements (paid when the record reaches the goal)
		fresh(base)
		profile().records.escapes = 1
		local got = SocialService.checkAchievements(player)
		check("achievements: First Escape pays once", #got == 1 and got[1].id == "first_escape" and money() == got[1].reward)
		local m1 = money()
		check("achievements: a repeat check pays nothing", #SocialService.checkAchievements(player) == 0 and money() == m1)
		rejoin()
		check("achievements: after a rejoin nothing is paid twice", #SocialService.checkAchievements(player) == 0 and money() == m1)

		-- the remote's own path: every request is answered
		local okBad, badReq = EventsService.request(player, "hack", nil)
		check("request: an unknown action is answered bad_request", not okBad and badReq == "bad_request")
		local limited = false
		for _ = 1, Config.Events.EventsRateCount do
			EventsService.request(player, "sync", nil)
		end
		local okRate, rate = EventsService.request(player, "login", nil)
		limited = not okRate and rate == "rate"
		check("request: over the rate limit a claim is answered rate and pays nothing", limited and profile().events.login.day == -1)
	end)
	EventsService.setClock(nil)
	if not ran then
		check("spec ran without an error: " .. tostring(err), false)
	end

	-- read-only profile (a failed load): nothing may look claimable and every claim is answered "readonly"
	DataService.release(player)
	DataService.setBackend({ update = function()
		return false, "DataStore down (spec)"
	end })
	DataService.load(player) -- yields through the retries; the clock is the real one again
	DataService.setBackend(nil)
	local ro = EventsService.snapshot(player) :: any
	check("read-only: mode readonly, nothing claimable", DataService.mode(player) == "readonly" and ro.canClaim == false and ro.claimable == 0)
	local before = money()
	local ok, reason = EventsService.handle(player, "login", nil)
	check("read-only: a claim is answered readonly and pays nothing", not ok and reason == "readonly" and money() == before)
	check("read-only: no achievement is paid", #SocialService.checkAchievements(player) == 0)

	-- put the player's own profile back
	DataService.release(player)
	store[key] = { profile = original }
	DataService.load(player)
	EventsService.onJoin(player)
	EconomyService.refresh(player)
	TrainingService.refresh(player)
	ProgressionService.sync(player)
	SocialService.sync(player)
	check("the player's own profile is back", DataService.mode(player) == "studio_memory" and money() == original.money)

	print(if failures == 0 then "ALL PASS" else (failures .. " FAILED"))
	return failures
end
