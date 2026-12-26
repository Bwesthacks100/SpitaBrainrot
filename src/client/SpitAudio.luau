--!strict
-- A server-accepted release plays once at its origin using the shooter's level (10 x spit platform tier).
local Debris = game:GetService("Debris")
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local SpitAudio = {}
local IDS = {
	"rbxassetid://1370363170",
	"rbxassetid://80823876684258",
	"rbxassetid://83972998563394",
	"rbxassetid://118643744751181",
	"rbxassetid://127286425610385",
}

-- Clip lengths, learned from one probe Sound per id so the start offset never runs past a short clip.
local AUDIO = Config.SpitAudio
local lengths: { [string]: number } = {}
for _, id in IDS do
	local probe = Instance.new("Sound")
	probe.SoundId = id
	probe.Parent = script
	if probe.IsLoaded then
		lengths[id] = probe.TimeLength
	else
		probe.Loaded:Once(function() lengths[id] = probe.TimeLength end)
	end
end

-- Playback start for `id`: the configured offset, capped by the clip's length; 0 while the length is unknown.
function SpitAudio.offsetFor(id: string, length: number?): number
	local len = length or lengths[id] or 0
	if len <= 0 then
		return 0
	end
	return math.min(AUDIO.ReleaseOffsetSeconds, len * AUDIO.ReleaseOffsetMaxShare)
end

function SpitAudio.assetFor(level: any): string?
	if type(level) ~= "number" or level ~= level or level < 0 or level > 200 or level % 1 ~= 0 then
		return nil
	end
	local index = if level <= 25 then 1 elseif level <= 50 then 2 elseif level <= 115 then 3 elseif level <= 149 then 4 else 5
	return IDS[index]
end

-- Release volume for a shooter with spit level (Power) `power`: 20% lower above QuietAbovePower (ASK-54).
function SpitAudio.volumeFor(power: any): number
	local quiet = type(power) == "number" and power == power and power > AUDIO.QuietAbovePower
	return AUDIO.ReleaseVolume * (if quiet then AUDIO.QuietVolumeScale else 1)
end

function SpitAudio.play(level: any, origin: Vector3?, power: any?): Sound?
	local id = SpitAudio.assetFor(level)
	if not id or not origin then
		return nil
	end
	local emitter = Instance.new("Part")
	emitter.Name = "SpitSoundOrigin"
	emitter.Anchored = true
	emitter.CanCollide, emitter.CanTouch, emitter.CanQuery = false, false, false
	emitter.Transparency = 1
	emitter.Size = Vector3.one
	emitter.Position = origin
	emitter.Parent = workspace
	local sound = Instance.new("Sound")
	sound.Name = "SpitRelease"
	sound.SoundId = id
	sound.Volume = SpitAudio.volumeFor(power) -- raised from the default 0.5; quieter for strong shooters
	sound.TimePosition = SpitAudio.offsetFor(id, if sound.IsLoaded then sound.TimeLength else nil) -- earlier onset; audible alignment needs confirmation
	sound.SoundGroup = SettingsApply.effectsGroup()
	sound.RollOffMaxDistance = 80
	sound.Parent = emitter
	sound.Ended:Connect(function() emitter:Destroy() end)
	Debris:AddItem(emitter, 8) -- also clean up failed loads
	sound:Play()
	return sound
end

return SpitAudio
