--!strict
-- Interface sounds (Config.Audio): clicks, menu open/close, purchases, rebirth, fusion, mutation.
-- They play through the Effects sound group, so the Effects setting controls them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local Sfx = {}

function Sfx.play(name: string)
	local spec = (Config.Audio :: any)[name]
	if not spec then
		return
	end
	local s = Instance.new("Sound")
	s.Name = "Ui" .. name
	s.SoundId = spec.Id
	s.Volume = spec.Volume
	s.PlaybackSpeed = spec.Pitch
	s.SoundGroup = SettingsApply.effectsGroup()
	s.Parent = SoundService
	s.Ended:Connect(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(4, function()
		s:Destroy()
	end)
end

return Sfx
