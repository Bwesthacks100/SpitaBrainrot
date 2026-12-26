--!strict
-- Low-graphics fallback for the material upgrade (ASK-58): on graphics below Config.MaterialUpgrade.MinGraphics this
-- client clears the MaterialVariant name of every upgraded part, so the plain built-in material shows and the variant
-- textures are never requested. The server sets the name and keeps it in an attribute; this only mirrors it locally.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local U = Config.MaterialUpgrade
local MaterialQuality = {}

local started = false

local function setPart(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local name = part:GetAttribute(U.Attribute)
	local want = if ClientState.graphics >= U.MinGraphics and type(name) == "string" then name else ""
	if part.MaterialVariant ~= want then
		part.MaterialVariant = want
	end
end

function MaterialQuality.refresh()
	for _, part in CollectionService:GetTagged(U.Tag) do
		setPart(part)
	end
end

function MaterialQuality.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(U.Tag):Connect(setPart)
	SettingsApply.onChange(MaterialQuality.refresh)
	MaterialQuality.refresh()
end

return MaterialQuality
