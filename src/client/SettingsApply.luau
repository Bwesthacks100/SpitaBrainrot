--!strict
-- Turns saved settings into behaviour on this client: sound groups for music and effects, shake,
-- reduced motion and the graphics level. The server owns the saved values (UiService); this only applies them.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SettingsLogic = require(Shared:WaitForChild("SettingsLogic"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local SettingsApply = {}

local listeners: { () -> () } = {}

function SettingsApply.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

local function group(name: string): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if g and g:IsA("SoundGroup") then
		return g
	end
	local ng = Instance.new("SoundGroup")
	ng.Name = name
	ng.Parent = SoundService
	return ng
end

function SettingsApply.effectsGroup(): SoundGroup
	return group("SpitEffects")
end

function SettingsApply.musicGroup(): SoundGroup
	return group("SpitMusic")
end

function SettingsApply.apply(settings: { [string]: any })
	local s = SettingsLogic.clean(settings)
	ClientState.settings = s
	ClientState.reducedMotion = s.reducedCameraMotion == true
	ClientState.shake = s.shake == true
	ClientState.graphics = s.graphics
	SettingsApply.musicGroup().Volume = s.music
	SettingsApply.effectsGroup().Volume = s.effects
	Lighting.GlobalShadows = s.graphics >= 2
	for _, fn in listeners do
		fn()
	end
end

return SettingsApply
