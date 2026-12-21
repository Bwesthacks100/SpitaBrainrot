--!strict
-- Live client, like WaterMotion.spec: run with eval_client_runtime in Play. The server's rigs stay still; the
-- client moves its local copy inside the box, stops (back at the standing spot) with reduced motion, then resumes.
local p = game.Players.LocalPlayer
local state = require(p.PlayerScripts.Client.ClientState)
local Config = require(game.ReplicatedStorage.Shared.Config)
local old = state.reducedMotion
for _, name in { "PowerShop", "SpeedShop" } do
	local worker = workspace.Shops:WaitForChild(name):WaitForChild("Worker") :: Model
	local base = worker:GetAttribute("IdleBase") :: CFrame
	local function offset() return base:PointToObjectSpace(worker:GetPivot().Position) end
	state.reducedMotion = false
	local moved, maxX, maxZ = false, 0, 0
	for _ = 1, 40 do
		local o = offset()
		moved = moved or o.Magnitude > 0.2
		maxX, maxZ = math.max(maxX, math.abs(o.X)), math.max(maxZ, math.abs(o.Z))
		task.wait(0.15)
	end
	assert(moved and maxX <= Config.ShopWorker.BoxHalfWidth + 1e-3 and maxZ <= Config.ShopWorker.BoxHalfDepth + 1e-3, name .. " paces inside its box")
	state.reducedMotion = true
	task.wait(0.3)
	assert(offset().Magnitude < 1e-4, name .. " returns to its spot with reduced motion")
	task.wait(1)
	assert(offset().Magnitude < 1e-4, name .. " stays still with reduced motion")
	state.reducedMotion = false
end
state.reducedMotion = old
print("ShopIdle client PASS")
