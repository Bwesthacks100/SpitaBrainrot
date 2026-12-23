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
local GlitchMotion = require(script.Parent:WaitForChild("GlitchMotion"))
local ZoneEffects = {}
local EFFECTS = {
	["Crystal Caves"] = { texture = "rbxassetid://99851851", source = "243533538", color = Color3.fromRGB(188, 229, 255), rate = 6, speed = 2 },
	["Infinity Realm"] = { texture = "rbxassetid://11620040569", source = "96144751629641", color = Color3.fromRGB(210, 245, 255), rate = 3, speed = 1 },
}
-- Additional source textures are rendered as small, capped local effects; original
-- emitters, audio, lights, constraints and scripts are deliberately not copied.
local EXTRA_EFFECTS = {
 ["Outer Space"] = {{ texture = "rbxassetid://74697410", source = "11399290832", color = Color3.fromRGB(255, 202, 75), rate = 2, speed = 1 }},
}
-- Snow Particles (Realistic) 243533538, read in Studio: a 470 x 571 stud box emitting texture 99851851 at
-- 1000/s, life 5-10 s, speed 30, spread 50, size 0.33-0.40-0.33, fading out at the end, LightEmission 0.5.
-- Recreated from Config.ZoneSnow as one box over its zone at a low rate per graphics level.
local SNOW = Config.ZoneSnow
local STARS = Config.ZoneStars
local FIRE = Config.ZoneFire
local HOLE = Config.ZoneBlackHole
local CEL = Config.ZoneCelestial
local GLITCH = Config.ZoneGlitch
local VOID = Config.ZoneVoid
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
-- The Infinity Realm's Golden Of The Void copies (built by the server in VoidCentrepieces) turn about the vertical
-- through their drawn centre at VOID.Spin[graphics] degrees per second, only while the player is within VOID.Distance
-- studs, and hold their angle under reduced motion. Local; nothing replicates or touches the chase.
local function startVoid(zones: Instance)
	local copies = {}
	for _, zone in zones:GetChildren() do
		if zone:GetAttribute("Theme") == VOID.Theme then
			local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
			local folder = visuals and visuals:WaitForChild("VoidCentrepieces", 10)
			for _, model in folder and folder:GetChildren() or {} do
				local centre = model:GetAttribute("SpinCentre")
				if model:IsA("Model") and typeof(centre) == "Vector3" then
					table.insert(copies, { model = model, centre = centre, base = CFrame.new(-centre) * model:GetPivot() })
				end
			end
		end
	end
	if #copies == 0 then
		warn("ZoneEffects: missing void centrepieces")
		return
	end
	local angle, pending = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local spin = VOID.Spin[ClientState.graphics] or 0
		if ClientState.reducedMotion or spin <= 0 or not root or (root.Position - copies[1].centre).Magnitude > VOID.Distance then
			pending = 0
			return
		end
		pending += math.min(dt, 0.1)
		if pending >= 1 / 30 then
			angle += math.rad(spin) * pending
			pending = 0
			for _, c in copies do
				c.model:PivotTo(CFrame.new(c.centre) * CFrame.Angles(0, angle, 0) * c.base)
			end
		end
	end)
