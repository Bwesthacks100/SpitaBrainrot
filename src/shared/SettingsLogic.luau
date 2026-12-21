--!strict
-- Player settings: defaults, limits and the one validator every write goes through.
-- tests/node/uimirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local SettingsLogic = {}

local S = Config.Settings

-- kind: "bool" | "volume" (0..1) | "level" (integer GraphicsMin..GraphicsMax)
SettingsLogic.keys = {
	reducedCameraMotion = { kind = "bool", default = false, label = "Reduced motion" },
	shake = { kind = "bool", default = true, label = "Screen shake" },
	music = { kind = "volume", default = S.MusicDefault, label = "Music" },
	effects = { kind = "volume", default = S.EffectsDefault, label = "Sound effects" },
	graphics = { kind = "level", default = S.GraphicsDefault, label = "Graphics" },
} :: { [string]: { kind: string, default: any, label: string } }

SettingsLogic.order = { "music", "effects", "shake", "reducedCameraMotion", "graphics" }

function SettingsLogic.defaults(): { [string]: any }
	local out = {}
	for k, spec in SettingsLogic.keys do
		out[k] = spec.default
	end
	return out
end

-- Returns the normalised value, or nil when the key or value is not acceptable.
function SettingsLogic.validate(key: any, value: any): any?
	local spec = if type(key) == "string" then SettingsLogic.keys[key] else nil
	if not spec then
		return nil
	end
	if spec.kind == "bool" then
		return if type(value) == "boolean" then value else nil
	end
	if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	if spec.kind == "volume" then
		return math.floor(math.clamp(value, 0, 1) * 100 + 0.5) / 100
	end
	local level = math.floor(value + 0.5)
	return math.clamp(level, S.GraphicsMin, S.GraphicsMax)
end

-- Fills missing or invalid fields with defaults; keeps unknown fields (later tasks add settings).
function SettingsLogic.clean(raw: any): { [string]: any }
	local out: { [string]: any } = if type(raw) == "table" then raw else {}
	for k, spec in SettingsLogic.keys do
		local v = SettingsLogic.validate(k, out[k])
		out[k] = if v == nil then spec.default else v
	end
	return out
end

-- Applies one write to a settings table; returns false when it was rejected.
function SettingsLogic.apply(settings: { [string]: any }, key: any, value: any): boolean
	local v = SettingsLogic.validate(key, value)
	if v == nil then
		return false
	end
	settings[key :: string] = v
	return true
end

return SettingsLogic
