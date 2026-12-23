--!strict
-- Camp station chests (Config.StationChests), all local. A chest's lid swings open about the source's hinge while
-- its station prompt is shown to this player and shuts when the prompt hides. The source's flames, sparkles and
-- light (dropped by the cleaner) are rebuilt from Config for the camp nearest the player within Distance only, with
-- rates set by graphics level and lights from LightFrom up. Reduced motion keeps the lids shut and the particles
-- off; the lights are static and stay. The server's chests stay closed and unlit.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local CHESTS = Config.StationChests
local StationChests = {}
local started = false

type Emitter = { emitter: ParticleEmitter, rates: { number } }
type Chest = {
	visual: Model,
	camp: Instance,
	base: BasePart,
	lid: BasePart,
	c0: CFrame,
	c1inv: CFrame,
	open: number,
	target: number,
	emitters: { Emitter },
	light: PointLight?,
}

local function numbers(points, k: number)
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2] * k))
	end
	return NumberSequence.new(keys)
end

local function colours(points)
	local keys = {}
	for _, point in points do
		table.insert(keys, ColorSequenceKeypoint.new(point[1], point[2]))
	end
	return ColorSequence.new(keys)
end

-- The source emitters' shared settings (read in Studio) plus each one's own values from Config.
local function addEmitter(base: BasePart, spec, k: number): Emitter?
	local at = base:FindFirstChild(spec.Attachment)
	if not (at and at:IsA("Attachment")) then
		return nil
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "StationChestParticle"
	e.Texture = spec.Texture
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
	e.Speed = NumberRange.new(spec.Speed[1] * k, spec.Speed[2] * k)
	e.SpreadAngle = Vector2.new(spec.Spread, spec.Spread)
	e.Acceleration = Vector3.new(0, spec.Rise * k, 0)
	e.Drag = spec.Drag
	e.LockedToPart = false
	e.Size = numbers(spec.Size, k)
	e.Transparency = numbers(spec.Transparency, 1)
	e.Squash = NumberSequence.new(spec.Squash)
	e.Color = colours(spec.Color)
	e.LightEmission = spec.LightEmission
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	e.ZOffset = 0
	e.Enabled = false
	e.Parent = at
	return { emitter = e, rates = spec.Rates }
end

local function build(visual: Model): Chest?
	local spec = CHESTS.Stations[visual:GetAttribute("Station") :: string]
	local base, lid = visual:FindFirstChild("Base"), visual:FindFirstChild("Lid")
	local c0, c1, k = visual:GetAttribute("HingeC0"), visual:GetAttribute("HingeC1"), visual:GetAttribute("Scale")
	local station = visual.Parent
	local camp = station and station.Parent
	if not (spec and camp and base and base:IsA("BasePart") and lid and lid:IsA("BasePart") and typeof(c0) == "CFrame" and typeof(c1) == "CFrame" and type(k) == "number") then
		return nil
	end
	local chest: Chest = { visual = visual, camp = camp, base = base, lid = lid, c0 = c0, c1inv = c1:Inverse(), open = 0, target = 0, emitters = {}, light = nil }
	for _, e in spec.Emitters do
		local entry = addEmitter(base, e, k)
		if entry then
			table.insert(chest.emitters, entry)
		end
	end
	local at = base:FindFirstChild(spec.Light.Attachment)
	if at and at:IsA("Attachment") then
		local light = Instance.new("PointLight")
		light.Name = "StationChestLight"
		light.Brightness, light.Range, light.Color, light.Shadows = spec.Light.Brightness, spec.Light.Range * k, spec.Light.Color, false
		light.Enabled = false
		light.Parent = at
		chest.light = light
	end
	return chest
end

-- Lid pose for an opening fraction (0 shut, 1 at OpenAngle), eased at both ends.
local function pose(chest: Chest)
	local t = chest.open
	local eased = t * t * (3 - 2 * t)
	chest.lid.CFrame = chest.base.CFrame * chest.c0 * CFrame.Angles(math.rad(CHESTS.OpenAngle) * eased, 0, 0) * chest.c1inv
end

function StationChests.start()
	if started then
		return
	end
	started = true
	local bases = workspace:WaitForChild("Bases")
	local chests: { Chest } = {}
	local byPrompt: { [ProximityPrompt]: Chest } = {}
	local known: { [Model]: boolean } = {}
	local function add(visual: Instance)
		if not (visual:IsA("Model") and visual.Name == "Visual" and visual:GetAttribute("Station")) or known[visual] then
			return
		end
		known[visual] = true
		-- The halves may still be replicating when the model arrives.
		visual:WaitForChild("Base", 10)
		visual:WaitForChild("Lid", 10)
		local chest = build(visual)
		if not chest then
			warn("StationChests: could not set up " .. visual:GetFullName())
			return
		end
		table.insert(chests, chest)
		local prompt = visual.Parent and visual.Parent:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			byPrompt[prompt] = chest
		end
	end
	bases.DescendantAdded:Connect(function(d)
		task.spawn(add, d)
	end)
	for _, d in bases:GetDescendants() do
		task.spawn(add, d)
	end
	ProximityPromptService.PromptShown:Connect(function(prompt)
		local chest = byPrompt[prompt]
		if chest then
			chest.target = 1
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local chest = byPrompt[prompt]
		if chest then
			chest.target = 0
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local step = math.min(dt, 0.1) / CHESTS.OpenTime
		for _, chest in chests do
			local target = if ClientState.reducedMotion then 0 else chest.target
			if chest.open ~= target then
				-- Reduced motion shuts a lid at once instead of swinging it.
				chest.open = if ClientState.reducedMotion then 0 else math.clamp(chest.open + (if target > chest.open then step else -step), 0, 1)
				pose(chest)
			end
		end
	end)
	-- Effects for the nearest camp within Distance only.
	local function refresh()
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local best, active = CHESTS.Distance, nil :: Instance?
		if root then
			for _, chest in chests do
				local d = (chest.base.Position - root.Position).Magnitude
				if d <= best then
					best, active = d, chest.camp
				end
			end
		end
		local g = ClientState.graphics
		for _, chest in chests do
			local on = chest.camp == active
			for _, entry in chest.emitters do
				entry.emitter.Rate = entry.rates[g] or 0
				entry.emitter.Enabled = on and not ClientState.reducedMotion and entry.emitter.Rate > 0
				if not entry.emitter.Enabled then
					entry.emitter:Clear()
				end
			end
			if chest.light then
				chest.light.Enabled = on and g >= CHESTS.LightFrom
			end
		end
	end
	SettingsApply.onChange(refresh)
	task.spawn(function()
		while true do
			refresh()
			task.wait(0.5)
		end
	end)
end

return StationChests
