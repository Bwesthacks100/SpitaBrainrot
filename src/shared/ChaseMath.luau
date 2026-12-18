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

-- Lowest s the runner may legitimately have reached t seconds after RUN.
function ChaseMath.minAllowedS(landing: number, t: number, runnerSpeed: number, slack: number): number
	return landing - (runnerSpeed * math.max(t, 0) + slack)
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