end
-- The centrepieces' gold rays (Config.ZoneVoid): an invisible point at each copy's centre emitting the source's ray
-- texture in place (no speed, locked to it), spinning; the shared refresh scales the rate by graphics, keeps RayCalm of
-- it without spin under reduced motion, and gates it by distance.
local function addVoidRays(effects: Folder, zone: Instance, entries)
	local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
	local folder = visuals and visuals:WaitForChild("VoidCentrepieces", 10)
	for i, model in folder and folder:GetChildren() or {} do
		local centre = model:GetAttribute("SpinCentre")
		if typeof(centre) == "Vector3" then
			local p = Instance.new("Part")
			p.Name = "VoidRays" .. i
			p.Size = Vector3.one
			p.Position = centre
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			p.Transparency = 1
			p.Parent = effects
			local e = Instance.new("ParticleEmitter")
			e.Name = "ZoneParticle"
			e:SetAttribute("SourceModelId", VOID.RaySource)
			e.Texture = VOID.RayTexture
			e.Rate = VOID.RayRates[3]
			e.Lifetime = NumberRange.new(VOID.RayLife[1], VOID.RayLife[2])
			e.Speed = NumberRange.new(0)
			e.SpreadAngle = Vector2.zero
			e.Acceleration = Vector3.zero
			e.LockedToPart = true
			e.Size = NumberSequence.new(VOID.RaySize)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.15), NumberSequenceKeypoint.new(1, 1) })
			e.Color = ColorSequence.new(VOID.RayColor)
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Rotation = NumberRange.new(-180, 180)
			local spin = NumberRange.new(-VOID.RaySpin, VOID.RaySpin)
			e.RotSpeed = spin
			e.Enabled = false
			e.Parent = p
			table.insert(entries, { part = p, emitter = e, rates = VOID.RayRates, calm = VOID.RayCalm, spin = spin, distance = VOID.Distance })
		end
	end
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
-- Celestial Realm flying stars (Config.ZoneCelestial): one seeded path per star, a closed oval over the walkway
-- with a slow rise and fall. Pure, so the spec can sample it: a star's centre stays within HalfWidth across,
-- EndMargin inside the zone's ends and between Bottom and Top.
function ZoneEffects.celestialPaths(): { any }
	local rng = Random.new(CEL.Seed)
	local paths = {}
	for i = 1, CEL.Counts[#CEL.Counts] do
		table.insert(paths, {
			phase = rng:NextNumber(0, 2 * math.pi),
			dir = if i % 2 == 0 then 1 else -1,
			speed = rng:NextNumber(CEL.Speed[1], CEL.Speed[2]),
			lane = rng:NextNumber(CEL.Lane[1], CEL.Lane[2]),
			bob = rng:NextNumber(0, 2 * math.pi),
			bobRate = rng:NextNumber(CEL.BobRate[1], CEL.BobRate[2]),
		})
	end
	return paths
end
function ZoneEffects.celestialPoint(path, t: number, zMid: number, span: number): Vector3
	local along, across = span / 2 - CEL.EndMargin, CEL.HalfWidth
	local angle = path.phase + path.dir * path.speed / ((along + across) / 2) * t
	local mid, rise = (CEL.Bottom + CEL.Top) / 2, (CEL.Top - CEL.Bottom) / 2
	return Vector3.new(across * path.lane * math.sin(angle), mid + rise * math.sin(path.bobRate * t + path.bob), zMid + along * math.cos(angle))
end
-- The Celestial Realm's circles (built by the server) turn about the vertical, neighbours in opposite directions,
-- and the stars fly their paths. Everything is local, anchored and noninteractive. Graphics sets how many stars
-- show and their emitter rates; reduced motion holds the stars still (their Neon balls stay as static stars),
-- turns their emitters off and stops the circles; beyond CEL.Distance everything pauses.
local function startCelestial(zones: Instance)
	local zone
	for _, z in zones:GetChildren() do
		if z:GetAttribute("Theme") == CEL.Theme then zone = z end
	end
	if not zone then return end
	local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
	local zMid, span = Config.World.SafeLineZ - (lo + hi) / 2, hi - lo
	local centre = Vector3.new(0, 1, zMid)
	local folder = Instance.new("Folder")
	folder.Name = "LocalCelestialStars"
	folder.Parent = workspace
	local stars = {}
	for i, path in ZoneEffects.celestialPaths() do
		local ball = Instance.new("Part")
		ball.Name = "CelestialStar" .. i
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * CEL.BallSize
		ball.Material = Enum.Material.Neon
		ball.Color = CEL.BallColor
		ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery = true, false, false, false
		ball.CastShadow = false
		ball.Position = ZoneEffects.celestialPoint(path, 0, zMid, span)
		local function emitter(name: string): ParticleEmitter
			local e = Instance.new("ParticleEmitter")
			e.Name = name
			e:SetAttribute("SourceModelId", CEL.Source)
			e.Texture = CEL.Texture
			e.Color = ColorSequence.new(CEL.Color)
			e.Transparency = numbers({ { 0, 1 }, { 0.52, 0.51 }, { 1, 1 } })
			e.LightEmission, e.LightInfluence = 0, 0
			e.Orientation = Enum.ParticleOrientation.FacingCamera
			e.Acceleration, e.Drag = Vector3.zero, 0
			e.LockedToPart = false
			e.ZOffset = 0
			e.Enabled = false
			e.Parent = ball
			return e
		end
		local glow = emitter("StarGlow")
		glow.Lifetime = NumberRange.new(0.25)
		glow.Speed = NumberRange.new(0)
		glow.Size = numbers({ { 0, 0 }, { 1, 1.69 * CEL.Scale } })
		local trail = emitter("StarTrail")
		trail.Lifetime = NumberRange.new(1)
		trail.Speed = NumberRange.new(CEL.TrailSpeed)
		trail.SpreadAngle = Vector2.new(360, 360)
		trail.Size = numbers({ { 0, 0.37 * CEL.Scale }, { 1, 0 } })
		trail.Rotation = NumberRange.new(0, 360)
		trail.RotSpeed = NumberRange.new(0, 360)
		ball.Parent = folder
		table.insert(stars, { part = ball, path = path, glow = glow, trail = trail })
	end
	local circles = {}
	local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
	local holder = visuals and visuals:WaitForChild("CelestialCircles", 10)
	for i = 1, Config.ZoneDressing[CEL.Theme].CircleCount do
		local circle = if holder then holder:WaitForChild("CelestialCircle" .. i, 10) :: BasePart? else nil
		if circle then table.insert(circles, { part = circle, base = circle.CFrame, dir = if i % 2 == 0 then -1 else 1 }) end
	end
	if #circles == 0 then warn("ZoneEffects: missing celestial circles") end
	local t, angle, pending, state = 0, 0, 0, ""
	local function apply(moving: boolean)
		local g = ClientState.graphics
		local count, glowRate, trailRate = CEL.Counts[g] or 0, CEL.CoreRates[g] or 0, CEL.TrailRates[g] or 0
		for i, s in stars do
			local shown = i <= count
			s.part.Transparency = if shown then 0 else 1
			s.glow.Rate, s.trail.Rate = glowRate, trailRate
			s.glow.Enabled = shown and moving and glowRate > 0
			s.trail.Enabled = shown and moving and trailRate > 0
			if not s.glow.Enabled then s.glow:Clear() end
			if not s.trail.Enabled then s.trail:Clear() end
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local moving = root ~= nil and not ClientState.reducedMotion and (root.Position - centre).Magnitude <= CEL.Distance
		local key = tostring(ClientState.graphics) .. tostring(moving)
		if key ~= state then
			state = key
			apply(moving)
		end
		if not moving then
			pending = 0
			return
		end
		pending += math.min(dt, 0.1)
		if pending >= 1 / CEL.UpdateHz then
			t += pending
			angle += math.rad(CEL.CircleSpin) * pending
			pending = 0
			for _, s in stars do
				if s.part.Transparency < 1 then s.part.Position = ZoneEffects.celestialPoint(s.path, t, zMid, span) end
			end
			for _, c in circles do
				c.part.CFrame = CFrame.new(c.base.Position) * CFrame.Angles(0, c.dir * angle, 0) * c.base.Rotation
			end
		end
	end)
