--!strict
-- Pure shot-session rules (no Players / remotes) so they can be spec'd headlessly.
-- ShotService wires this to the game; tests/node/mirror.js mirrors it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))

export type Session = { startedAt: number }
export type State = {
	session: Session?,
	cooldownUntil: number,
}

local ShotLogic = {}

function ShotLogic.newState(): State
	return { session = nil, cooldownUntil = 0 }
end

-- A captured runner may retry immediately: the cooldown is dropped, nothing else changes.
function ShotLogic.clearCooldown(state: State)
	state.cooldownUntil = 0
end

export type Begin = { ok: boolean, reason: Types.ShotRejection? }

function ShotLogic.begin(state: State, now: number, onPad: boolean): Begin
	if state.session then
		return { ok = false, reason = "busy" }
	end
	if now < state.cooldownUntil then
		return { ok = false, reason = "cooldown" }
	end
	if not onPad then
		return { ok = false, reason = "out_of_pad" }
	end
	state.session = { startedAt = now }
	return { ok = true }
end

-- Cancelling is always safe: it clears the session and applies no cooldown.
function ShotLogic.cancel(state: State): boolean
	local had = state.session ~= nil
	state.session = nil
	return had
end

export type Release = {
	ok: boolean,
	reason: Types.ShotRejection?,
	tier: Types.TierName?,
	meter: number?,
	distance: number?,
	flightTime: number?,
}

function ShotLogic.release(
	state: State,
	now: number,
	claimedElapsed: any,
	onPad: boolean,
	power: number,
	speedLevel: number,
	assist: number?
): Release
	local session = state.session
	if not session then
		return { ok = false, reason = "not_charging" }
	end
	state.session = nil -- any outcome ends the session
	local elapsed = now - session.startedAt
	if not Util.isFiniteNumber(claimedElapsed)
		or math.abs((claimedElapsed :: number) - elapsed) > Config.Shot.TimestampTolerance
	then
		return { ok = false, reason = "bad_timestamp" }
	end
	if elapsed > Config.Shot.MaxChargeSeconds then
		return { ok = false, reason = "timeout" }
	end
	if elapsed < Config.Shot.MinHoldSeconds then
		return { ok = false, reason = "too_short" }
	end
	if not onPad then
		return { ok = false, reason = "out_of_pad" }
	end
	local prediction = LaunchMath.predict(power, speedLevel, math.min(1, LaunchMath.meterValue(elapsed) + (assist or 0)))
	local flight = LaunchMath.flightTime(prediction.distance)
	state.cooldownUntil = now + flight + Config.Shot.CooldownSeconds
	return {
		ok = true,
		tier = prediction.tier,
		meter = prediction.meter,
		distance = prediction.distance,
		flightTime = flight,
	}
end

return ShotLogic
