--!strict
-- Pure launch / balance logic. No Roblox services, so it runs on server and client
-- and mirrors tests/node/mirror.js. Values come from Config (balance.md).

local Config = require(script.Parent.Config)
local Util = require(script.Parent.Util)
local Types = require(script.Parent.Types)

local B = Config.Balance
local LaunchMath = {}

-- Meter oscillates 0 -> 1 -> 0 with period `period`; peak (1) at half period.
function LaunchMath.meterValue(elapsed: number, period: number?): number
	local p = period or Config.Shot.MeterPeriod
	local phase = (elapsed % p) / p
	if phase < 0.5 then
		return phase * 2
	end
	return 2 - phase * 2
end

function LaunchMath.tierForMeter(meter: number): Types.TierName
	local result: Types.TierName = "Weak"
	for _, name in Config.Tiers.Order do
		if meter >= Config.Tiers[name].Meter then
			result = name :: Types.TierName
		end
	end
	return result
end

function LaunchMath.tierMultiplier(tier: Types.TierName): number
	return Config.Tiers[tier].Multiplier
end

-- D = 40 * (power / 10)^1.15 * charge
function LaunchMath.distance(power: number, charge: number): number
	return B.BaseDistance * (power / B.PowerReference) ^ B.PowerExponent * charge
end

function LaunchMath.wallSpeed(d: number): number
	return B.WallBase + B.WallPerDistance * d
end

function LaunchMath.runnerSpeed(level: number): number
	return B.RunnerBase + B.RunnerPerLevel * level
end

function LaunchMath.lead(d: number): number
	return math.max(B.LeadMin, B.LeadFraction * d)
end

-- Seconds spare = wall arrival at the safe line - runner arrival. Never rubber-bands.
function LaunchMath.spareSeconds(d: number, level: number): number
	return (d + LaunchMath.lead(d)) / LaunchMath.wallSpeed(d) - d / LaunchMath.runnerSpeed(level)
end

function LaunchMath.riskLabel(spare: number): Types.RiskLabel
	local R = Config.Risk
	if spare >= R.ComfortableSpare then
		return "comfortable"
	elseif spare >= R.CloseSpare then
		return "close"
	elseif spare >= R.DangerousSpare then
		return "dangerous"
	end
	return "upgrade"
end

-- First matching inclusive bound on unrounded distance.
function LaunchMath.rarityFor(d: number): string
	for _, entry in Config.Rarity do
		if d <= entry.Bound then
			return entry.Name
		end
	end
	return Config.Rarity[#Config.Rarity].Name
end

export type Prediction = {
	meter: number,
	tier: Types.TierName,
	distance: number,
	spare: number,
	risk: Types.RiskLabel,
	rarity: string,
}

function LaunchMath.predict(power: number, speedLevel: number, meter: number): Prediction
	local tier = LaunchMath.tierForMeter(meter)
	local d = math.min(LaunchMath.distance(power, LaunchMath.tierMultiplier(tier)), Config.Shot.MaxDistance)
	local spare = LaunchMath.spareSeconds(d, speedLevel)
	return {
		meter = meter,
		tier = tier,
		distance = d,
		spare = spare,
		risk = LaunchMath.riskLabel(spare),
		rarity = LaunchMath.rarityFor(d),
	}
end

-- Horizontal distance from pad centre must be within radius + slack. Height is ignored.
function LaunchMath.isOnPad(pos: Vector3, pad: Types.PadSpec, slack: number): boolean
	if not (Util.isFiniteNumber(pos.X) and Util.isFiniteNumber(pos.Z)) then
		return false
	end
	local dx, dz = pos.X - pad.position.X, pos.Z - pad.position.Z
	local r = pad.radius + slack
	return dx * dx + dz * dz <= r * r
end

function LaunchMath.flightTime(d: number): number
	local F = Config.Flight
	return Util.clamp(F.MinTime + d * F.TimePerStud, F.MinTime, F.MaxTime)
end

function LaunchMath.apexHeight(d: number): number
	local F = Config.Flight
	return Util.clamp(d * F.ApexFraction, F.ApexMin, F.ApexMax)
end

-- Ballistic arc: horizontal linear, vertical parabola. t in [0,1].
function LaunchMath.arcPoint(origin: Vector3, impact: Vector3, apex: number, t: number): Vector3
	local flat = origin:Lerp(impact, t)
	return flat + Vector3.new(0, 4 * apex * t * (1 - t), 0)
end

return LaunchMath
