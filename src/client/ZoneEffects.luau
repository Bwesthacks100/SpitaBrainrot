--!strict
-- Bounded local reinterpretations of inspected Creator Store particle assets. Textures and
-- source IDs are recorded in ASSET-INVENTORY.md; rights and eventual access are unverified.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local CloudLightning = require(script.Parent:WaitForChild("CloudLightning"))
local ZoneEffects = {}
local EFFECTS = {
	["Crystal Caves"] = { texture = "rbxassetid://99851851", source = "243533538", color = Color3.fromRGB(188, 229, 255), rate = 6, speed = 2 },
	["Dimensional Rift"] = { texture = "rbxassetid://5352896021", source = "13435646872", color = Color3.fromRGB(224, 130, 255), rate = 4, speed = 3 },
	["Infinity Realm"] = { texture = "rbxassetid://11620040569", source = "96144751629641", color = Color3.fromRGB(210, 245, 255), rate = 3, speed = 1 },
}
-- Additional source textures are rendered as small, capped local effects; original
-- emitters, audio, lights, constraints and scripts are deliberately not copied.
local EXTRA_EFFECTS = {
 ["Outer Space"] = {{ texture = "rbxassetid://74697410", source = "11399290832", color = Color3.fromRGB(255, 202, 75), rate = 2, speed = 1 }},
 ["Celestial Realm"] = {{ texture = "rbxassetid://10195338040", source = "10208390271", color = Color3.fromRGB(240, 215, 255), rate = 2, speed = 1 }},
 ["Dimensional Rift"] = {
  { texture = "rbxassetid://6214195404", source = "13233898728", color = Color3.fromRGB(225, 160, 255), rate = 2, speed = 1 },
  { texture = "rbxassetid://10216044269", source = "10947935377", color = Color3.fromRGB(205, 135, 255), rate = 2, speed = 1 },
 },
}
-- Snow Particles (Realistic) 243533538, read in Studio: a 470 x 571 stud box emitting texture 99851851 at
-- 1000/s, life 5-10 s, speed 30, spread 50, size 0.33-0.40-0.33, fading out at the end, LightEmission 0.5.
-- Recreated from Config.ZoneSnow as one box over its zone at a low rate per graphics level.
local SNOW = Config.ZoneSnow
local STARS = Config.ZoneStars
local FIRE = Config.ZoneFire
local HOLE = Config.ZoneBlackHole
local function numbers(points)
	local keys = {}
	for _, point in points do table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2])) end
	return NumberSequence.new(keys)
end
local function colours(points)
	local keys = {}
	for _, point in points do table.insert(keys, ColorSequenceKeypoint.new(point[1], point[2])) end
	return ColorSequence.new(keys)
