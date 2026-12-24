--!strict
-- Pure training maths (ASK-47) shared by the server (authority) and the client (display): the treadmill and spit
-- platform tier rows, the gain of one treadmill tick or platform hit, tier purchase checks and the tier a v7 save
-- starts on. No Instances, no clocks. tests/node/mirror.js mirrors every function here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))

local T = Config.Training
local TrainingMath = {}

export type Track = "Treadmill" | "SpitPlatform"
export type Check = { ok: boolean, reason: string?, cost: number, need: number }

TrainingMath.tracks = { "Treadmill", "SpitPlatform" } :: { Track }

local function rows(track: string): { any }?
	if track == "Treadmill" then
		return Config.Treadmill.Tiers
	elseif track == "SpitPlatform" then
		return Config.SpitPlatform.Tiers
	end
	return nil
end

function TrainingMath.isTrack(track: any): boolean
	return type(track) == "string" and rows(track) ~= nil
end

function TrainingMath.maxTier(track: string): number
	local r = rows(track)
	return if r then #r else 0
end

-- The row for `tier` (clamped to the table), or nil for an unknown track.
function TrainingMath.row(track: string, tier: number): any?
	local r = rows(track)
	if not r then
		return nil
	end
	local i = if Util.isFiniteNumber(tier) then math.clamp(math.floor(tier), 1, #r) else 1
	return r[i]
end

-- A saved tier made safe: an integer from 1 to the last row.
function TrainingMath.cleanTier(track: string, tier: any): number
	if not Util.isFiniteNumber(tier) then
		return 1
	end
	return math.clamp(math.floor(tier), 1, math.max(1, TrainingMath.maxTier(track)))
end

-- The stat a track raises: the speed level for the treadmill, spit power for the platform.
function TrainingMath.requirement(track: string, row: any): number
	return if track == "Treadmill" then row.MinSpeedRequirement else row.MinPowerRequirement
end

function TrainingMath.cap(track: string): number
	return if track == "Treadmill" then T.MaxSpeedLevel else T.MaxPower
end

-- Permanent training multiplier from rebirths (Config.Progression.TrainingPerRebirth).
function TrainingMath.multiplier(rebirths: number): number
	return 1 + Config.Progression.TrainingPerRebirth * math.max(0, rebirths)
end

-- Speed levels one treadmill tick adds at `tier`.
function TrainingMath.tickGain(tier: number, rebirths: number): number
	local row = TrainingMath.row("Treadmill", tier) :: any
	return row.SpeedGainPerTick * TrainingMath.multiplier(rebirths)
end

-- The charge tier of a platform hit: the shot tiers, with the platform tier's SuperWindow widening Super Perfect.
function TrainingMath.hitTier(meter: number, tier: number): string
	local row = TrainingMath.row("SpitPlatform", tier) :: any
	local m = math.clamp(meter, 0, 1)
	if m >= Config.Tiers.SuperPerfect.Meter - row.SuperWindow then
		return "SuperPerfect"
	end
	local result = "Weak"
	for _, name in Config.Tiers.Order do
		if m >= (Config.Tiers :: any)[name].Meter then
			result = name
		end
	end
	return result
end

-- Power one platform hit adds: the tier's gain times the charge multiplier (Super Perfect also times the bonus).
function TrainingMath.hitGain(tier: number, chargeTier: string, rebirths: number): number
	local row = TrainingMath.row("SpitPlatform", tier) :: any
	local spec = (Config.Tiers :: any)[chargeTier]
	local mult = if spec then spec.Multiplier else Config.Tiers.Weak.Multiplier
	if chargeTier == "SuperPerfect" then
		mult *= T.SuperPerfectBonus
	end
	return row.PowerGainPerHit * mult * TrainingMath.multiplier(rebirths)
end

-- Adds `gain` to `stat` without passing the track's cap. Returns the new value and what was actually added.
function TrainingMath.add(track: string, stat: number, gain: number): (number, number)
	local cap = TrainingMath.cap(track)
	if stat >= cap then
		return stat, 0 -- legacy upgrades could start from a higher baseline
	end
	local after = math.min(cap, math.max(stat, stat + gain))
	return after, after - stat
end

-- Whether the next tier can be bought now: the tier above `tier`, its price and requirement.
function TrainingMath.canBuy(track: string, tier: number, stat: number, money: number): Check
	local r = rows(track)
	if not r then
		return { ok = false, reason = "bad_track", cost = 0, need = 0 }
	end
	local nextRow = r[tier + 1]
	if not nextRow then
		return { ok = false, reason = "max_level", cost = 0, need = 0 }
	end
	local need = TrainingMath.requirement(track, nextRow)
	if not (Util.isFiniteNumber(stat) and Util.isFiniteNumber(money)) then
		return { ok = false, reason = "bad_state", cost = nextRow.CashCost, need = need }
	end
	if stat < need then
		return { ok = false, reason = "needs_training", cost = nextRow.CashCost, need = need }
	end
	if money < nextRow.CashCost then
		return { ok = false, reason = "unaffordable", cost = nextRow.CashCost, need = need }
	end
	return { ok = true, cost = nextRow.CashCost, need = need }
end

-- The tier a save without one starts on (migration 7 -> 8): the highest tier whose requirement the stat already meets.
function TrainingMath.qualifiedTier(track: string, stat: number): number
	local r = rows(track)
	if not r or not Util.isFiniteNumber(stat) then
		return 1
	end
	local best = 1
	for i, row in r do
		if stat >= TrainingMath.requirement(track, row) then
			best = i
		end
	end
	return best
end

-- The treadmill sign's two lines for `tier` (ASK-51): "X{n} SPEED", n being the tier's gain per tick relative to
-- tier 1 to one decimal ("X2", "X1.1"), and "Requirement: N", the MinSpeedRequirement that tier's purchase checks.
function TrainingMath.signText(tier: number): (string, string)
	local row = TrainingMath.row("Treadmill", tier) :: any
	local n = math.floor(row.SpeedGainPerTick / Config.Treadmill.Tiers[1].SpeedGainPerTick * 10 + 0.5) / 10
	local x = if n % 1 == 0 then tostring(math.floor(n)) else ("%.1f"):format(n)
	return ("X%s SPEED"):format(x), "Requirement: " .. EconomyText.fmt(row.MinSpeedRequirement)
end

-- Display data for one track (the shop panel and the training HUD).
function TrainingMath.describe(track: string, tier: number, stat: number, money: number, rebirths: number): { [string]: any }
	local row = TrainingMath.row(track, tier) :: any
	local check = TrainingMath.canBuy(track, tier, stat, money)
	local nextRow = TrainingMath.row(track, tier + 1)
	local gain = if track == "Treadmill" then TrainingMath.tickGain(tier, rebirths) else TrainingMath.hitGain(tier, "Great", rebirths)
	return {
		track = track, tier = tier, max = TrainingMath.maxTier(track), look = row.Look, grade = row.Grade, stat = stat, cap = TrainingMath.cap(track),
		gain = gain, nextGain = if nextRow and tier < TrainingMath.maxTier(track) then (if track == "Treadmill" then TrainingMath.tickGain(tier + 1, rebirths) else TrainingMath.hitGain(tier + 1, "Great", rebirths)) else nil,
		cost = if tier < TrainingMath.maxTier(track) then check.cost else nil, need = if tier < TrainingMath.maxTier(track) then check.need else nil,
		canBuy = check.ok, reason = check.reason, multiplier = TrainingMath.multiplier(rebirths),
	}
end

return TrainingMath
