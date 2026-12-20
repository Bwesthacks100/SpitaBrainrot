--!strict
-- Run in a live client after bootstrap; restores the original settings and removes the fixture.
local player = game:GetService("Players").LocalPlayer
local client = player.PlayerScripts.Client
local state = require(client.ClientState)
local apply = require(client.SettingsApply)
local original = table.clone(state.settings)
local model = Instance.new("Model")
local part = Instance.new("Part")
part.Anchored = true
part.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 0, -10))
part.Parent = model
model.PrimaryPart = part
model:SetAttribute("Idle", "spin")
local function settings(reduced: boolean)
	local copy = table.clone(original)
	copy.reducedCameraMotion = reduced
	apply.apply(copy)
end
local function check()
	settings(false)
	model.Parent = workspace:WaitForChild("Bases")
	task.wait(0.2)
	local before = model:GetPivot()
	task.wait(0.4)
	assert(not before:FuzzyEq(model:GetPivot(), 0.001), "spin did not animate normally")
	settings(true)
	task.wait(0.15)
	local reduced = model:GetPivot()
	task.wait(0.4)
	assert(reduced:FuzzyEq(model:GetPivot(), 0.001), "creature moved with reduced motion")
	settings(false)
	task.wait(0.4)
	assert(not reduced:FuzzyEq(model:GetPivot(), 0.001), "spin did not resume")
end
local ok, err = pcall(check)
model:Destroy()
apply.apply(original)
assert(ok, err)
print("CreatureMotion regression PASS")
