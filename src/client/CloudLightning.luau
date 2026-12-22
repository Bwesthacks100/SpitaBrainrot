--!strict
-- Local, visual-only storm. One clock for the entire zone, including both sides of the walls.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local storm = Config.ZoneLightning
local CloudLightning = {}

local function carrier(parent: Instance, name: string, position: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Position, part.Size = name, position, size
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Transparency, part.CastShadow = 1, false
	part.Parent = parent
	return part
end

local function emitter(parent: Instance, id: string, texture: string, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e:SetAttribute("SourceModelId", id)
	e.Texture, e.Enabled, e.Rate = texture, false, 0
	e.Speed, e.Lifetime = NumberRange.new(0), NumberRange.new(life)
	e.Size = NumberSequence.new(size)
	e.LightEmission, e.LightInfluence = 0.55, 0
	e.Parent = parent
	return e
end

local function fade(peak: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- Pool one polyline per arc. Points live in the carrier's local frame. Each link is straight,
-- with adjoining links sharing an attachment so even steep turns meet.
local function arc(parent: Part, count: number, width: number, beams: {Beam})
	local points: {Attachment} = {}
	for i = 0, count do
		local point = Instance.new("Attachment")
		point.Parent = parent
		if i > 0 then
			local b = Instance.new("Beam")
			b.Attachment0, b.Attachment1 = points[i], point
			b.Segments, b.Enabled, b.FaceCamera = 1, false, true
			b.Width0, b.Width1 = width * (1 - (i - 1) / (2 * count)), width * (1 - i / (2 * count))
			b.Color = ColorSequence.new(Color3.fromRGB(96, 183, 255), Color3.fromRGB(200, 237, 255))
			b.LightEmission, b.LightInfluence, b.Brightness = 0.55, 0, 1
			b.Parent = parent
			table.insert(beams, b)
		end
		table.insert(points, point)
	end
	return points
end

function CloudLightning.start(zone: Instance)
	local floor = zone:WaitForChild("ImportedStaticVisuals"):WaitForChild("SuppliedFloor") :: BasePart
	local centre = floor.Position + Vector3.yAxis * floor.Size.Y / 2
	local half, span = floor.Size.X / 2, floor.Size.Z
	local rng = Random.new()
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LocalCloudLightning", workspace

	-- A continuous wispy ground layer remains still even when particles are disabled.
	local mist = carrier(folder, "Mist", centre + Vector3.yAxis * 0.08, Vector3.new(2 * half, 0.04, span))
	local veil = Instance.new("Texture")
	veil.Texture, veil.Face = storm.FogTexture, Enum.NormalId.Top
	veil.StudsPerTileU, veil.StudsPerTileV = half, span / 5
	veil.Transparency, veil.Parent = 0.64, mist
	local air = carrier(folder, "Drift", centre + Vector3.yAxis * 0.4, Vector3.new(2 * half - 8, 0.2, span - 8))
	local fog = emitter(air, storm.Fog, storm.FogTexture, 5, 3)
	fog.Squash = NumberSequence.new(-1.5) -- Widen the wisps and compress their height.
	fog.Transparency = fade(0.88)
	fog.LightEmission = 0
	fog.Acceleration = Vector3.new(0.18, 0, 0)

	local surfaces: {ParticleEmitter} = {}
	local function surface(name: string, offset: Vector3, size: Vector3)
		local box = carrier(folder, name, centre + offset, size)
		local e = emitter(box, storm.Surface, storm.ArcTexture, 3, 1)
		e.Size = NumberSequence.new(3, 0)
		e.Transparency = fade(0.38)
		e.Rotation, e.RotSpeed = NumberRange.new(-360, 360), NumberRange.new(-50, 50)
		e.Color = ColorSequence.new(Color3.fromRGB(164, 221, 255))
		table.insert(surfaces, e)
	end
	surface("Floor", Vector3.yAxis * 0.14, Vector3.new(2 * half - 4, 0.04, span - 4))
	for _, side in {-1, 1} do
		for _, face in {-1, 1} do
			local x = side * (half + 1 + face * 1.36)
			surface("Wall" .. side .. "_" .. face, Vector3.new(x, 6.5, 0), Vector3.new(0.04, 10, span - 4))
		end
	end

	local sky = carrier(folder, "Sky", centre, Vector3.one * 0.1)
	local beams: {Beam} = {}
	local bolt = arc(sky, 16, 0.5, beams)
	local forks = { arc(sky, 4, 0.17, beams), arc(sky, 4, 0.17, beams) }
	local traces = { arc(sky, 8, 0.1, beams), arc(sky, 8, 0.1, beams), arc(sky, 8, 0.1, beams) }
	local foot = bolt[#bolt]
	local impact = emitter(foot, storm.Strike, storm.ImpactTexture, 3.5, 0.42)
	impact.FlipbookLayout, impact.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	impact.Color, impact.Transparency = ColorSequence.new(Color3.fromRGB(65, 146, 255)), fade(0.5)
	local glow = emitter(foot, storm.Strike, storm.GlowTexture, 6, 0.42)
	glow.Color, glow.Transparency = ColorSequence.new(Color3.fromRGB(0, 170, 255)), fade(0.86)

	local function pulse(level: number)
		local function jitter()
			return rng:NextNumber(-1, 1)
		end
		local landing = Vector3.new(jitter() * (half - 3), 0, jitter() * (span / 2 - 3))
		for i, point in bolt do
			local t = (#bolt - i) / (#bolt - 1)
			point.Position = landing + Vector3.new(2.4 * jitter(), storm.Height * t, 2.4 * jitter())
		end
		foot.Position = landing
		for n, fork in forks do
			local start = bolt[n * 5].Position
			for i, point in fork do
				local t = (i - 1) / (#fork - 1)
				point.Position = start + Vector3.new(-start.X + jitter() * 5, -12, -math.sign(start.Z) * 6) * t
			end
		end
		-- Short, jagged discharges lie flat against the two inner panels and the bricks.
		for n, trace in traces do
			local z = jitter() * (span / 2 - 8)
			local across = jitter() * (if n == 3 then half - 2 else 5)
			for i, point in trace do
				local along = z + (i - 5) * 2
				local v = across + jitter()
				point.Position = if n == 3 then Vector3.new(v, 0.07, along)
					else Vector3.new((2 * n - 3) * (half - 0.36), 6.5 + v, along)
			end
		end
		for _, e in surfaces do e:Emit(storm.SurfaceCounts[level]) end
		impact:Emit(1)
		glow:Emit(1)
	end

	local active, nextPulse, lastPulse = false, 0, -math.huge
	local function refresh()
		local wasActive = active
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		active = not ClientState.reducedMotion and root ~= nil and (root.Position - centre).Magnitude <= storm.Distance
		fog.Rate = if active then storm.FogRates[ClientState.graphics] else 0
		fog.Enabled = active
		if wasActive and not active then
			-- Cancel the envelope but preserve nextPulse across rapid settings changes.
			lastPulse = -math.huge
			for _, e in surfaces do e:Clear() end
			impact:Clear()
			glow:Clear()
			fog:Clear()
			for _, b in beams do b.Enabled = false end
		end
	end
	SettingsApply.onChange(refresh)
	local checkAt = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now >= checkAt then
			refresh()
			checkAt = now + 0.5
		end
		if not active then return end
		if now >= nextPulse then
			local level = ClientState.graphics
			lastPulse = now
			nextPulse = now + math.max(storm.MinInterval, storm.Intervals[level]) + rng:NextNumber(0, 0.25)
			pulse(level)
		end
		local t = (now - lastPulse) / 0.48
		if t < 1 then
			local transparency = NumberSequence.new(0.2 + 0.8 * math.abs(2 * t - 1))
			for _, b in beams do
				b.Transparency, b.Enabled = transparency, true
			end
		elseif beams[1].Enabled then
			for _, b in beams do b.Enabled = false end
		end
	end)
end

return CloudLightning
