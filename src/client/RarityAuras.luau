--!strict
-- Rarity auras (ASK-62): a soft glow, particles and an optional outline around creatures whose rarity has an enabled
-- Config.RarityAura row. Any Model in the workspace with a CreatureId attribute counts (base pads, the creature carried in
-- a chase, imported models later); its Rarity attribute picks the row, so nothing here depends on how the model is built
-- and the Celestial mutation never turns into the Divine aura. The aura lives on a hidden part inside the model, sized to
-- its bounding box, so it moves with the model (PivotTo, idle animation, welds) and is destroyed with it. The creature's
-- own parts, colours and materials (mutation looks, the MutationShimmer on Body) are never touched.
-- Budget (Config.RarityAuraTuning): only the AuraMaxCount nearest creatures within AuraMaxDistance of the camera wear one.
-- The check runs every AuraInterval seconds and reuses its tables; auras taken off a living model go back to a pool.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local RarityAuras = {}

local ROWS: any = Config.RarityAura
local T = Config.RarityAuraTuning
RarityAuras.PartName = "RarityAura"

type Aura = { part: Part, light: PointLight, particles: ParticleEmitter, highlight: Highlight, weld: WeldConstraint }
type Entry = { model: Model, root: BasePart?, aura: Aura?, dist: number, side: number, want: boolean, conns: { RBXScriptConnection } }

local tracked: { [Model]: Entry } = {}
local pending: { [Model]: RBXScriptConnection } = {} -- models in the workspace still waiting for a CreatureId
local pool: { Aura } = {}
local candidates: { Entry } = {} -- reused by every check
local active = 0

