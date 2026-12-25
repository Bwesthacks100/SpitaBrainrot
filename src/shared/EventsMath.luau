--!strict
-- Pure calendar, season, schedule and reward-text math for Events. Everything takes a server time
-- (os.time, seconds since the epoch, UTC); nothing reads a clock. tests/node/eventsmirror.js mirrors it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))

local E = Config.Events
local EventsMath = {}

function EventsMath.defaults(): { [string]: any }
	return {
		chestAt = 0,
		login = { day = -1, streak = 0 },
		playtime = { day = -1, seconds = 0, claimed = {} },
		missions = { day = -1, week = -1, daily = {}, weekly = {}, base = {}, wbase = {}, claimed = {} },
		calendar = { start = -1, claimed = {} },
		returning = { accounted = 0, ready = false },
		world = { seconds = {}, claimed = {} },
	}
end

-- Fills and repairs the events block of a loaded profile; also adds `cosmetics`.
function EventsMath.clean(raw: any)
	local d = EventsMath.defaults()
	if type(raw.events) ~= "table" then
		raw.events = d
	end
	local ev = raw.events
	if not Util.isFiniteNumber(ev.chestAt) then
		ev.chestAt = 0
	end
	for k, v in d do
		if type(v) == "table" then
			if type(ev[k]) ~= "table" then
				ev[k] = v
			else
				for k2, v2 in v do
					if type(v2) ~= type(ev[k][k2]) then
						ev[k][k2] = v2
					end
				end
			end
		end
	end
	if type(raw.cosmetics) ~= "table" then
		raw.cosmetics = {}
	end
end

-- ---- dates ----

function EventsMath.dayOf(t: number): number
	return math.floor(t / E.DaySeconds)
end

-- 0 = Sunday ... 6 = Saturday (day 0 of the epoch was a Thursday).
function EventsMath.weekday(day: number): number
	return (day + 4) % 7
end

-- Weeks start on Monday.
function EventsMath.weekOf(day: number): number
	return math.floor((day + 3) / 7)
end

function EventsMath.civil(day: number): (number, number, number)
	local z = day + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	local mp = math.floor((5 * doy + 2) / 153)
	local d = doy - math.floor((153 * mp + 2) / 5) + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	if m <= 2 then
		y += 1
	end
	return y, m, d
end

function EventsMath.daysFromCivil(y: number, m: number, d: number): number
	if m <= 2 then
		y -= 1
	end
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local doy = math.floor((153 * (m + (if m > 2 then -3 else 9)) + 2) / 5) + d - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

-- Western Easter Sunday (anonymous Gregorian algorithm): month, day.
function EventsMath.easter(y: number): (number, number)
	local a = y % 19
	local b = math.floor(y / 100)
	local c = y % 100
	local d = math.floor(b / 4)
	local e = b % 4
	local f = math.floor((b + 8) / 25)
	local g = math.floor((b - f + 1) / 3)
	local h = (19 * a + b - d - g + 15) % 30
	local i = math.floor(c / 4)
	local k = c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = math.floor((a + 11 * h + 22 * l) / 451)
	local month = math.floor((h + l - 7 * m + 114) / 31)
	local day = (h + l - 7 * m + 114) % 31 + 1
	return month, day
end

local function mmdd(s: string): number
	return (tonumber(s:sub(1, 2)) :: number) * 100 + (tonumber(s:sub(4, 5)) :: number)
end

-- The first configured season that covers this day, or nil.
function EventsMath.season(day: number): any?
	local y, m, d = EventsMath.civil(day)
	local x = m * 100 + d
	for _, s in Config.Seasons do
		if s.Easter then
			local em, ed = EventsMath.easter(y)
			local e = EventsMath.daysFromCivil(y, em, ed)
			if day >= e - s.Before and day <= e + s.After then
				return s
			end
		else
			local from, to = mmdd(s.From), mmdd(s.To)
			if (from <= to and x >= from and x <= to) or (from > to and (x >= from or x <= to)) then
				return s
			end
		end
	end
	return nil
end