end
-- Dimensional Rift glitch particles (Config.ZoneGlitch): the most particles that can be alive at once at a graphics
-- level. A continuous emitter keeps at most ceil(rate x longest life) + 1 alive (one more for emission timing); bursts
-- fire at least 1 / BurstRates apart, so at most floor(PixelLife[2] x BurstRates) + 1 overlap, each BurstSize at once.
function ZoneEffects.glitchPeak(g: number): number
	local function steady(rate: number, life: number): number
		return if rate > 0 then math.ceil(rate * life - 1e-9) + 1 else 0
	end
	local rate = GLITCH.BurstRates[g]
	local bursts = if rate > 0 then math.floor(GLITCH.PixelLife[2] * rate + 1e-9) + 1 else 0
	return steady(GLITCH.StreakRates[g], GLITCH.StreakLife[2]) + 2 * steady(GLITCH.NoiseRates[g], GLITCH.NoiseLife[2]) + bursts * GLITCH.BurstSize[g]
end
-- Times (os.clock) and sizes of the bursts fired, so the spec can check their spacing against glitchPeak.
local burstLog: { { at: number, size: number } } = {}
function ZoneEffects.glitchBurstLog(): { { at: number, size: number } }
	return table.clone(burstLog)
end
-- How far a pixel can travel from where it bursts: drag halves its speed every 1 / PixelDrag seconds (the
-- conservative reading of Roblox drag), and its life ends it sooner still; plus its own half size.
function ZoneEffects.glitchPixelReach(): number
	local speed = GLITCH.PixelSpeed[2]
	return math.min(speed * GLITCH.PixelLife[2], speed / (GLITCH.PixelDrag * math.log(2))) + GLITCH.PixelSize / 2