local function newAura(): Aura
	local p = Instance.new("Part")
	p.Name = RarityAuras.PartName
	p.Transparency = 1
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = true
	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Shadows = false
	light.Parent = p
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.Lifetime = NumberRange.new(T.AuraLifeMin, T.AuraLifeMax)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(T.AuraPeakAt, T.AuraPeakTransparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = p
	local h = Instance.new("Highlight")
	h.Name = "Outline"
	h.FillTransparency = 1 -- outline only: the creature keeps its own colours
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = p
	local w = Instance.new("WeldConstraint")
	w.Parent = p
	return { part = p, light = light, particles = e, highlight = h, weld = w }
end

-- Colours, strength and particle budget for the current settings. Runs on attach and on a settings change only.
local function style(e: Entry, a: Aura)
	local row = ROWS[e.model:GetAttribute("Rarity")]
	if not row then
		return
	end
	local g = ClientState.graphics
	a.light.Color = row.Color
	a.light.Brightness = row.Brightness * row.Intensity
	a.light.Range = math.min(row.Range * e.side, T.AuraMaxRange)
	local rate = row.Rate * row.Intensity
	local speed = row.Speed * e.side
	if g < T.AuraParticleGraphics then
		rate = 0
	elseif g < T.AuraFullGraphics then
		rate *= T.AuraLowGraphicsRate
	end
	if ClientState.reducedMotion then
		rate *= T.AuraReducedMotionRate
		speed *= T.AuraReducedMotionSpeed
	end
	local size = row.Size * e.side
	a.particles.Color = ColorSequence.new(row.Color)
	a.particles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(T.AuraPeakAt, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	a.particles.Speed = NumberRange.new(speed / 2, speed)
	a.particles.Rate = rate
	a.particles.Enabled = rate > 0
	a.highlight.OutlineColor = row.Color
	a.highlight.OutlineTransparency = row.Outline
	a.highlight.Enabled = row.Highlight == true and g >= T.AuraOutlineGraphics
end

-- The part the aura follows: the model's PrimaryPart, else its largest part.
local function rootOf(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local best, volume = nil, -1
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= RarityAuras.PartName then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > volume then
				best, volume = d, v
			end
		end
	end
	return best
end

local function attach(e: Entry)
	local root = e.root
	if not root then
		return
	end
	local a = table.remove(pool) or newAura()
	local cf, size = e.model:GetBoundingBox()
	e.side = math.max(size.X, size.Y, size.Z)
	a.part.Size = size * T.AuraFill
	a.part.CFrame = cf
	-- Anchored models (base pads) move by PivotTo, which carries every part of the model; welded ones (the carried
	-- creature) move with their assembly, so the aura part joins it.
	a.part.Anchored = root.Anchored
	a.weld.Part0 = if root.Anchored then nil else root
	a.weld.Part1 = if root.Anchored then nil else a.part
	a.highlight.Adornee = e.model
	style(e, a)
	a.part.Parent = e.model
	e.aura = a
	active += 1
end

local function detach(e: Entry)
	local a = e.aura
	if not a then
		return
	end
	e.aura = nil
	active -= 1
	a.highlight.Adornee = nil
	a.weld.Part0, a.weld.Part1 = nil, nil
	a.particles.Enabled = false
	-- A destroyed model took the aura with it (unparented and locked); only a living one hands it back to the pool.
	local ok = a.part.Parent ~= nil and pcall(function()
		a.part.Parent = nil
	end)
	if ok and #pool < T.AuraMaxCount then
		table.insert(pool, a)
	elseif ok then
		a.part:Destroy()
	end
end

local function untrack(e: Entry)
	detach(e)
	for _, c in e.conns do
		c:Disconnect()
	end
	table.clear(e.conns)
	tracked[e.model] = nil
end

-- The root changed (removed, or a part arrived when there was none): an aura welded to or sized by the old one comes
-- off, and the next check puts it on again around the new root.
local function reroot(e: Entry)
	if tracked[e.model] ~= e then
		return
	end
	local root = rootOf(e.model)
	if root ~= e.root then
		e.root = root
		detach(e)
	end
end

local function track(inst: Instance)
	if not inst:IsA("Model") or tracked[inst] then
		return
	end
	local model = inst :: Model
	if model:GetAttribute("CreatureId") == nil then
		-- An imported or locally built model may get its identity after it is parented: wait for it (the watch is
		-- dropped when the model leaves the workspace, see start).
		if not pending[model] then
			pending[model] = model:GetAttributeChangedSignal("CreatureId"):Connect(function()
				local c = pending[model]
				if c and model:GetAttribute("CreatureId") ~= nil then
					pending[model] = nil
					c:Disconnect()
					track(model)
				end
			end)
		end
		return
	end
	local e: Entry = { model = model, root = rootOf(model), aura = nil, dist = 0, side = 0, want = false, conns = {} }
	tracked[model] = e
	-- The root is cached for the distance check (a part's Position allocates nothing; Model:GetPivot makes a CFrame).
	-- Parts streamed in or swapped later pick a new one.
	table.insert(e.conns, model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") and d.Name ~= RarityAuras.PartName and not (e.root and e.root:IsDescendantOf(model)) then
			reroot(e)
		end
	end))
	table.insert(e.conns, model.DescendantRemoving:Connect(function(d)
		if d == e.root then
			task.defer(reroot, e) -- after the removal, so the old root is no longer a candidate
		end
	end))
	table.insert(e.conns, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			-- Deferred: inside Destroy() the model's parts are not locked yet, and an aura pulled out then would still be
			-- destroyed with them after it went back to the pool.
			task.defer(function()
				if tracked[model] == e and not model:IsDescendantOf(workspace) then
					untrack(e)
				end
			end)
		end
	end))
	table.insert(e.conns, model:GetAttributeChangedSignal("Rarity"):Connect(function()
		detach(e) -- the next check puts on the new rarity's aura, if it has one
	end))
end

local function byDistance(a: Entry, b: Entry): boolean
	return a.dist < b.dist
end

-- Picks the creatures that wear an aura: enabled rarity, in range, nearest first, at most AuraMaxCount.
function RarityAuras.update()
	local cam = workspace.CurrentCamera
	table.clear(candidates)
	if cam and ClientState.graphics >= T.AuraLightGraphics then
		local eye = cam.CFrame.Position
		local char = Players.LocalPlayer.Character
		for model, e in tracked do
			e.want = false
			local row = ROWS[model:GetAttribute("Rarity")]
			local root = e.root
			if row and row.Enabled and root and model:IsDescendantOf(workspace) then
				local d = if char and model:IsDescendantOf(char) then 0 else (root.Position - eye).Magnitude
				if d <= T.AuraMaxDistance + (if e.aura then T.AuraKeepMargin else 0) then
					e.dist = d
					table.insert(candidates, e)
				end
			end
		end
		table.sort(candidates, byDistance)
		for i = 1, math.min(#candidates, T.AuraMaxCount) do
			candidates[i].want = true
		end
	else
		for _, e in tracked do
			e.want = false
		end
	end
	for _, e in tracked do
		if e.aura and not e.want then
			detach(e)
		end
	end
	for _, e in tracked do
		if e.want and not e.aura then
			attach(e)
		end
	end
end

-- Settings changed (graphics, reduced motion) or the Config was edited: restyle what is shown, then recheck.
function RarityAuras.refresh()
	for _, e in tracked do
		local a = e.aura
		if a then
			style(e, a)
		end
	end
	RarityAuras.update()
end

function RarityAuras.auraOf(model: Model): Part?
	local e = tracked[model]
	local a = e and e.aura
	return a and a.part
end

function RarityAuras.count(): number
	return active
end

function RarityAuras.pooled(): number
	return #pool
end

function RarityAuras.tracking(model: Model): boolean
	return tracked[model] ~= nil
end

function RarityAuras.waiting(): number
	local n = 0
	for _ in pending do
		n += 1
	end
	return n
end

function RarityAuras.start()
	SettingsApply.onChange(RarityAuras.refresh)
	workspace.DescendantAdded:Connect(track)
	workspace.DescendantRemoving:Connect(function(d)
		local c = pending[d :: any]
		if c then
			pending[d :: any] = nil
			c:Disconnect()
		end
	end)
	for _, d in workspace:GetDescendants() do
		track(d)
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= T.AuraInterval then
			since = 0
			RarityAuras.update()
		end
	end)
end

return RarityAuras
