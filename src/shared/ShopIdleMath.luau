--!strict
-- Pure idle pose for the shop workers: a slow pace along the counter with a small yaw sway.
-- Offsets are relative to the worker's standing spot (x along the counter, z toward/away from it) and are
-- always clamped to the small box behind the counter, so a worker can never reach the prompt or leave the shop.
local Config = require(script.Parent:WaitForChild("Config"))

local ShopIdleMath = {}

export type Pose = { x: number, z: number, yaw: number }

-- t: seconds, phase: per-worker offset in radians so the two shops do not move in lockstep.
-- reduced: reduced motion is on, so the worker stands still at its spot.
function ShopIdleMath.pose(t: number, phase: number, reduced: boolean): Pose
	if reduced then
		return { x = 0, z = 0, yaw = 0 }
	end
	local W = Config.ShopWorker
	local a = t * 2 * math.pi / W.PaceSeconds + phase
	local x = math.clamp(W.BoxHalfWidth * math.sin(a), -W.BoxHalfWidth, W.BoxHalfWidth)
	local z = math.clamp(W.BoxHalfDepth * math.sin(2 * a), -W.BoxHalfDepth, W.BoxHalfDepth)
	-- Turns toward the way it is walking: yaw follows the sign of the velocity (cos a).
	local yaw = math.clamp(-math.cos(a) * W.SwayDegrees, -W.SwayDegrees, W.SwayDegrees)
	return { x = x, z = z, yaw = yaw }
end

function ShopIdleMath.inBox(p: Pose): boolean
	local W = Config.ShopWorker
	return math.abs(p.x) <= W.BoxHalfWidth + 1e-6 and math.abs(p.z) <= W.BoxHalfDepth + 1e-6
end

return ShopIdleMath
