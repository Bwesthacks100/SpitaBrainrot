--!strict
-- Bounded local reinterpretations of inspected Creator Store particle assets. Textures and
-- source IDs are recorded in ASSET-INVENTORY.md; rights and eventual access are unverified.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local ZoneEffects = {}
local EFFECTS = {
	["Lava Canyon"] = { texture = "rbxassetid://2683896539", source = "6888930318", color = Color3.fromRGB(255, 125, 40), rate = 8, speed = 3 },
	["Crystal Caves"] = { texture = "rbxassetid://99851851", source = "243533538", color = Color3.fromRGB(188, 229, 255), rate = 6, speed = 2 },
	["Cloud Kingdom"] = { texture = "rbxassetid://569507523", source = "8306030089", color = Color3.fromRGB(255, 250, 170), rate = 3, speed = 1 },
	["Dimensional Rift"] = { texture = "rbxassetid://5352896021", source = "13435646872", color = Color3.fromRGB(224, 130, 255), rate = 4, speed = 3 },
	["Infinity Realm"] = { texture = "rbxassetid://11620040569", source = "96144751629641", color = Color3.fromRGB(210, 245, 255), rate = 3, speed = 1 },
}
-- Additional source textures are rendered as small, capped local effects; original
-- emitters, audio, lights, constraints and scripts are deliberately not copied.
local EXTRA_EFFECTS = {
 ["Lava Canyon"] = {
  { texture = "rbxassetid://1038411245", source = "10383034781", color = Color3.fromRGB(255, 145, 70), rate = 2, speed = 2 },
  { texture = "rbxassetid://248625108", source = "8615444063", color = Color3.fromRGB(255, 135, 55), rate = 2, speed = 2 },
 },
 ["Outer Space"] = {{ texture = "rbxassetid://74697410", source = "11399290832", color = Color3.fromRGB(255, 202, 75), rate = 2, speed = 1 }},
 ["Cloud Kingdom"] = {
  { texture = "rbxassetid://11492870634", source = "16138018021", color = Color3.fromRGB(240, 242, 255), rate = 2, speed = 1 },
  { texture = "rbxassetid://6956634044", source = "12833834270", color = Color3.fromRGB(230, 235, 255), rate = 2, speed = 1 },
 },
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
				if zone:GetAttribute("Theme") == "Lava Canyon" then
					e.LightEmission = 1
					e.Transparency = NumberSequence.new(0.4)
				end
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
			local near = root ~= nil and not ClientState.reducedMotion and (root.Position - entry.part.Position).Magnitude <= 180
			if entry.rates then
				entry.emitter.Rate = entry.rates[ClientState.graphics] or 0
				entry.emitter.Enabled = near and entry.emitter.Rate > 0
				-- Long-lived flakes would otherwise keep drifting for up to ten seconds.
				if ClientState.reducedMotion then entry.emitter:Clear() end
			else
				entry.emitter.Enabled = near and ClientState.graphics >= 2
			end
		end
	end
	SettingsApply.onChange(refresh)
	task.spawn(startStars, zones)
	task.spawn(function()
		while effects.Parent do
			refresh()
			task.wait(1)
		end
	end)
end
return ZoneEffects
