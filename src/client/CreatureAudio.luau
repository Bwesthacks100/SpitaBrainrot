--!strict
-- Plays a creature's catalog sound (WorldData.sounds, keyed by the entry) when it is revealed.

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldData = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WorldData"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local CreatureAudio = {}

function CreatureAudio.play(creature: string?)
	local entry = creature and WorldData.entry(creature)
	if not entry then
		return
	end
	local id, volume, pitch = WorldData.soundSpec(entry)
	local s = Instance.new("Sound")
	s.Name = "CreatureReveal"
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.SoundGroup = SettingsApply.effectsGroup() -- the Effects volume setting
	s.Parent = SoundService
	s.Ended:Connect(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(5, function()
		s:Destroy()
	end)
end

return CreatureAudio