end
-- Config.ZoneFire: each emitter's boxes over its zone (columns over both chase walls, or one box over the
-- walkway), each an unrotated, invisible, noninteractive part emitting up.
local function addFire(effects: Folder, zone: Instance, entries)
	local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
	local zMid, span = Config.World.SafeLineZ - (lo + hi) / 2, hi - lo
	for _, spec in FIRE.Emitters do
		local boxes = {}
		if spec.Columns then
			for _, side in { -1, 1 } do
				for i = 1, spec.Columns do
					local z = zMid + span / 2 - (i - 0.5) * span / spec.Columns
					table.insert(boxes, { at = Vector3.new(side * (Config.World.AlleyWidth / 2 + 1), spec.Bottom + spec.Height / 2, z), length = spec.Width })
				end
			end
		else
			table.insert(boxes, { at = Vector3.new(0, spec.Bottom + spec.Height / 2, zMid), length = span - 2 * spec.Inset })
		end
		for n, box in boxes do
			local p = Instance.new("Part")
			p.Name = FIRE.Theme .. spec.Name .. (if #boxes > 1 then tostring(n) else "")
			p.Size = Vector3.new(spec.Width, spec.Height, box.length)
			p.Position = box.at
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.Transparency = 1
			p.Parent = effects
			local e = Instance.new("ParticleEmitter")
			e.Name = "ZoneParticle"
			e:SetAttribute("SourceModelId", spec.Source)
			e.Texture = spec.Texture
			e.Shape = Enum.ParticleEmitterShape.Box
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.EmissionDirection = Enum.NormalId.Top
			e.Rate = spec.Rates[3]
			e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
			e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
			-- Across the alley only, and only vertical acceleration: no particle leaves the zone along Z.
			e.SpreadAngle = Vector2.new(0, spec.SpreadAcross)
			e.Acceleration = Vector3.new(0, spec.Rise, 0)
			e.Drag = spec.Drag
			e.WindAffectsDrag = false
			e.LockedToPart = false
			e.Size = numbers(spec.Size)
			e.Transparency = numbers(spec.Transparency)
			e.Color = colours(spec.Color)
			e.LightEmission = spec.LightEmission
			e.LightInfluence = spec.LightInfluence
			e.Rotation = NumberRange.new(spec.Rotation[1], spec.Rotation[2])
			e.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
			e.Orientation = Enum.ParticleOrientation[spec.Orientation]
			-- The sources push flames 3-4 studs toward the camera (ZOffset); 0 keeps players in front of them.
			e.ZOffset = 0
			e.Enabled = false
			e.Parent = p
			table.insert(entries, { part = p, emitter = e, rates = spec.Rates, distance = spec.Distance })
		end
	end
end
-- Config.ZoneTorchFire: a small box on each tiki torch's bowl (the server's FlameAt attribute) with the source's
-- flame and smoke, and a PointLight on every LightEvery[graphics]-th torch per side.
local TORCH = Config.ZoneTorchFire
local function addTorches(effects: Folder, zone: Instance, entries)
	local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
	local torches = visuals and visuals:WaitForChild("TikiTorches", 10)
	if not torches then
		warn("ZoneEffects: missing tiki torches")
		return
	end
	for _, torch in torches:GetChildren() do
		local at, k, index = torch:GetAttribute("FlameAt"), torch:GetAttribute("FlameScale"), torch:GetAttribute("TorchIndex")
		if typeof(at) == "Vector3" and type(k) == "number" and type(index) == "number" then
			local p = Instance.new("Part")
			p.Name = torch.Name .. "Flame"
			p.Size = Vector3.new(1, 0.4, 1) * k -- the source's flame carrier
			p.Position = at
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.Transparency = 1
			p.Parent = effects
			for _, spec in TORCH.Emitters do
				local e = Instance.new("ParticleEmitter")
				e.Name = "ZoneParticle"
				e:SetAttribute("SourceModelId", TORCH.Source)
				e.Texture = spec.Texture
				e.Shape = Enum.ParticleEmitterShape.Box
				e.EmissionDirection = Enum.NormalId.Top
				e.Rate = spec.Rates[3]
				e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
				e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
				e.SpreadAngle = Vector2.zero
				e.Acceleration = Vector3.zero
				e.LockedToPart = false
				e.Size = numbers(spec.Size)
				e.Transparency = numbers(spec.Transparency)
				e.Color = colours(spec.Color)
				e.LightEmission = spec.LightEmission
				e.LightInfluence = 0
				e.Rotation = NumberRange.new(spec.Rotation[1], spec.Rotation[2])
				e.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
				e.Orientation = Enum.ParticleOrientation.FacingCamera
				e.ZOffset = 0
				e.Enabled = false
				e.Parent = p
				table.insert(entries, { part = p, emitter = e, rates = spec.Rates, distance = TORCH.Distance, calm = spec.Calm, spin = e.RotSpeed })
			end
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color, light.Shadows = TORCH.LightRange, TORCH.LightBrightness, TORCH.LightColor, false
			light.Enabled = false
			light.Parent = p
			table.insert(entries, { part = p, light = light, index = index, distance = TORCH.Distance })
		end
	end
end
-- Gold stars above a zone's walkway (Config.ZoneStars), each spinning about the vertical and slowly
-- tilting; frozen in place under reduced motion, below graphics level 2 or when the player is far away.
local function startStars(zones: Instance)
	local assets = ReplicatedStorage:WaitForChild("Assets", 10)
	local library = assets and assets:WaitForChild("ZoneModels", 10)
	local model = library and library:WaitForChild(STARS.Id, 10)
	local source = model and model:FindFirstChildWhichIsA("BasePart", true)
	if not source then
		warn("ZoneEffects: missing star model " .. STARS.Id)
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalZoneStars"
	folder.Parent = workspace
	local stars = {}
	for _, zone in zones:GetChildren() do
		if zone:GetAttribute("Theme") == STARS.Theme then
			local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
			local zStart, span = Config.World.SafeLineZ - lo, hi - lo
			local rng = Random.new(STARS.Seed)
			for i = 1, STARS.Count do
				local star = source:Clone()
				star.Name = "Star" .. i
				star.Size *= STARS.Size / math.max(source.Size.X, source.Size.Y, source.Size.Z)
				star.Anchored, star.CanCollide, star.CanTouch, star.CanQuery = true, false, false, false
				star.CastShadow = false
				local base = Vector3.new(rng:NextNumber(-STARS.HalfWidth, STARS.HalfWidth), rng:NextNumber(STARS.HeightMin, STARS.HeightMax), zStart - (i - rng:NextNumber(0.2, 0.8)) / STARS.Count * span)
				table.insert(stars, { part = star, base = base, phase = rng:NextNumber(0, 2 * math.pi), rate = rng:NextNumber(0.8, 1.2) })
				star.Parent = folder
			end
		end
	end
	local centre = Vector3.zero
	for _, s in stars do centre += s.base / #stars end
	local t, pending = 0, 0
	local function pose()
		for _, s in stars do
			-- Stand the flat star upright, spin it about the vertical and rock it gently.
			local spin = math.rad(STARS.Spin) * s.rate * t + s.phase
			local tilt = math.sin(t * 0.7 + s.phase) * math.rad(25)
			s.part.CFrame = CFrame.new(s.base) * CFrame.Angles(0, spin, 0) * CFrame.Angles(math.rad(90) + tilt, 0, 0)
		end
	end
	pose()
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if ClientState.reducedMotion or ClientState.graphics < 2 or not root or (root.Position - centre).Magnitude > 180 then
			pending = 0
			return
		end
		pending += math.min(dt, 0.1)
		if pending >= 1 / 30 then
			t += pending
			pending = 0
			pose()
		end
	end)
