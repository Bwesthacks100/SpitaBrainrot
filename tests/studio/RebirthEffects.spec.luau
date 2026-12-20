--!strict
-- Run on a live client after bootstrap. Restore the original local title afterwards.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local head = (player.Character or player.CharacterAdded:Wait()):WaitForChild("Head")
local original = player:GetAttribute("Title")

local function check()
	player:SetAttribute("Title", "Polish test")
	task.wait(0.3)
	local tag = head:FindFirstChild("TitleTag")
	assert(tag and (tag:FindFirstChild("Text") :: TextLabel).Text == "Polish test", "title did not appear")
	player:SetAttribute("Title", "")
	task.wait(0.3)
	assert(not head:FindFirstChild("TitleTag"), "title remains after clearing")
end

local ok, err = pcall(check)
player:SetAttribute("Title", original)
assert(ok, err)
print("RebirthEffects title regression PASS")
