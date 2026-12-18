--!strict
-- Studio client regression (run in Play mode, client context, e.g. command bar / eval_client_runtime):
--   charging must not move the character. Paste into a LocalScript or run via the command bar.
-- STATUS: not yet run; pending P-008 in state/TESTS.md.
local Players = game:GetService("Players")
local SpitAnimator = require(Players.LocalPlayer.PlayerScripts.Client.SpitAnimator)

local char = Players.LocalPlayer.Character or Players.LocalPlayer.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart") :: BasePart
task.wait(1) -- let the character settle on the ground
local before = root.Position
SpitAnimator.attach(char)
SpitAnimator.beginCharge()
for i = 1, 60 do
	SpitAnimator.setCharge(i / 60, Color3.new(1, 1, 0))
	task.wait()
end
local moved = (root.Position - before).Magnitude
SpitAnimator.cancel()
assert(moved < 0.5, ("HumanoidRootPart moved %.2f studs while charging"):format(moved))
print("Animator spec PASS: moved " .. moved)
