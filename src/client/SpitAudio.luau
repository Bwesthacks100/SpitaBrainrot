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

function SpitAudio.assetFor(level: any): string?
	if type(level) ~= "number" or level ~= level or level < 0 or level > 200 or level % 1 ~= 0 then
		return nil
	end
	local index = if level <= 25 then 1 elseif level <= 50 then 2 elseif level <= 115 then 3 elseif level <= 149 then 4 else 5
	return IDS[index]
end

function SpitAudio.play(level: any, origin: Vector3?): Sound?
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
	sound.Volume = Config.SpitAudio.ReleaseVolume -- raised from the default 0.5
	sound.TimePosition = Config.SpitAudio.ReleaseOffsetSeconds -- requested earlier onset; audible alignment needs confirmation
	sound.SoundGroup = SettingsApply.effectsGroup()
	sound.RollOffMaxDistance = 80
	sound.Parent = emitter
	sound.Ended:Connect(function() emitter:Destroy() end)
	Debris:AddItem(emitter, 8) -- also clean up failed loads
	sound:Play()
	return sound
end

return SpitAudio
