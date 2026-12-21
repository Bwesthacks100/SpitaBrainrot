--!strict
-- Live client: test actual source-texture offsets and graphics/reduced-motion gating.
local p = game.Players.LocalPlayer
local state = require(p.PlayerScripts.Client.ClientState)
local settings = require(p.PlayerScripts.Client.SettingsApply)
local old = table.clone(state.settings)
local root = p.Character:WaitForChild("HumanoidRootPart")
local prior = root.CFrame
local zone
for _, z in workspace.Alley.Zones:GetChildren() do
 if z:GetAttribute("Theme") == "Golden Kingdom" then zone = z end
end
assert(zone, "gold zone")
local floor = zone.ImportedStaticVisuals.SuppliedFloor
local texture = floor:FindFirstChildOfClass("Texture")
assert(texture and floor:GetAttribute("SourceModelId") == "3049278531", "source water texture")
root.CFrame = CFrame.new(floor.Position + Vector3.new(0, 4, 0))
local test = table.clone(old)
test.graphics = 3
test.reducedCameraMotion = false
settings.apply(test)
local before = texture.OffsetStudsU
task.wait(0.45)
local moving = texture.OffsetStudsU
assert(math.abs(moving - before) > 0.05, "water texture did not move nearby")
test.reducedCameraMotion = true
settings.apply(test)
task.wait(0.1)
local stopped = texture.OffsetStudsU
task.wait(0.3)
assert(texture.OffsetStudsU == stopped, "reduced motion should stop water")
test.reducedCameraMotion = false
test.graphics = 1
settings.apply(test)
task.wait(0.1)
stopped = texture.OffsetStudsU
task.wait(0.3)
assert(texture.OffsetStudsU == stopped, "low graphics should stop water")
settings.apply(old)
root.CFrame = prior
print("WaterMotion actual texture offset and settings PASS")
