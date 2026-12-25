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
-- ASK-54: both cheek bubbles match the face / skin colour.
local skin = SpitAnimator.skinColor(char)
local cheeksSeen = 0
for _, c in (char:FindFirstChild("Head") :: BasePart):GetChildren() do
	if c.Name == "SpitCheek" and c:IsA("BasePart") then
		cheeksSeen += 1
		assert(c.Color == skin, "cheek colour " .. tostring(c.Color) .. " is not the skin colour " .. tostring(skin))
	end
end
assert(cheeksSeen == 2, "expected 2 cheek bubbles, saw " .. cheeksSeen)
SpitAnimator.cancel()
assert(moved < 0.5, ("HumanoidRootPart moved %.2f studs while charging"):format(moved))
print("Animator spec PASS: moved " .. moved)