end
-- The Black Hole zone's disc (built by the server in ImportedStaticVisuals) turns about the vertical at
-- HOLE.Spin[graphics] degrees per second, only while the player is within HOLE.Distance studs, and holds its
-- angle under reduced motion. The change is local; nothing about it replicates or touches the chase.
local function startBlackHole(zones: Instance)
	local disc: BasePart? = nil
	for _, zone in zones:GetChildren() do
		if zone:GetAttribute("Theme") == HOLE.Theme then
			local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
			disc = if visuals then visuals:WaitForChild("BlackHole", 10) :: BasePart? else nil
		end
	end
	if not disc then
		warn("ZoneEffects: missing black hole")
		return
	end
	local hole: BasePart = disc
	local base, angle, pending = hole.Position, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if ClientState.reducedMotion or not root or (root.Position - base).Magnitude > HOLE.Distance then
			pending = 0
			return
		end
		pending += math.min(dt, 0.1)
		if pending >= 1 / 30 then
			angle += math.rad(HOLE.Spin[ClientState.graphics] or 0) * pending
			pending = 0
			hole.CFrame = CFrame.new(base) * CFrame.Angles(0, angle, 0)
		end
	end)
end
-- A faint stream of grey motes rising up the black hole's pillar: an invisible part the size of the disc
-- emitting straight up, at HOLE.Flow[graphics] per second (the shared refresh gates it by distance and reduced motion).
local function addBlackHoleFlow(effects: Folder, zone: Instance, entries)
	local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
	local disc = visuals and visuals:WaitForChild("BlackHole", 10) :: BasePart?
	if not disc then return end
	local p = Instance.new("Part")
	p.Name = "BlackHoleFlow"
	p.Size = Vector3.new(disc.Size.X * 0.8, 0.2, disc.Size.Z * 0.8)
	p.Position = disc.Position + Vector3.new(0, disc.Size.Y, 0)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Transparency = 1
	p.Parent = effects
	local e = Instance.new("ParticleEmitter")
	e.Name = "ZoneParticle"
	e:SetAttribute("SourceModelId", HOLE.FlowSource)
	e.Texture = HOLE.FlowTexture
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = HOLE.Flow[3]
	e.Lifetime = NumberRange.new(HOLE.FlowLife, HOLE.FlowLife)
	e.Speed = NumberRange.new(HOLE.FlowSpeed[1], HOLE.FlowSpeed[2])
	e.SpreadAngle = Vector2.zero
	e.Acceleration = Vector3.zero
	e.Drag = 0
	e.LockedToPart = false
	e.Size = NumberSequence.new(HOLE.FlowSize)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, HOLE.FlowTransparency), NumberSequenceKeypoint.new(0.9, HOLE.FlowTransparency), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(Color3.fromRGB(190, 190, 200))
	e.LightEmission = 0.2
	e.LightInfluence = 0
	e.Orientation = Enum.ParticleOrientation.FacingCamera
	e.ZOffset = 0
	e.Enabled = false
	e.Parent = p
	table.insert(entries, { part = p, emitter = e, rates = HOLE.Flow, distance = HOLE.Distance })