-- Saturday and Sunday run one weekend rotation, chosen by the week.
function EventsMath.weekend(day: number): any?
	local w = EventsMath.weekday(day)
	if w ~= 6 and w ~= 0 then
		return nil
	end
	local list = Config.WeekendRotation
	return list[EventsMath.weekOf(day) % #list + 1]
end

-- The season and weekend bonuses that apply on this day.
function EventsMath.bonus(t: number): { income: number, luck: number, mutation: number, names: { string } }
	local day = EventsMath.dayOf(t)
	local out = { income = 0, luck = 0, mutation = 0, names = {} :: { string } }
	for _, s in { EventsMath.season(day), EventsMath.weekend(day) } do
		out.income += s.Income
		out.luck += s.Luck
		out.mutation += s.Mutation
		table.insert(out.names, s.Name)
	end
	return out
end

-- ---- scheduled world events ----

local function hash(n: number): number
	return (n * 2654435761) % 4294967296
end

function EventsMath.slotOf(t: number): number
	return math.floor(t / E.WorldPeriod)
end

-- The one event of a slot: same answer on every server.
function EventsMath.eventOf(slot: number): { slot: number, id: string, def: any, startsAt: number, endsAt: number }
	local def = Config.WorldEvents[hash(slot) % #Config.WorldEvents + 1]
	local room = E.WorldPeriod - E.WorldDuration - E.WorldWarnSeconds
	local startsAt = slot * E.WorldPeriod + E.WorldWarnSeconds + hash(slot + 7919) % room
	return { slot = slot, id = def.Id, def = def, startsAt = startsAt, endsAt = startsAt + E.WorldDuration }
end

function EventsMath.activeEvent(t: number): any?
	local ev = EventsMath.eventOf(EventsMath.slotOf(t))
	if t >= ev.startsAt and t < ev.endsAt then
		return ev
	end
	return nil
end

-- The next event to start (never the one running now, so the World tab's "Next" is a different event).
function EventsMath.upcoming(t: number): any
	local slot = EventsMath.slotOf(t)
	local ev = EventsMath.eventOf(slot)
	if t < ev.startsAt then
		return ev
	end
	return EventsMath.eventOf(slot + 1)
end

-- ---- seven-day login, calendar ----

function EventsMath.loginReward(streak: number): any
	local list = Config.LoginRewards
	return list[(streak - 1) % #list + 1]
end

-- The cycle must restart when it never began, ran out of its recovery window or was finished.
function EventsMath.calendarStale(cal: any, today: number): boolean
	if cal.start < 0 then
		return true
	end
	local index = today - cal.start + 1
	return index > E.CalendarDays + E.CalendarRecoveryDays or (index > E.CalendarDays and next(cal.claimed) ~= nil and EventsMath.claimedCount(cal) >= E.CalendarDays)
end

function EventsMath.claimedCount(cal: any): number
	local n = 0
	for _ in cal.claimed do
		n += 1
	end
	return n
end

-- Status of day d: claimed | today | missed (claimable) | locked | expired.
function EventsMath.calendarStatus(cal: any, today: number, d: number): string
	if cal.claimed[tostring(d)] ~= nil then
		return "claimed"
	end
	local index = today - cal.start + 1
	if d > index then
		return "locked"
	end
	if d == index then
		return "today"
	end
	if index - d > E.CalendarRecoveryDays then
		return "expired"
	end
	return "missed"
end

function EventsMath.calendarReward(d: number): any?
	for _, r in Config.CalendarRewards do
		if r.Day == d then
			return r
		end
	end
	return nil
end

-- ---- missions ----

-- `count` distinct pool indexes chosen from `key` (a day or week number): same for everyone, changes every period.
function EventsMath.pick(pool: { any }, key: number, count: number): { any }
	local out, used = {}, {}
	local h = hash(key + 1)
	local n = math.min(count, #pool)
	while #out < n do
		local i = h % #pool + 1
		if not used[i] then
			used[i] = true
			table.insert(out, pool[i])
		end
		h = hash(h + 104729)
	end
	return out
end

function EventsMath.missionById(id: string): any?
	for _, list in { Config.DailyMissions, Config.WeeklyMissions } do
		for _, m in list do
			if m.Id == id then
				return m
			end
		end
	end
	return nil
end

-- ---- display ----

local function packOf(id: string): any?
	for _, p in Config.Packs do
		if p.Id == id then
			return p
		end
	end
	return nil
end

local function moneyText(r: any): string
	local t = ("$%d+"):format(r.Money or 0)
	if r.Seconds then
		t ..= (" (or %d min of income)"):format(math.floor(r.Seconds / 60))
	end
	return t
end

-- What a reward is, with every quantity spelled out and an icon per kind: { icon, text }. A pack is
-- opened up so its fixed contents are visible before it is claimed.
function EventsMath.rewardParts(r: any): { { icon: string, text: string } }
	local out = {}
	if r.Pack then
		local p = packOf(r.Pack)
		if p then
			local inner = { moneyText(p) }
			if p.Shards then
				table.insert(inner, p.Shards .. " shards")
			end
			table.insert(out, { icon = "🎁", text = ("%s: %s"):format(p.Name, table.concat(inner, ", ")) })
		end
	end
	if r.Money or r.Seconds then
		table.insert(out, { icon = "💰", text = moneyText(r) })
	end
	if r.Shards then
		table.insert(out, { icon = "💎", text = r.Shards .. " shards" })
	end
	if r.Cosmetic then
		table.insert(out, { icon = "🎨", text = (r.Label or r.Cosmetic) .. " x1" })
	end
	if r.Creature then
		table.insert(out, { icon = "🐾", text = ((r.Mutation and r.Mutation .. " ") or "") .. r.Creature .. " x1" })
	end
	if r.Exclusive then
		table.insert(out, { icon = "⭐", text = r.Exclusive .. " x1 (exclusive)" })
	end
	return out
end

function EventsMath.rewardText(r: any): string
	local parts = {}
	for _, p in EventsMath.rewardParts(r) do
		table.insert(parts, p.icon .. " " .. p.text)
	end
	return table.concat(parts, "  ")
end

return EventsMath
