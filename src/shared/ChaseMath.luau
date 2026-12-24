--!strict
-- Pure chase maths shared by server (authority) and client (display). Distances are "s": studs
-- from home measured along the alley (home = 0, impact = landing distance). Mirrors tests/node/mirror.js.

local Config = require(script.Parent.Config)
local LaunchMath = require(script.Parent.LaunchMath)
local Util = require(script.Parent.Util)

local ChaseMath = {}

-- Distance from home along the alley for any world position.
function ChaseMath.alongAlley(pos: Vector3, home: Vector3, forward: Vector3): number
	return (pos - home):Dot(forward)
end

-- The wall speed depends only on the actual landing distance, never on the runner's speed level.
function ChaseMath.wallSpeed(landing: number): number
	return LaunchMath.wallSpeed(landing)
end

-- Where the wall's front face starts: landing distance plus the balance lead (balance.md).
function ChaseMath.wallStart(landing: number): number
	return landing + LaunchMath.lead(landing) + Config.Chase.WallSpawnOffset
end

-- Front face position t seconds after RUN.
function ChaseMath.wallPos(start: number, speed: number, t: number): number
	return start - speed * math.max(t, 0)
end

-- Seconds after RUN at which the wall's front reaches the finish line (s = line).
function ChaseMath.wallCrossTime(start: number, speed: number, line: number): number
	return (start - line) / speed
end

-- Positive = wall still behind the runner (farther from home).
function ChaseMath.gap(wallS: number, runnerS: number): number
	return wallS - runnerS
end

-- 0 at the impact point, 1 at home.
function ChaseMath.progress(runnerS: number, landing: number): number
	if landing <= 0 then
		return 1
	end
	return Util.clamp(1 - runnerS / landing, 0, 1)
end

-- Interpolated time at which a runner moving from (s0, t0) to (s1, t1) reached `line`.
-- nil when it did not cross during this step.
function ChaseMath.crossingTime(s0: number, t0: number, s1: number, t1: number, line: number): number?
	if s0 <= line then
		return nil
	end
	if s1 > line then
		return nil
	end
	local span = s0 - s1
	if span <= 0 then
		return t1
	end
	return t0 + (t1 - t0) * ((s0 - line) / span)
end

-- Finish decision. A tie (within one frame) goes to the runner.
function ChaseMath.decide(runnerTime: number, wallTime: number, eps: number): "success" | "captured"
	if runnerTime <= wallTime + eps then
		return "success"
	end
	return "captured"
end

-- True once the wall's front is ahead of the runner by more than the tie allowance.
function ChaseMath.isCaught(gap: number, wallSpeedNow: number, eps: number): boolean
	return gap < -wallSpeedNow * eps
end

-- Home is the visible safe line: runner and wall race to the same physical line.
function ChaseMath.home(): Vector3
	local pad = Config.World.PadPosition
	return Vector3.new(pad.X, pad.Y, Config.World.SafeLineZ)
end

-- Largest spare allowance that can be banked. It covers a bounded replication stall (the server
-- keeps sampling a stale position while the client keeps running) and nothing longer.
function ChaseMath.bankCap(speed: number): number
	return Config.Chase.ProgressSlack + speed * Config.Chase.MaxStallSeconds
end

export type Walker = { x: number, y: number, z: number, bucket: number, t: number }

-- Movement validation against the previous ACCEPTED position. The budget refills at
-- WalkSpeed * SpeedTolerance and is capped at ProgressSlack, so standing still never banks
-- distance for a later teleport. Off-region positions are refused. Returns true when accepted
-- (the walker advances); false means the caller must put the avatar back at (w.x, w.y, w.z).
function ChaseMath.acceptStep(w: Walker, x: number, y: number, z: number, t: number, speed: number): boolean
	local C = Config.Chase
	local dt = math.max(t - w.t, 0)
	w.t = t
	-- Allowance = banked spare (never above the cap) + the travel WalkSpeed authorises for the whole
	-- elapsed interval, so an honest long sampling gap is not punished while idle time cannot be banked.
	local allowance = w.bucket + speed * C.SpeedTolerance * dt
	local cap = ChaseMath.bankCap(speed)
	w.bucket = math.min(allowance, cap)
	if not (Util.isFiniteNumber(x) and Util.isFiniteNumber(y) and Util.isFiniteNumber(z)) then
		return false
	end
	if math.abs(x - Config.World.PadPosition.X) > C.RegionHalfWidth or y > C.RegionMaxY or y < -10 then
		return false
	end
	local d = math.sqrt((x - w.x) ^ 2 + (z - w.z) ^ 2)
	if d > allowance then
		return false
	end
	w.bucket = math.min(allowance - d, cap)
	w.x, w.y, w.z = x, y, z
	return true
end

export type RunPlan = { scale: number, k: number, runnerSpeed: number, wallSpeed: number, wallStart: number, wallTime: number, spare: number }

-- One run on the physical hallway (ASK-47). The run is balanced in logical studs and played in physical ones: wall
-- start, wall speed and runner speed shrink by the zone compression `scale`, then the WalkSpeed soft cap multiplies
-- the runner AND the wall speed by the same k (LaunchMath.capFactor). Every arrival time divides by k, so the
-- outcome is the logical one; the anti-cheat budget (acceptStep, bankCap) follows the capped runner speed.
function ChaseMath.runPlan(logical: number, landing: number, level: number): RunPlan
	local scale = LaunchMath.compression(logical, landing)
	local k = LaunchMath.capFactor(logical, landing, level)
	local wallSpeed = ChaseMath.wallSpeed(logical) * scale * k
	local wallStart = ChaseMath.wallStart(logical) * scale
	return {
		scale = scale,
		k = k,
		runnerSpeed = LaunchMath.walkSpeed(LaunchMath.runnerSpeed(level) * scale), -- = runner * scale * k, never past WalkMax
		wallSpeed = wallSpeed,
		wallStart = wallStart,
		wallTime = ChaseMath.wallCrossTime(wallStart, wallSpeed, 0),
		spare = LaunchMath.spareSeconds(logical, level) / k,
	}
end

-- "speed" if even half the shot would not be safe at this level, otherwise "shorter".
function ChaseMath.suggestion(landing: number, speedLevel: number): "speed" | "shorter"
	if LaunchMath.spareSeconds(landing * 0.5, speedLevel) < Config.Risk.DangerousSpare then
		return "speed"
	end
	return "shorter"
end

-- Roll in [0,1) picks from the fixed list for the rarity.
function ChaseMath.pickCreature(rarity: string, roll: number): string
	local list = (Config.Creatures :: any)[rarity]
	local n = #list
	local i = math.min(n, math.floor(Util.clamp(roll, 0, 0.999999) * n) + 1)
	return list[i]
end

-- Proximity loudness 0..1: silent beyond `range`, full at gap 0.
function ChaseMath.proximity(gap: number, range: number): number
	if gap >= range then
		return 0
	end
	return Util.clamp(1 - math.max(gap, 0) / range, 0, 1)
end

return ChaseMath