end
local started = false
function ZoneEffects.start()
	if started then return end
	started = true
	local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
	local effects = Instance.new("Folder")
	effects.Name = "LocalZoneEffects"
	effects.Parent = workspace
	local entries = {}
	for _, zone in zones:GetChildren() do
		local theme = zone:GetAttribute("Theme")
		if theme == SNOW.Theme then
			local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
			local p = Instance.new("Part")
			p.Name = theme .. "Snow"
			p.Size = Vector3.new(SNOW.Width, SNOW.Height, hi - lo)
			p.Position = Vector3.new(0, 1 + SNOW.Height / 2, Config.World.SafeLineZ - (lo + hi) / 2)
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.Transparency = 1
			p.Parent = effects
			local e = Instance.new("ParticleEmitter")
			e.Name = "ZoneParticle"
			e:SetAttribute("SourceModelId", SNOW.Source)
			e.Texture = SNOW.Texture
			e.Shape = Enum.ParticleEmitterShape.Box
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.EmissionDirection = Enum.NormalId.Bottom
			e.Rate = SNOW.Rates[3]
			e.Lifetime = NumberRange.new(SNOW.LifeMin, SNOW.LifeMax)
			e.Speed = NumberRange.new(SNOW.SpeedMin, SNOW.SpeedMax)
			-- On this unrotated part, emitting down, SpreadAngle.Y spreads along world X and SpreadAngle.X along
			-- world Z (checked in Studio). Z spread, acceleration and drag stay zero, so every flake keeps the Z
			-- it spawned at inside this zone.
			e.SpreadAngle = Vector2.new(0, SNOW.SpreadAcross)
			e.Acceleration = Vector3.zero
			e.Drag = 0
			e.WindAffectsDrag = false
			e.LockedToPart = false
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, SNOW.SizeStart), NumberSequenceKeypoint.new(0.55, SNOW.SizeMid), NumberSequenceKeypoint.new(1, SNOW.SizeStart) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.98, 0.05), NumberSequenceKeypoint.new(1, 1) })
			e.Color = ColorSequence.new(Color3.new(1, 1, 1))
			e.LightEmission = SNOW.LightEmission
			e.Enabled = false
			e.Parent = p
			table.insert(entries, { part = p, emitter = e, rates = SNOW.Rates })
		end
		if theme == Config.ZoneLightning.Theme then CloudLightning.start(zone) end
		if theme == FIRE.Theme then addFire(effects, zone, entries) end
		-- The torches replicate with the zone's visuals; wait for them without holding up the other zones.
		if theme == TORCH.Theme then task.spawn(addTorches, effects, zone, entries) end
		if theme == HOLE.Theme then task.spawn(addBlackHoleFlow, effects, zone, entries) end
		local specs = {}
		if EFFECTS[theme] then table.insert(specs, EFFECTS[theme]) end
		for _, extra in EXTRA_EFFECTS[theme] or {} do table.insert(specs, extra) end
		for _, spec in specs do
			local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
			for _, side in { -1, 1 } do
				local p = Instance.new("Part")
				p.Name = zone:GetAttribute("Theme") .. "Effect"
				p.Size = Vector3.new(2, 1, 2)
				p.Position = Vector3.new(side * (Config.World.AlleyWidth / 2 + 5), 20, Config.World.SafeLineZ - (lo + hi) / 2)
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				p.Transparency = 1
				p.Parent = effects
				local e = Instance.new("ParticleEmitter")
				e.Name = "ZoneParticle"
				e:SetAttribute("SourceModelId", spec.source)
				e.Texture = spec.texture
				e.Color = ColorSequence.new(spec.color)
				e.Rate = spec.rate
				e.Lifetime = NumberRange.new(0.8, 1.5)
				e.Speed = NumberRange.new(spec.speed, spec.speed + 1)
				e.SpreadAngle = Vector2.new(20, 20)
				e.Size = NumberSequence.new(2, 0.4)
				e.Enabled = false
				e.Parent = p
				table.insert(entries, { part = p, emitter = e })
			end
		end
	end
	local function refresh()
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, entry in entries do
			local inRange = root ~= nil and (root.Position - entry.part.Position).Magnitude <= (entry.distance or 180)
			local near = inRange and not ClientState.reducedMotion
			-- Torch lights are static, so they stay with reduced motion; graphics sets how many shine.
			if entry.light then
				local every = TORCH.LightEvery[ClientState.graphics] or 0
				entry.light.Enabled = inRange and every > 0 and (entry.index - 1) % every == 1
			-- With reduced motion a calm emitter (the torch flame) keeps a share of its rate and stops spinning.
			elseif entry.calm then
				local calm = ClientState.reducedMotion
				local rate = entry.rates[ClientState.graphics] or 0
				entry.emitter.Rate = if calm then rate * entry.calm else rate
				entry.emitter.RotSpeed = if calm then NumberRange.new(0) else entry.spin
				entry.emitter.Enabled = inRange and entry.emitter.Rate > 0
			elseif entry.rates then
				entry.emitter.Rate = entry.rates[ClientState.graphics] or 0
				entry.emitter.Enabled = near and entry.emitter.Rate > 0
				-- Long-lived flakes and sky fire would otherwise keep drifting for up to ten seconds.
				if ClientState.reducedMotion then entry.emitter:Clear() end
			else
				entry.emitter.Enabled = near and ClientState.graphics >= 2
			end
		end
	end
	SettingsApply.onChange(refresh)
	task.spawn(startStars, zones)
	task.spawn(startBlackHole, zones)
	task.spawn(function()
		while effects.Parent do
			refresh()
			task.wait(1)
		end
	end)
end
return ZoneEffects
