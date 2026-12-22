--!strict
-- Live client, like WaterMotion.spec: run with eval_client_runtime in Play. The Crystal Caves roof breach burst
-- (client/TunnelBreachFx): counts per graphics level, a quiet burst with reduced motion, a light only without
-- reduced motion from graphics level 2, a noninteractive carrier, and every burst cleaned up.
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local state = require(client.ClientState)
local Fx = require(client.TunnelBreachFx)
local B = require(game.ReplicatedStorage.Shared.Config).TunnelBreach
local oldReduced, oldGraphics = state.reducedMotion, state.graphics
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local prior = root.CFrame
root.CFrame = CFrame.new(2, 4, -360)
for _, case in { { false, 1 }, { false, 2 }, { false, 3 }, { true, 3 } } do
	state.reducedMotion, state.graphics = case[1], case[2]
	local b = Fx.burst(Vector3.new(2, 30, -368)) :: BasePart
	assert(b and not b.CanCollide and not b.CanQuery and not b.CanTouch, "burst carrier")
	for _, spec in B.Emitters do
		local n = if case[1] then spec.Reduced else spec.Counts[case[2]]
		local e = b:FindFirstChild(spec.Name)
		assert((n == 0 and not e) or (e and e:GetAttribute("Emitted") == n and e:GetAttribute("SourceModelId") == B.Source), spec.Name)
	end
	assert((b:FindFirstChildOfClass("PointLight") ~= nil) == (not case[1] and case[2] >= 2), "light only without reduced motion, graphics 2+")
end
-- Far away, nothing plays.
state.reducedMotion, state.graphics = false, 3
assert(Fx.burst((workspace.CurrentCamera :: Camera).CFrame.Position + Vector3.new(0, 0, B.Distance + 50)) == nil, "far bursts are skipped")
task.wait(2.6)
assert(#(workspace :: any).LocalTunnelBreaches:GetChildren() == 0, "bursts are cleaned up")
state.reducedMotion, state.graphics = oldReduced, oldGraphics
root.CFrame = prior
print("TunnelBreachFx client PASS")
