--!strict
-- One local loop routed through the existing Music group. Asset rights and target-place
-- access must be verified before release.
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local BackgroundMusic = {}

function BackgroundMusic.start(assetId: string): Sound?
	if assetId == "" then
		return nil
	end
	local existing = SoundService:FindFirstChild("SpitBackgroundMusic")
	if existing and existing:IsA("Sound") then
		return existing
	end
	local sound = Instance.new("Sound")
	sound.Name = "SpitBackgroundMusic"
	sound.SoundId = assetId
	sound.Looped = true
	sound.Volume = Config.BackgroundMusic.Volume
	sound.SoundGroup = SettingsApply.musicGroup()
	sound.Parent = SoundService
	sound:Play()
	return sound
end

return BackgroundMusic