end
-- The air of the Dimensional Rift zone: colour-split streaks through the whole walkway, pixel noise along both inner
-- skins and short pixel bursts at random points, all in workspace.LocalGlitch and kept between the floor and the wall
-- top (box plus particle reach). Graphics sets the rates; reduced motion or distance turns them off and clears them.
-- A burst is a sudden bright change, so it only fires when GlitchMotion's shared flash limiter allows.
local function startGlitch(zones: Instance)
	local zone
	for _, z in zones:GetChildren() do
		if z:GetAttribute("Theme") == GLITCH.Theme then zone = z end
	end
	if not zone then return end
	local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
	local zMid, span = Config.World.SafeLineZ - (lo + hi) / 2, hi - lo
	local centre = Vector3.new(0, 1, zMid)
	local folder = Instance.new("Folder")
	folder.Name = "LocalGlitch"
	folder.Parent = workspace
	local function carrier(name: string, size: Vector3, at: Vector3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position = name, size, at
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Transparency = 1
		p.CastShadow = false
		p.Parent = folder
		return p
	end
	local function emitter(parent: Part, name: string, texture: string, source: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e:SetAttribute("SourceModelId", source)
		e.Texture = texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Acceleration, e.Drag = Vector3.zero, 0
		e.LockedToPart = false
		e.LightInfluence = 0
		e.ZOffset = 0
		e.Enabled = false
		e.Parent = parent
		return e
	end
	local height = GLITCH.StreakTop - GLITCH.StreakBottom
	local midY = (GLITCH.StreakTop + GLITCH.StreakBottom) / 2
	-- Facing the camera with world up, the squash only widens a streak: it reaches StreakSize / 2 up and down.
	local streakReach = GLITCH.StreakSize * (1 + math.abs(GLITCH.StreakSquash)) / 2
	local streakBox = carrier("GlitchStreaks", Vector3.new(2 * GLITCH.StreakHalfWidth, height, span - 2 * streakReach), Vector3.new(0, midY, zMid))
	local streaks = emitter(streakBox, "Streaks", GLITCH.StreakTexture, GLITCH.StreakSource)
	streaks.Lifetime = NumberRange.new(GLITCH.StreakLife[1], GLITCH.StreakLife[2])
	streaks.Speed = NumberRange.new(0)
	streaks.Size = NumberSequence.new(GLITCH.StreakSize)
	streaks.Squash = numbers({ { 0, 0 }, { 1, GLITCH.StreakSquash } })
	streaks.Transparency = numbers(GLITCH.StreakTransparency)
	streaks.Color = ColorSequence.new(GLITCH.StreakColor)
	streaks.LightEmission = GLITCH.StreakLightEmission
	streaks.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
	local entries = { { emitter = streaks, rates = GLITCH.StreakRates } }
	for _, side in { -1, 1 } do
		local box = carrier("GlitchNoise" .. side, Vector3.new(GLITCH.NoiseDepth, height, span - GLITCH.NoiseSize), Vector3.new(side * GLITCH.NoiseX, midY, zMid))
		local noise = emitter(box, "Noise", GLITCH.NoiseTexture, GLITCH.NoiseSource)
		noise.Lifetime = NumberRange.new(GLITCH.NoiseLife[1], GLITCH.NoiseLife[2])
		noise.Speed = NumberRange.new(0)
		noise.Size = NumberSequence.new(GLITCH.NoiseSize)
		noise.Transparency = numbers(GLITCH.NoiseTransparency)
		noise.Color = ColorSequence.new(GLITCH.NoiseColor)
		noise.LightEmission = GLITCH.NoiseLightEmission
		noise.Orientation = Enum.ParticleOrientation.FacingCamera
		table.insert(entries, { emitter = noise, rates = GLITCH.NoiseRates })
	end
	local burstPart = carrier("GlitchPixels", Vector3.new(0.1, 0.1, 0.1), Vector3.new(0, midY, zMid))
	local pixels = {}
	for i, colour in GLITCH.PixelColors do
		local e = emitter(burstPart, "Pixels" .. i, GLITCH.PixelTexture, GLITCH.PixelSource)
		e.Rate = 0
		e.Lifetime = NumberRange.new(GLITCH.PixelLife[1], GLITCH.PixelLife[2])
		e.Speed = NumberRange.new(GLITCH.PixelSpeed[1], GLITCH.PixelSpeed[2])
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = GLITCH.PixelDrag
		e.Size = NumberSequence.new(GLITCH.PixelSize)
		e.Transparency = numbers(GLITCH.PixelTransparency)
		e.Color = ColorSequence.new(colour)
		e.LightEmission = GLITCH.PixelLightEmission
		e.Orientation = Enum.ParticleOrientation.FacingCamera
		table.insert(pixels, e)
	end
	local reach = ZoneEffects.glitchPixelReach()
	local rng = Random.new(GLITCH.Seed)
	local state, sinceBurst = "", 0
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local active = root ~= nil and not ClientState.reducedMotion and (root.Position - centre).Magnitude <= GLITCH.Distance
		local g = ClientState.graphics
		local key = tostring(g) .. tostring(active)
		if key ~= state then
			state = key
			for _, entry in entries do
				entry.emitter.Rate = entry.rates[g] or 0
				entry.emitter.Enabled = active and entry.emitter.Rate > 0
				if not active then entry.emitter:Clear() end
			end
			if not active then
				for _, e in pixels do e:Clear() end
			end
			sinceBurst = 0
		end
		if not active then return end
		local rate = GLITCH.BurstRates[g] or 0
		sinceBurst += math.min(dt, 0.1)
		if rate <= 0 or sinceBurst < 1 / rate then return end
		-- Refused by the flash limiter: ask again next frame. The timer only restarts when a burst fires, so bursts
		-- stay at least 1 / rate apart (glitchPeak relies on it).
		if not GlitchMotion.tryFlash() then return end
		sinceBurst = 0
		local h = GLITCH.BurstHalfWidth
		burstPart.Position = Vector3.new(rng:NextNumber(-h, h), rng:NextNumber(GLITCH.BurstBottom, GLITCH.BurstTop), rng:NextNumber(zMid - span / 2 + reach, zMid + span / 2 - reach))
		-- Two of the source's colours per burst, splitting its pixels between them.
		local n = GLITCH.BurstSize[g] or 0
		local a = rng:NextInteger(1, #pixels)
		local b = (a + rng:NextInteger(0, #pixels - 2)) % #pixels + 1
		pixels[a]:Emit(math.floor(n / 2))
		pixels[b]:Emit(n - math.floor(n / 2))
		table.insert(burstLog, { at = os.clock(), size = n })
		if #burstLog > 200 then table.remove(burstLog, 1) end
	end)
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
		if theme == VOID.Theme then task.spawn(addVoidRays, effects, zone, entries) end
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
	task.spawn(startVoid, zones)
	task.spawn(startCelestial, zones)
	task.spawn(startGlitch, zones)
	task.spawn(function()
		while effects.Parent do
			refresh()
			task.wait(1)
		end
	end)
end
return ZoneEffects
