--!strict
-- Pure profile operations for training (ASK-47): a treadmill tick, a spit platform hit and a tier purchase. Server
-- authority; TrainingService decides when a player stands on their station and times every hit on its own clock.
-- The client never sends a stat, a gain, a price or a tier number. tests/node/mirror.js mirrors every function here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))

local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local TrainingLogic = {}

export type Result = { ok: boolean, reason: string?, [string]: any }

local function rebirths(profile: Types.Profile): number
	local pr = profile.progression
	return if pr and Util.isFiniteNumber(pr.rebirths) then pr.rebirths else 0
end

local function stat(profile: Types.Profile, track: string): number
	local v = if track == "Treadmill" then profile.speedLevel else profile.power
	return if Util.isFiniteNumber(v) then v else (if track == "Treadmill" then Config.Balance.StartSpeedLevel else Config.Balance.StartPower)
end

function TrainingLogic.tier(profile: Types.Profile, track: string): number
	return TrainingMath.cleanTier(track, if track == "Treadmill" then profile.treadmillTier else profile.spitPlatformTier)
end

-- One treadmill tick: adds the tier's speed gain (capped). Returns the levels actually added.
function TrainingLogic.tick(profile: Types.Profile): number
	local after, added = TrainingMath.add("Treadmill", stat(profile, "Treadmill"), TrainingMath.tickGain(TrainingLogic.tier(profile, "Treadmill"), rebirths(profile)) * StoreLogic.quantum(profile))
	profile.speedLevel = after
	return added
end

-- One platform hit after a hold of `elapsed` server seconds, with the charge assist `assist` (0..1) added to the
-- meter like a shot. Returns the charge tier and the power actually added.
function TrainingLogic.hit(profile: Types.Profile, elapsed: number, assist: number): Result
	local T = Config.Training
	if not Util.isFiniteNumber(elapsed) or elapsed < Config.Shot.MinHoldSeconds then
		return { ok = false, reason = "too_short" }
	end
	if elapsed > T.HitMaxHoldSeconds then
		return { ok = false, reason = "timeout" }
	end
	local tierNow = TrainingLogic.tier(profile, "SpitPlatform")
	local meter = math.min(1, LaunchMath.meterValue(elapsed) + math.max(0, if Util.isFiniteNumber(assist) then assist else 0))
	local chargeTier = TrainingMath.hitTier(meter, tierNow)
	local after, added = TrainingMath.add("SpitPlatform", stat(profile, "SpitPlatform"), TrainingMath.hitGain(tierNow, chargeTier, rebirths(profile)))
	profile.power = after
	return { ok = true, tier = chargeTier, meter = meter, added = added, total = after }
end

-- Buys the next tier of `track` with the server's own cash, after the stat has reached its requirement.
function TrainingLogic.buyTier(profile: Types.Profile, track: any): Result
	if not TrainingMath.isTrack(track) then
		return { ok = false, reason = "bad_track" }
	end
	local tierNow = TrainingLogic.tier(profile, track)
	local check = TrainingMath.canBuy(track, tierNow, stat(profile, track), profile.money)
	if not check.ok then
		return { ok = false, reason = check.reason, cost = check.cost, need = check.need }
	end
	profile.money -= check.cost
	if track == "Treadmill" then
		profile.treadmillTier = tierNow + 1
	else
		profile.spitPlatformTier = tierNow + 1
	end
	return { ok = true, track = track, tier = tierNow + 1, cost = check.cost }
end

-- Display snapshot for the owning client.
function TrainingLogic.snapshot(profile: Types.Profile): { [string]: any }
	local n = rebirths(profile)
	local treadmill = TrainingMath.describe("Treadmill", TrainingLogic.tier(profile, "Treadmill"), stat(profile, "Treadmill"), profile.money, n)
	treadmill.gain *= StoreLogic.quantum(profile)
	if treadmill.nextGain then treadmill.nextGain *= StoreLogic.quantum(profile) end
	treadmill.quantum = StoreLogic.quantum(profile) > 1
	return {
		money = profile.money,
		rebirths = n,
		Treadmill = treadmill,
		SpitPlatform = TrainingMath.describe("SpitPlatform", TrainingLogic.tier(profile, "SpitPlatform"), stat(profile, "SpitPlatform"), profile.money, n),
	}
end

return TrainingLogic
