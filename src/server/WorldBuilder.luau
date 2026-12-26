--!strict
-- Builds the graybox world by script: lobby, safe line, launch pad, marked alley, personal spawns.
-- Idempotent: rebuilds only parts that are missing, never deletes foreign instances.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local MaterialUpgrade = require(Shared:WaitForChild("MaterialUpgrade"))

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")

local WorldBuilder = {}

-- Keep the existing named text carrier and all live GUI bindings. Missing templates retain the original sign.
-- Returns true once the model is in place, so callers can hide the old supports only then.
local SIGNAGE = Config.Signage
local function signTemplate(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("Signage")
	local template = library and library:FindFirstChild(id)
	return if template and template:IsA("Model") then template else nil
end

local function dressSign(sign: BasePart, id: string, height: number, offsetY: number?): boolean
	local template = signTemplate(id)
	if not template then return false end
	local visual = template:Clone()
	visual.Name = "SignVisual"
	local _, size = visual:GetBoundingBox()
	if size.Y <= 0 then visual:Destroy() return false end
	visual:ScaleTo(height / size.Y)
	local center = visual:GetBoundingBox()
	visual:PivotTo(sign.CFrame * CFrame.new(0, offsetY or 0, SIGNAGE.SignFrontOffset) * center:Inverse() * visual:GetPivot())
	for _, part in visual:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		end
	end
	visual.Parent = sign
	sign.Transparency = 1
	return true
end

-- Old supports stay as the fallback; once a sign model stands they would poke out under its legs.
local function hideSupports(parts: { BasePart })
	for _, p in parts do
		p.Transparency = 1
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	end
end

-- Alley runs along -Z from the pad. Forward is exported so server and client agree.
WorldBuilder.Forward = Config.World.Forward

local function folder(name: string): Folder
	local f = workspace:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = workspace
	end
	return f :: Folder
end

local function part(parent: Instance, name: string, size: Vector3, pos: Vector3, color: Color3): Part
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing :: Part
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function WorldBuilder.padSpec(): Types.PadSpec
	return LaunchMath.padSpec()
end

function WorldBuilder.build()
	local W = Config.World
	local pad = W.PadPosition
	local lobby, alley, safe, bases =
		folder("Lobby"), folder("Alley"), folder("SafeLine"), folder("Bases")
	folder("Shops")
	folder("Events")

	-- Lobby floor: pad sits at its front edge.
	part(lobby, "Floor", Vector3.new(120, 2, 90), Vector3.new(0, 0, 25), Color3.fromRGB(190, 190, 200))

	-- A large rectangle that almost reaches both walls (ASK-54); its size comes from Config.World.AlleyWidth.
	local spec = LaunchMath.padSpec()
	part(lobby, "LaunchPad", Vector3.new(spec.halfX * 2, 0.4, spec.halfZ * 2), pad, Color3.fromRGB(150, 70, 210))

	-- Safe line: bright strip on the lobby side of the pad (runners must cross back over it).
	part(safe, "SafeLine", Vector3.new(120, 0.2, 2), Vector3.new(0, 1.05, Config.World.SafeLineZ), Color3.fromRGB(80, 220, 120))

	-- Straight alley along -Z with distance markers.
	local mid = pad + WorldBuilder.Forward * (W.AlleyLength / 2)
	part(alley, "Floor", Vector3.new(W.AlleyWidth, 2, W.AlleyLength), Vector3.new(mid.X, 0, mid.Z), Color3.fromRGB(110, 110, 120))
	for d = W.MarkerEvery, W.AlleyLength, W.MarkerEvery do
		local major = d % (W.MarkerEvery * 4) == 0
		local pos = pad + WorldBuilder.Forward * d
		local stripe = part(alley, "Marker_" .. d, Vector3.new(W.AlleyWidth, 0.1, major and 1.2 or 0.5), Vector3.new(pos.X, 1.05, pos.Z), major and Color3.fromRGB(255, 220, 60) or Color3.fromRGB(230, 230, 230))
		if major and not stripe:FindFirstChild("Label") then
			local gui = Instance.new("SurfaceGui")
			gui.Name = "Label"
			gui.Face = Enum.NormalId.Top
			gui.Parent = stripe
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.TextScaled = true
			t.Text = tostring(d)
			t.Parent = gui
		end
	end

	WorldBuilder.buildZones(alley)
	WorldBuilder.buildPlaza(lobby)
	for slot = 1, W.SpawnSlots do
		WorldBuilder.buildBase(bases, slot)
	end
	WorldBuilder.buildShops(folder("Shops"))
	WorldBuilder.buildSky()
	WorldBuilder.buildBoundary()
	WorldBuilder.applyMaterialUpgrade()
end

-- ASK-58: names a MaterialService variant (Config.MaterialUpgrade.Variants) on every part of the plaza, camps, shops,
-- lobby and world boundary that uses its base material. Only MaterialVariant, a tag and an attribute are written, never
-- Material, collision, size or position, and MaterialUpgrade.isFrozen keeps the alley and its entrance out. The tag and
-- attribute let a client on low graphics clear the name locally. Returns how many parts were upgraded.
function WorldBuilder.applyMaterialUpgrade(): number
	local U = Config.MaterialUpgrade
	if U.Enabled ~= 1 then
		return 0
	end
	local count = 0
	for _, rootName in U.Roots do
		local root = workspace:FindFirstChild(rootName)
		for _, d in if root then root:GetDescendants() else {} do
			local variant = if d:IsA("BasePart") then MaterialUpgrade.variantFor(d) else nil
			if variant and d:IsA("BasePart") then
				d.MaterialVariant = variant
				d:SetAttribute(U.Attribute, variant)
				CollectionService:AddTag(d, U.Tag)
				count += 1
			end
		end
	end
	return count
end


-- ---------------------------------------------------------------------------------------------
-- World (06): zones, plaza, bases, shops, stations. Everything is anchored; scenery is
-- non-colliding and non-queryable so distant goals cost nothing at runtime.

local function cpart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing :: Part
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- A continuous, collidable grass underlay and perimeter enclose every base and the whole
-- compressed chase, including the wall's maximum lead behind the furthest landing. Existing
-- floors sit above the grass to avoid changing their collision surfaces.
function WorldBuilder.buildBoundary()
	local W = Config.World
	local halfWidth = W.BaseRingRadius + 125
	local north = W.PlazaCenter.Z + W.BaseRingRadius + 115
	local lead = math.max(Config.Balance.LeadMin, W.AlleyLength * Config.Balance.LeadFraction)
	local south = W.SafeLineZ - W.AlleyLength - lead - 60
	local length = north - south
	local center = (north + south) / 2
	local enclosure = folder("WorldBoundary")
	local ground = part(enclosure, "Grass", Vector3.new(halfWidth * 2, 2, length), Vector3.new(0, -0.1, center), Color3.fromRGB(93, 187, 66))
	ground.Material = Enum.Material.Grass
	local height, thickness = 32, 4
	for _, side in { -1, 1 } do
		local wall = part(enclosure, if side < 0 then "WestWall" else "EastWall", Vector3.new(thickness, height, length + thickness), Vector3.new(side * halfWidth, 0.9 + height / 2, center), Color3.fromRGB(154, 114, 74))
		wall.Material = Enum.Material.Brick
	end
	for _, edge in { { name = "NorthWall", z = north }, { name = "SouthWall", z = south } } do
		local wall = part(enclosure, edge.name, Vector3.new(halfWidth * 2 + thickness, height, thickness), Vector3.new(0, 0.9 + height / 2, edge.z), Color3.fromRGB(154, 114, 74))
		wall.Material = Enum.Material.Brick
	end
end

local function scenery(p: Part): Part
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

-- Brown pillars from under each leg of a dressed sign down into the ground (Y0), so the model doesn't float.
local function signPillars(parent: Instance, sign: BasePart, share: number, size: number, collide: boolean)
	local box, extent = (sign:FindFirstChild("SignVisual") :: Model):GetBoundingBox()
	local bottom = box.Position.Y - extent.Y / 2 + 0.5 -- tucked half a stud into the foot
	for _, sx in { -1, 1 } do
		local at = box.Position + sign.CFrame.RightVector * sx * share * extent.X
		local pillar = cpart(parent, "SignPillar" .. sx, Vector3.new(size, bottom, size), sign.CFrame.Rotation + Vector3.new(at.X, bottom / 2, at.Z), SIGNAGE.SignPillarColor, Enum.Material.Wood)
		pillar.CanCollide, pillar.CanTouch, pillar.CanQuery = collide, false, false
	end
end

local function surfaceText(p: Part, face: Enum.NormalId, text: string, name: string?, color: Color3?): TextLabel
	local gui = p:FindFirstChild("Gui" .. (name or "")) :: SurfaceGui?
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name = "Gui" .. (name or "")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.Parent = p
	end
	local l = (gui :: SurfaceGui):FindFirstChild("Text") :: TextLabel?
	if not l then
		l = Instance.new("TextLabel")
		l.Name = "Text"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = color or Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0
		l.Parent = gui
	end
	(l :: TextLabel).Text = text
	return l :: TextLabel
end

local function billboard(p: Part, text: string, y: number, width: number?): TextLabel
	local gui = p:FindFirstChild("Billboard") :: BillboardGui?
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "Billboard"
		gui.Size = UDim2.fromOffset(width or 220, 50)
		gui.StudsOffset = Vector3.new(0, y, 0)
		gui.AlwaysOnTop = false
		gui.MaxDistance = 45 -- near labels only: eight bases of labels must not pile up from the lobby
		gui.Parent = p
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0
		l.Parent = gui
	end
	local l = (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
	l.Text = text
	return l
end

local function prompt(p: Part, action: string, object: string, attrs: { [string]: any }): ProximityPrompt
	local pr = p:FindFirstChildOfClass("ProximityPrompt")
	if not pr then
		pr = Instance.new("ProximityPrompt")
		pr.ActionText = action
		pr.ObjectText = object
		pr.MaxActivationDistance = 12
		pr.RequiresLineOfSight = false
		pr.HoldDuration = 0
		pr.Parent = p
	end
	for k, v in attrs do
		(pr :: ProximityPrompt):SetAttribute(k, v)
	end
	return pr :: ProximityPrompt
end

-- 12 themed zone segments along the alley: floor overlay, checkerboard walls, grass rim, a zone
-- gate with the theme and wall names, a few cheap props and a tall beacon that stays visible.
-- Explicit palettes keep every named biome distinct without external assets or animated effects.
local THEME_LOOK = {
	["Grassland"] = { Color3.fromRGB(102, 190, 75), Color3.fromRGB(130, 207, 90), Color3.fromRGB(73, 148, 62), Enum.Material.Grass, "Tree" },
	["Candy Valley"] = { Color3.fromRGB(255, 172, 210), Color3.fromRGB(255, 210, 228), Color3.fromRGB(221, 106, 165), Enum.Material.SmoothPlastic, "Candy" },
	["Crystal Caves"] = { Color3.fromRGB(87, 76, 142), Color3.fromRGB(114, 105, 170), Color3.fromRGB(53, 48, 95), Enum.Material.Slate, "Crystal" },
	["Lava Canyon"] = { Color3.fromRGB(196, 40, 28), Color3.fromRGB(107, 61, 48), Color3.fromRGB(47, 38, 37), Enum.Material.Basalt, "Lava" },
	["Golden Kingdom"] = { Color3.fromRGB(218, 185, 103), Color3.fromRGB(255, 221, 132), Color3.fromRGB(181, 135, 52), Enum.Material.Sandstone, "Pillar" },
	["Frozen Wasteland"] = { Color3.fromRGB(185, 226, 247), Color3.fromRGB(224, 247, 255), Color3.fromRGB(125, 192, 224), Enum.Material.Ice, "Ice" },
	["Cloud Kingdom"] = { Color3.fromRGB(201, 223, 255), Color3.fromRGB(244, 246, 255), Color3.fromRGB(168, 194, 239), Enum.Material.SmoothPlastic, "Cloud" },
	["Outer Space"] = { Color3.fromRGB(39, 43, 82), Color3.fromRGB(71, 66, 126), Color3.fromRGB(25, 28, 58), Enum.Material.Slate, "Star" },
	-- All white (agent_reco): the Light (wall) skins cover the floor and walls; the rims and pillars match them.
	["Celestial Realm"] = { Color3.fromRGB(245, 245, 248), Color3.fromRGB(250, 250, 252), Color3.fromRGB(238, 238, 244), Enum.Material.SmoothPlastic, "Pillar" },
	["Black Hole"] = { Color3.fromRGB(39, 29, 60), Color3.fromRGB(27, 42, 53), Color3.fromRGB(17, 15, 26), Enum.Material.Brick, "Rift" },
	-- Dark glitch base (agent_reco): the glitch skins cover the floor and walls; the rims and outside blocks match them.
	["Dimensional Rift"] = { Color3.fromRGB(26, 18, 42), Color3.fromRGB(44, 28, 72), Color3.fromRGB(30, 20, 52), Enum.Material.SmoothPlastic, "Rift" },
	-- Black void (agent_reco): the Black Fade Wall skins cover the floor and walls; the wall tops and rims match them.
	["Infinity Realm"] = { Color3.fromRGB(17, 17, 17), Color3.fromRGB(17, 17, 17), Color3.fromRGB(12, 12, 14), Enum.Material.SmoothPlastic, "Crystal" },
}

local ZoneAssetParts = require(script.Parent:WaitForChild("ZoneAssetParts"))

function WorldBuilder.buildZones(alley: Folder)
	local W = Config.World
	local home = W.SafeLineZ
	local folderZ = alley:FindFirstChild("Zones")
	if folderZ then
		return
	end
	local zonesF = Instance.new("Folder")
	zonesF.Name = "Zones"
	zonesF.Parent = alley
	local halfW = W.AlleyWidth / 2
	for _, zone in WorldData.zones do
		local look = THEME_LOOK[zone.theme]
		assert(look, "Missing world theme: " .. zone.theme)
		local f = Instance.new("Folder")
		f.Name = ("Zone%02d_%s"):format(zone.index, zone.rarity)
		f:SetAttribute("Theme", zone.theme)
		f:SetAttribute("Wall", zone.wall)
		f:SetAttribute("LocalLo", zone.localLo)
		f:SetAttribute("LocalHi", zone.localHi)
		f:SetAttribute("LogicalUpper", if zone.upper == math.huge then -1 else zone.upper)
		f.Parent = zonesF
		local span = zone.localHi - zone.localLo
		local zMid = home - (zone.localLo + zone.localHi) / 2
		-- Floor appearances use built-in materials from the inspected Lava Wall (11687402067)
		-- and Ice Wall (11687409605); the collision surface beneath remains unchanged.
		local floorMaterial = if zone.theme == "Lava Canyon" then Enum.Material.CrackedLava else look[4]
		local fl = cpart(f, "Floor", Vector3.new(W.AlleyWidth, 0.04, span), CFrame.new(0, 1.02, zMid), look[1], floorMaterial)
		fl.CanCollide = false
		-- Checkerboard walls: alternating blocks, 24 studs each side.
		local blocks = math.max(1, math.floor(span / 24))
		local bl = span / blocks
		for b = 0, blocks - 1 do
			local z = home - zone.localLo - (b + 0.5) * bl
			local col = if (b + zone.index) % 2 == 0 then look[2] else look[3]
			for _, sx in { -1, 1 } do
				cpart(f, ("Wall%d_%d"):format(b, sx), Vector3.new(2, 14, bl), CFrame.new(sx * (halfW + 1), 7, z), col, look[4])
				scenery(cpart(f, ("Rim%d_%d"):format(b, sx), Vector3.new(6, 0.6, bl), CFrame.new(sx * (halfW + 5), 14.3, z), look[2], look[4]))
			end
		end
		-- Gate with theme and wall names at the zone start.
		local zStart = home - zone.localLo
		local posts = {}
		for _, sx in { -1, 1 } do
			table.insert(posts, scenery(cpart(f, "Post" .. sx, Vector3.new(2, 20, 2), CFrame.new(sx * (halfW + 1), 10, zStart), zone.color, Enum.Material.Neon)))
		end
		local beam = scenery(cpart(f, "Gate", Vector3.new(W.AlleyWidth + 6, 5, 2), CFrame.new(0, 19, zStart), zone.color:Lerp(Color3.new(0, 0, 0), 0.4)))
		if zone.index == 1 and signTemplate(SIGNAGE.GateModelId) then
			beam.Size = SIGNAGE.SignGateSize
			beam.CFrame += Vector3.new(0, SIGNAGE.SignGateRaise, 0)
			if dressSign(beam, SIGNAGE.GateModelId, SIGNAGE.SignGateHeight, SIGNAGE.SignGateDrop) then
				hideSupports(posts)
				-- The totems overhang the chase lane, so their pillars never collide.
				signPillars(f, beam, SIGNAGE.SignGateLegShare, SIGNAGE.SignGatePillarSize, false)
			end
		end
		surfaceText(beam, Enum.NormalId.Front, ("%s  |  %s"):format(zone.theme, zone.wall), nil)
		surfaceText(beam, Enum.NormalId.Back, ("%s  |  %s"):format(zone.theme, zone.wall), "B")
		-- Six bounded, static props per zone, outside the chase walls and never queryable.
		local props = Instance.new("Folder")
		props.Name = "Scenery"
		props.Parent = f
		for n = 1, 3 do
			local z = home - zone.localLo - span * (n / 4)
			for _, sx in { -1, 1 } do
				local x = sx * (halfW + 18)
				local kind = look[5]
				local name = ("Prop%d_%d"):format(n, sx)
				if kind == "Tree" or kind == "Candy" or kind == "Cloud" then
					local stem = scenery(cpart(props, name .. "Stem", Vector3.new(2, 9, 2), CFrame.new(x, 5.5, z), if kind == "Tree" then Color3.fromRGB(115, 78, 51) else look[2], Enum.Material.Wood))
					if kind == "Cloud" then stem.Transparency = 1 end
					scenery(cpart(props, name .. kind, Vector3.new(9, 9, 9), CFrame.new(x, 12, z), look[2], if kind == "Tree" then Enum.Material.Grass else Enum.Material.SmoothPlastic, Enum.PartType.Ball))
				elseif kind == "Lava" then
					scenery(cpart(props, name .. "Basalt", Vector3.new(9, 8, 9), CFrame.new(x, 5, z), look[3], Enum.Material.Basalt))
					scenery(cpart(props, name .. "Lava", Vector3.new(7, 0.3, 7), CFrame.new(x, 9.1, z), Color3.fromRGB(255, 107, 32), Enum.Material.Neon))
				elseif kind == "Pillar" then
					scenery(cpart(props, name .. "Pillar", Vector3.new(5, 14, 5), CFrame.new(x, 8, z), look[2], look[4]))
					scenery(cpart(props, name .. "Cap", Vector3.new(7, 1, 7), CFrame.new(x, 15.5, z), look[3], look[4]))
				elseif kind == "Ice" then
					-- Ice shards stand on the ground, tall enough to show above the walls, rather than floating.
					scenery(cpart(props, name .. kind, Vector3.new(4, 23, 4), CFrame.new(x, 12.5, z) * CFrame.Angles(0, math.rad(n * 35), math.rad(12 * sx)), Color3.fromRGB(183, 237, 255), Enum.Material.Ice))
				else
					local c = if kind == "Star" then Color3.fromRGB(255, 240, 154) else zone.color
					local shape = if kind == "Star" then Enum.PartType.Ball else Enum.PartType.Block
					scenery(cpart(props, name .. kind, Vector3.new(4, 14, 4), CFrame.new(x, 8, z) * CFrame.Angles(0, math.rad(n * 35), math.rad(12 * sx)), c, Enum.Material.Neon, shape))
				end
			end
		end
		-- Raise the scenery above the fourteen-stud alley walls so runners can see it (the grounded ice is tall instead).
		if look[5] ~= "Ice" then
			for _, prop in props:GetChildren() do
				(prop :: BasePart).CFrame += Vector3.new(0, 9, 0)
			end
		end
		ZoneAssetParts.build(f, zone.theme, halfW, zMid, span)
		-- Distant goal: one tall translucent beacon per zone, visible from the launch pad.
		local beacon = scenery(cpart(f, "Beacon", Vector3.new(10, 220, 10), CFrame.new((if zone.index % 2 == 0 then 1 else -1) * 90, 110, zMid), zone.color, Enum.Material.Neon))
		beacon.Transparency = 0.55
	end
	local endGate = scenery(cpart(zonesF, "InfinityGate", Vector3.new(60, 80, 4), CFrame.new(0, 40, home - W.AlleyLength - 24), Color3.fromRGB(255, 255, 255), Enum.Material.Neon))
	endGate.Transparency = 0.5
	surfaceText(endGate, Enum.NormalId.Front, "INFINITY", nil, Color3.fromRGB(60, 20, 120))
end

function WorldBuilder.buildSky()
	Lighting.ClockTime = 17.5
	Lighting.Brightness = 3
	Lighting.Ambient = Color3.fromRGB(150, 139, 180)
	Lighting.OutdoorAmbient = Color3.fromRGB(175, 170, 205)
	Lighting.ColorShift_Top = Color3.fromRGB(220, 200, 255)
	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.StarCount = 3000
	sky.Parent = Lighting
	-- Static distant stars remain visible against a bright sky, without particles or animation.
	local stars = folder("WorldStars")
	for i = 1, 24 do
		local x = if i % 2 == 0 then 125 else -125
		local z = Config.World.SafeLineZ - (i - 1) * Config.World.AlleyLength / 24
		local star = scenery(cpart(stars, "Star" .. i, Vector3.new(2, 2, 2), CFrame.new(x, 150 + (i % 3) * 16, z), Color3.fromRGB(255, 245, 209), Enum.Material.Neon, Enum.PartType.Ball))
		star.Transparency = 0.1
	end
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.25
		a.Haze = 1.2
		a.Color = Color3.fromRGB(212, 200, 255)
		a.Parent = Lighting
	end
	local terrain = workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local c = Instance.new("Clouds")
		c.Cover = 0.55
		c.Density = 0.6
		c.Parent = terrain
	end
end

-- Lobby plaza with the giant spit fountain; the stations stand on a ring inside it.
local STATIONS = {
	{ name = "Index", screen = true, color = Color3.fromRGB(255, 200, 80) }, { name = "Store", color = Color3.fromRGB(80, 220, 120) },
	{ name = "Rebirth", screen = true, color = Color3.fromRGB(255, 120, 200) }, { name = "Trade", color = Color3.fromRGB(100, 180, 255) },
	{ name = "Mutation", screen = true, color = Color3.fromRGB(180, 255, 80) }, { name = "Fusion", screen = true, color = Color3.fromRGB(255, 130, 60) },
	{ name = "Mailbox", color = Color3.fromRGB(240, 240, 240) }, { name = "Events", color = Color3.fromRGB(255, 90, 90) },
	{ name = "Passes", color = Color3.fromRGB(200, 120, 255) }, { name = "Rankings", color = Color3.fromRGB(255, 220, 60) },
	{ name = "VIP", color = Color3.fromRGB(255, 205, 60) }, { name = "Tutorial", screen = true, color = Color3.fromRGB(120, 255, 220) },
}
WorldBuilder.StationNames = STATIONS

WorldBuilder.GameTitle = "Spit a Brainrot"

-- Writes the game title on both faces; reuses existing labels, so an older plaza gets the current title too.
local function titleSign(sign: Part)
	surfaceText(sign, Enum.NormalId.Front, WorldBuilder.GameTitle, nil, Color3.fromRGB(150, 255, 120))
	surfaceText(sign, Enum.NormalId.Back, WorldBuilder.GameTitle, "B", Color3.fromRGB(150, 255, 120))
end

function WorldBuilder.buildPlaza(lobby: Folder)
	local W = Config.World
	local c = W.PlazaCenter
	local existing = lobby:FindFirstChild("Plaza")
	if existing then
		local sign = existing:FindFirstChild("FountainSign")
		if sign and sign:IsA("Part") then
			titleSign(sign)
		end
		return
	end
	local plaza = Instance.new("Model")
	plaza.Name = "Plaza"
	plaza.Parent = lobby
	local floor = cpart(plaza, "Floor", Vector3.new(2, W.PlazaRadius * 2, W.PlazaRadius * 2), CFrame.new(c.X, 0, c.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(210, 210, 225), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	floor.TopSurface = Enum.SurfaceType.Smooth
	-- Walkway from the launch lobby to the plaza.
	cpart(plaza, "Walkway", Vector3.new(24, 2, c.Z - W.PlazaRadius - 70 + 2), CFrame.new(0, 0, (70 + c.Z - W.PlazaRadius) / 2), Color3.fromRGB(190, 190, 200))
	-- Fountain: basin, rising spit column, blob, particles.
	cpart(plaza, "Basin", Vector3.new(3, 30, 30), CFrame.new(c.X, 2, c.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 150, 170), Enum.Material.Concrete, Enum.PartType.Cylinder)
	local water = cpart(plaza, "SpitPool", Vector3.new(0.6, 26, 26), CFrame.new(c.X, 3.4, c.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 220, 90), Enum.Material.Neon, Enum.PartType.Cylinder)
	water.Transparency = 0.25
	scenery(cpart(plaza, "Column", Vector3.new(26, 6, 6), CFrame.new(c.X, 16, c.Z) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(140, 235, 110), Enum.Material.Neon, Enum.PartType.Cylinder))
	local blob = scenery(cpart(plaza, "SpitBlob", Vector3.new(16, 16, 16), CFrame.new(c.X, 34, c.Z), Color3.fromRGB(150, 245, 120), Enum.Material.Neon, Enum.PartType.Ball))
	blob.Transparency = 0.15
	if not blob:FindFirstChildOfClass("ParticleEmitter") then
		local e = Instance.new("ParticleEmitter")
		e.Rate = 25
		e.Lifetime = NumberRange.new(1.5, 2.5)
		e.Speed = NumberRange.new(10, 18)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Acceleration = Vector3.new(0, -30, 0)
		e.Color = ColorSequence.new(Color3.fromRGB(150, 255, 120))
		e.Size = NumberSequence.new(1.5, 0.2)
		e.Parent = blob
	end
	local sign = scenery(cpart(plaza, "FountainSign", Vector3.new(28, 6, 1), CFrame.new(c.X, 50, c.Z), Color3.fromRGB(30, 30, 50)))
	titleSign(sign)
	-- Station pads on the ring, each with an "Open" prompt (ProgressionService sends ShopOpen with the station name).
	-- ASK-54: the stations without a screen of their own (Store, Trade, Mailbox, Events, Passes, Rankings, VIP) had no
	-- prompt at all; they now open the existing panel for their feature (Store, Social tabs, Events).
	local stations = Instance.new("Folder")
	stations.Name = "Stations"
	stations.Parent = lobby
	for i, st in STATIONS do
		local a = math.rad((i - 1) * 360 / #STATIONS)
		local pos = Vector3.new(c.X + math.sin(a) * 46, 1.4, c.Z - math.cos(a) * 46)
		local pad = cpart(stations, st.name, Vector3.new(0.6, 10, 10), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)), st.color, Enum.Material.Neon, Enum.PartType.Cylinder)
		pad.Transparency = 0.2
		pad.CanCollide = false
		pad:SetAttribute("Station", st.name)
		prompt(pad, "Open", st.name, { Kind = "Station", Station = st.name })
		local tag = scenery(cpart(stations, st.name .. "_Tag", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 6, 0)), st.color, Enum.Material.Neon, Enum.PartType.Ball))
		tag.Transparency = 0.4
		billboard(tag, st.name:upper(), 2.5, 200)
		if st.name == "Rankings" then
			WorldBuilder.buildRankingsBoard(lobby, a)
		end
	end
end

-- The plaza Rankings board (ASK-54, Config.RankingsBoard): an opaque panel behind the Rankings station facing the
-- fountain, with a SurfaceGui holding a title and a scrolling list of one row per rank. SocialService writes the
-- text; the client (RankingsBoard) only scrolls it.
function WorldBuilder.buildRankingsBoard(lobby: Instance, angle: number): Part
	local R = Config.RankingsBoard
	local c = Config.World.PlazaCenter
	local base = Vector3.new(c.X + math.sin(angle) * R.RankBoardRadius, 1 + R.RankBoardLift + R.RankBoardHeight / 2, c.Z - math.cos(angle) * R.RankBoardRadius)
	local board = scenery(cpart(lobby, "RankingsBoard", Vector3.new(R.RankBoardWidth, R.RankBoardHeight, 1), CFrame.lookAt(base, Vector3.new(c.X, base.Y, c.Z)), Color3.fromRGB(28, 24, 48)))
	for _, side in { -1, 1 } do
		local post = board.CFrame * CFrame.new(side * (R.RankBoardWidth / 2 - 1), -(R.RankBoardHeight + R.RankBoardLift) / 2, 0.6)
		scenery(cpart(board, "Post" .. side, Vector3.new(1, R.RankBoardLift, 1), post, Color3.fromRGB(105, 64, 38), Enum.Material.Wood))
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = R.RankBoardPixelsPerStud
	gui.LightInfluence = 0
	gui.Parent = board
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(1, 0, 0, R.RankBoardTitlePx)
	title.BackgroundColor3 = Color3.fromRGB(255, 220, 60)
	title.TextColor3 = Color3.fromRGB(28, 24, 48)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.Text = "TOP 100"
	title.Parent = gui
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(0, R.RankBoardTitlePx)
	list.Size = UDim2.new(1, 0, 1, -R.RankBoardTitlePx)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 8
	list.CanvasSize = UDim2.fromOffset(0, Config.Social.BoardTop * R.RankBoardRowPx)
	list.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	for i = 1, Config.Social.BoardTop do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. i
		row.LayoutOrder = i
		row.Size = UDim2.new(1, -12, 0, R.RankBoardRowPx)
		row.BackgroundTransparency = if i % 2 == 0 then 1 else 0.85
		row.BackgroundColor3 = Color3.new(1, 1, 1)
		row.TextColor3 = if i <= 3 then Color3.fromRGB(255, 220, 60) else Color3.new(1, 1, 1)
		row.Font = Enum.Font.GothamBold
		row.TextSize = 30
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = ""
		row.Parent = list
	end
	return board
end

local function baseFrame(slot: number): CFrame
	local c, a = WorldData.baseCenter(slot)
	local toward = Vector3.new(-math.sin(a), 0, math.cos(a)) -- toward the plaza
	return CFrame.lookAt(c, c + toward)
end

function WorldBuilder.baseModel(slot: number): Model?
	local b = workspace:FindFirstChild("Bases")
	return b and b:FindFirstChild("Base" .. slot) :: Model?
end

function WorldBuilder.padPart(slot: number, index: number): Part?
	local m = WorldBuilder.baseModel(slot)
	local pads = m and m:FindFirstChild("Pads")
	return pads and pads:FindFirstChild("Pad_" .. index) :: Part?
end

-- Level at which pad `index` becomes available.
function WorldBuilder.padLevel(index: number): number
	for level, n in Config.Economy.Slots do
		if index <= n then
			return level
		end
	end
	return #Config.Economy.Slots
end

-- Station chests (Config.StationChests): Creator Store models cleaned into assets/station-chests and embedded as
-- ReplicatedStorage.Assets.StationChests.<id>.<Theme>.<Chest>. The runtime allowlist repeats the cleaner's.
local CHESTS = Config.StationChests
local CHEST_CLASSES = { Model = true, Folder = true, Part = true, UnionOperation = true, Attachment = true, Weld = true }

local function chestSource(name: string): Model?
	local spec = CHESTS.Stations[name]
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("StationChests")
	local pack = library and library:FindFirstChild(CHESTS.Source)
	local theme = spec and pack and pack:FindFirstChild(spec.Theme)
	local source = theme and theme:FindFirstChild(spec.Chest)
	return if source and source:IsA("Model") then source else nil
end

-- Puts the station's chest on the floor at `ground`, front toward the pads, and makes the named part an invisible
-- collider around it (name, prompt and label stay on the part). Returns the label's height above the part's centre,
-- clear of the open lid, or nil (the box stays as it was) when the chest is missing.
local function dressStation(p: Part, name: string, ground: CFrame): number?
	local source = chestSource(name)
	local base = source and source:FindFirstChild("Base")
	local hinge = base and base:FindFirstChild("LidHinge")
	if not (source and hinge and hinge:IsA("Weld") and source:FindFirstChild("Lid")) then
		warn("WorldBuilder: missing station chest for " .. name)
		return nil
	end
	local k = CHESTS.Width / source:GetExtentsSize().X
	local function scaled(cf: CFrame): CFrame
		return CFrame.new(cf.Position * k) * cf.Rotation
	end
	local chest = source:Clone()
	for _, item in chest:GetDescendants() do
		-- The weld only carries the hinge (attributes below); both halves are anchored and the client moves the lid.
		if not CHEST_CLASSES[item.ClassName] or item:IsA("Weld") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		end
	end
	chest.Name = "Visual"
	chest:ScaleTo(k)
	-- The source's front is -Z; turned half a turn it faces the pads (+Z of the base frame).
	chest:PivotTo(ground * CFrame.Angles(0, math.pi, 0))
	chest:SetAttribute("Station", name)
	chest:SetAttribute("Scale", k)
	chest:SetAttribute("HingeC0", scaled(hinge.C0))
	chest:SetAttribute("HingeC1", scaled(hinge.C1))
	chest.Parent = p
	local box, size = chest:GetBoundingBox()
	p.Size = size
	p.CFrame = box * CFrame.Angles(0, math.pi, 0) -- same box, the base frame's facing
	p.Transparency = 1
	p.CastShadow = false
	-- The open lid (hinge turned by OpenAngle) reaches higher than the closed chest; the label sits above both.
	local lid = chest:FindFirstChild("Lid") :: BasePart
	local open = (chest:FindFirstChild("Base") :: BasePart).CFrame * scaled(hinge.C0) * CFrame.Angles(math.rad(CHESTS.OpenAngle), 0, 0) * scaled(hinge.C1):Inverse()
	local reach = math.abs(open.RightVector.Y) * lid.Size.X + math.abs(open.UpVector.Y) * lid.Size.Y + math.abs(open.LookVector.Y) * lid.Size.Z
	local top = math.max(box.Position.Y + size.Y / 2, open.Position.Y + reach / 2)
	return top + CHESTS.LabelGap - p.Position.Y
end

-- Training stations (ASK-47): one treadmill and one spit platform per base on a slab behind the back fence. Each is
-- a Model "Treadmill" / "SpitPlatform" under the base's "Training" folder holding an invisible, non-colliding,
-- non-queryable Hitbox (the server's standing check and the label; no prompt, tiers are sold at the lobby shops), the Visual (the cleaned
-- source for the tier's Look; everything inert) and, for walking on, the treadmill's belt or the platform's Deck.
-- Attributes Track, Slot, Tier, Look and Grade tell the client which effects to draw.
local TRAIN = Config.Training
local TRAIN_CLASSES = { Model = true, Folder = true, Part = true, MeshPart = true }
local TRAIN_NAMES = { Treadmill = "TREADMILL", SpitPlatform = "SPIT PLATFORM" }

local function trainingSource(track: string, look: number): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("Training")
	local id = if track == "Treadmill" then Config.Treadmill.Source else Config.SpitPlatform.Source
	local pack = library and library:FindFirstChild(id)
	local m = pack and pack:FindFirstChild(if track == "Treadmill" then "Treadmill" .. look else "SpitPlatform", true)
	return if m and m:IsA("Model") then m else nil
end

-- Puts a model's bounding box on `ground` (the footprint centre on the floor, already turned).
local function placeOnGround(v: Model, ground: CFrame)
	local box, size = v:GetBoundingBox()
	local rel = v:GetPivot():ToObjectSpace(box)
	v:PivotTo(ground * CFrame.new(0, size.Y / 2, 0) * rel:Inverse())
end

local function rowFor(track: string, tier: number): any
	local rows = if track == "Treadmill" then Config.Treadmill.Tiers else Config.SpitPlatform.Tiers
	return rows[math.clamp(math.floor(tier), 1, #rows)]
end

local function trainLabel(track: string, tier: number): string
	return ("%s  T%d"):format(TRAIN_NAMES[track], tier)
end

-- The treadmill's floating sign (ASK-51, Config.Training.Sign): a bolt in the look's IconColor beside "X{n} SPEED"
-- over "Requirement: N" (TrainingMath.signText). Sized in studs; rewritten on every tier change.
local function signLabel(gui: BillboardGui, name: string, position: UDim2, size: UDim2, colour: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Position, l.Size = position, size
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = colour
	l.TextStrokeTransparency = 0
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = gui
	return l
end

local function treadmillSign(hitbox: Part, row: any)
	local S = TRAIN.Sign
	local gui = hitbox:FindFirstChild("TreadmillSign") :: BillboardGui?
	if not gui then
		local g = Instance.new("BillboardGui")
		g.Name = "TreadmillSign"
		g.Size = UDim2.fromScale(S.Width, S.Height)
		g.StudsOffset = Vector3.new(0, TRAIN.HitboxHeight / 2 + S.Lift, 0)
		g.MaxDistance = S.MaxDistance
		g.LightInfluence = 0
		g.AlwaysOnTop = false
		signLabel(g, "Bolt", UDim2.fromScale(0, 0), UDim2.fromScale(0.26, 1), Color3.new(1, 1, 1)).TextXAlignment = Enum.TextXAlignment.Center
		signLabel(g, "Speed", UDim2.fromScale(0.27, 0.02), UDim2.fromScale(0.73, 0.58), Color3.new(1, 1, 1))
		signLabel(g, "Requirement", UDim2.fromScale(0.27, 0.6), UDim2.fromScale(0.73, 0.36), Color3.fromRGB(235, 235, 245))
		g.Parent = hitbox
		gui = g
	end
	local sign = gui :: BillboardGui
	local speed, requirement = TrainingMath.signText(row.Tier)
	local bolt = sign:FindFirstChild("Bolt") :: TextLabel
	bolt.Text = S.Bolt
	bolt.TextColor3 = TRAIN.Looks[row.Look].IconColor
	local speedLabel = sign:FindFirstChild("Speed") :: TextLabel
	speedLabel.Text = speed
	local requirementLabel = sign:FindFirstChild("Requirement") :: TextLabel
	requirementLabel.Text = requirement
end

-- Repaints a treadmill Visual in its look (ASK-51): the source's lightest frame colour (posts and crossbar) takes
-- Frame and the other frame parts (rails, base, console) Trim. The belt, the screens and hidden parts keep theirs.
local function paintTreadmill(v: Model, look: any)
	local parts: { BasePart } = {}
	local top = -1
	for _, d in v:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and d.Name ~= "Conveyor" and d.Name ~= "Screen" then
			table.insert(parts, d)
			top = math.max(top, d.Color.R + d.Color.G + d.Color.B)
		end
	end
	for _, p in parts do
		p.Color = if p.Color.R + p.Color.G + p.Color.B >= top - 1e-3 then look.Frame else look.Trim
		p.Material = look.Material
	end
end

-- The decorated base pad under a look's treadmill (look 4): a plate inside a rim with a stud on each corner, all inert,
-- sized from the placed Visual's footprint on `ground`. It lives in the Visual, so a look change removes it.
local function treadmillPad(v: Model, ground: CFrame, spec: any)
	local box, size = v:GetBoundingBox()
	local r = ground:ToObjectSpace(box)
	local function extent(axis: Vector3): number
		return math.abs(r.RightVector:Dot(axis)) * size.X + math.abs(r.UpVector:Dot(axis)) * size.Y + math.abs(r.LookVector:Dot(axis)) * size.Z
	end
	local w, d = extent(Vector3.xAxis) + 2 * spec.Margin, extent(Vector3.zAxis) + 2 * spec.Margin
	local centre = ground * CFrame.new(r.Position.X, 0, r.Position.Z)
	local pad = Instance.new("Model")
	pad.Name = "Pad"
	local function piece(name: string, s: Vector3, cf: CFrame, colour: Color3, material: Enum.Material, shape: Enum.PartType?)
		scenery(cpart(pad, name, s, cf, colour, material, shape))
	end
	local h, rim = spec.Height, spec.Rim
	piece("Plate", Vector3.new(w - 2 * rim, h * 0.8, d - 2 * rim), centre * CFrame.new(0, h * 0.4, 0), spec.Plate, Enum.Material.Fabric)
	for i, side in { -1, 1 } do
		piece("RimX" .. i, Vector3.new(w, h, rim), centre * CFrame.new(0, h / 2, side * (d - rim) / 2), spec.RimColor, Enum.Material.Foil)
		piece("RimZ" .. i, Vector3.new(rim, h, d - 2 * rim), centre * CFrame.new(side * (w - rim) / 2, h / 2, 0), spec.RimColor, Enum.Material.Foil)
	end
	local n = 0
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			n += 1
			local at = centre * CFrame.new(sx * (w - rim) / 2, (h + 0.3) / 2, sz * (d - rim) / 2) * CFrame.Angles(0, 0, math.pi / 2)
			piece("Stud" .. n, Vector3.new(h + 0.3, spec.Stud, spec.Stud), at, spec.RimColor, Enum.Material.Foil, Enum.PartType.Cylinder)
		end
	end
	pad.Parent = v
end

-- (Re)builds the station's Visual for `tier` and moves the hitbox and walkable surface onto it.
local function dressTraining(station: Model, track: string, tier: number)
	local row = rowFor(track, tier)
	local ground = station:GetAttribute("Ground") :: CFrame
	local hitbox = station:FindFirstChild("Hitbox") :: Part
	station:SetAttribute("Tier", row.Tier)
	station:SetAttribute("Grade", row.Grade)
	if track == "Treadmill" then
		treadmillSign(hitbox, row)
	else
		billboard(hitbox, trainLabel(track, row.Tier), TRAIN.HitboxHeight / 2 + 1.5, 200)
	end
	if station:GetAttribute("Look") == row.Look and station:FindFirstChild("Visual") then
		return
	end
	station:SetAttribute("Look", row.Look)
	local old = station:FindFirstChild("Visual")
	if old then
		old:Destroy()
	end
	local source = trainingSource(track, row.Look)
	if not source then
		warn("WorldBuilder: missing training model for " .. track)
		return
	end
	local v = source:Clone()
	for _, item in v:GetDescendants() do
		if not TRAIN_CLASSES[item.ClassName] then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		end
	end
	v.Name = "Visual"
	if track == "Treadmill" then
		-- The belt runs along the source's X with the console screen at one end: turn the screen to the far end (+Z).
		local screen = v:FindFirstChild("Screen")
		local sx = if screen and screen:IsA("Model") then v:GetPivot():PointToObjectSpace(screen:GetPivot().Position).X else 1
		placeOnGround(v, ground * CFrame.Angles(0, if sx > 0 then -math.pi / 2 else math.pi / 2, 0))
		local look = TRAIN.Looks[row.Look]
		paintTreadmill(v, look)
		if look.Pad then
			treadmillPad(v, ground, look.Pad)
		end
		local belt = v:FindFirstChild("Conveyor") :: BasePart?
		if belt then
			belt.CanCollide = true -- the one walkable part
			hitbox.Size = Vector3.new(belt.Size.X, TRAIN.HitboxHeight, belt.Size.Z)
			hitbox.CFrame = belt.CFrame * CFrame.new(0, belt.Size.Y / 2 + TRAIN.HitboxHeight / 2, 0)
		end
	else
		v:ScaleTo(TRAIN.PlatformLength / v:GetExtentsSize().Z)
		placeOnGround(v, ground * CFrame.Angles(0, math.rad(TRAIN.PlatformYaw), 0))
		local box, size = v:GetBoundingBox()
		-- The mesh's target board is its far (+Z) end; the cosmetic shot aims there.
		local target = station:FindFirstChild("SpitTarget") :: BasePart?
		if target then
			local c = ground:PointToObjectSpace(box.Position)
			local shot = Config.TrainingShot
			target.Position = ground:PointToWorldSpace(Vector3.new(c.X, c.Y + size.Y * (shot.ShotTargetHeightShare - 0.5), c.Z + size.Z / 2 - shot.ShotTargetInset))
		end
		local deck = station:FindFirstChild("Deck") :: Part
		deck.Size = Vector3.new(size.X * 0.8, 0.4, size.Z)
		deck.CFrame = ground * CFrame.new(0, TRAIN.PlatformDeck - 0.2, 0)
		hitbox.Size = Vector3.new(size.X, TRAIN.HitboxHeight, size.Z)
		hitbox.CFrame = ground * CFrame.new(0, TRAIN.PlatformDeck + TRAIN.HitboxHeight / 2, 0)
	end
	v.Parent = station
end

local function buildTraining(model: Model, slot: number, at: (number, number, number) -> CFrame, width: number, back: number)
	local holder = model:FindFirstChild("Training") or Instance.new("Folder")
	holder.Name = "Training"
	holder.Parent = model
	-- The slab continues the base floor (top y 1) past the back fence; the decorative rail stays walk-through.
	cpart(model, "TrainingSlab", Vector3.new(width, 2, TRAIN.SlabDepth), at(0, 0, back - 1 + TRAIN.SlabDepth / 2), Color3.fromRGB(200, 200, 215))
	for _, track in { "Treadmill", "SpitPlatform" } do
		if holder:FindFirstChild(track) then
			continue
		end
		local length = if track == "Treadmill" then TRAIN.TreadmillLength else TRAIN.PlatformLength
		local x = if track == "Treadmill" then TRAIN.TreadmillX else TRAIN.PlatformX
		local station = Instance.new("Model")
		station.Name = track
		station:SetAttribute("Track", track)
		station:SetAttribute("Slot", slot)
		station:SetAttribute("Ground", at(x, 1, back + TRAIN.BackGap + length / 2))
		station.Parent = holder
		local hitbox = scenery(cpart(station, "Hitbox", Vector3.new(4, TRAIN.HitboxHeight, length), at(x, 1 + TRAIN.HitboxHeight / 2, back + TRAIN.BackGap + length / 2), Color3.new(1, 1, 1)))
		hitbox.Transparency = 1
		if track == "SpitPlatform" then
			local deck = cpart(station, "Deck", Vector3.new(4, 0.4, length), at(x, 1, back + TRAIN.BackGap + length / 2), Color3.new(1, 1, 1))
			-- Invisible aim point for the cosmetic shot; dressTraining moves it onto the mesh's target board.
			local target = scenery(cpart(station, "SpitTarget", Vector3.one, at(x, 1 + TRAIN.HitboxHeight / 2, back + TRAIN.BackGap + length - 1), Color3.new(1, 1, 1)))
			target.Transparency = 1
			deck.Transparency = 1
			deck.CanQuery, deck.CanTouch, deck.CastShadow = false, false, false
		end
		dressTraining(station, track, 1)
	end
end

-- The station model for a base slot ("Treadmill" or "SpitPlatform"), or nil.
function WorldBuilder.trainingStation(slot: number, track: string): Model?
	local m = WorldBuilder.baseModel(slot)
	local holder = m and m:FindFirstChild("Training")
	local st = holder and holder:FindFirstChild(track)
	return if st and st:IsA("Model") then st else nil
end

-- Quantum recolours the treadmill's own Visual and adds rails on the belt; the walkable belt and Hitbox stay as they were.
local QuantumVisual = require(Shared:WaitForChild("QuantumVisual"))
local function quantumLook(st: Model, enabled: boolean)
	local old = st:FindFirstChild("QuantumVisual")
	if old then old:Destroy() end
	local visual = st:FindFirstChild("Visual")
	if visual then
		if enabled then QuantumVisual.paint(visual) else QuantumVisual.restore(visual) end
	end
	st:SetAttribute("Quantum", enabled)
	local hit = st:FindFirstChild("Hitbox") :: BasePart
	local tag = hit:FindFirstChild("QuantumNameplate")
	if tag then tag:Destroy() end
	if not enabled then return end
	local belt = visual and visual:FindFirstChild("Conveyor")
	if belt and belt:IsA("BasePart") then
		local rails = Instance.new("Model")
		rails.Name = "QuantumVisual"
		QuantumVisual.rails(rails, belt)
		rails.Parent = st
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "QuantumNameplate"
	gui.Size = UDim2.fromOffset(260, 50)
	gui.StudsOffset = Vector3.new(0, 6, 0)
	gui.MaxDistance = 100
	gui.Parent = hit
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 0.2
	text.BackgroundColor3 = Color3.fromRGB(22, 18, 48)
	text.TextColor3 = Color3.fromRGB(130, 235, 255)
	local gain = 2
	for _, p in Config.Products do
		if p.Effect == "quantum" then gain = p.Value end
	end
	text.Text = ("QUANTUM TREADMILL\nPERMANENT · %dx LEVEL GAIN"):format(gain)
	text.Font = Enum.Font.GothamBold
	text.TextSize = 16
	text.Parent = gui
end

-- Shows `tier`'s look and label on a base's station (the owner's tier; 1 for an empty base).
function WorldBuilder.setTrainingTier(slot: number, track: string, tier: number, quantum: boolean?)
	local st = WorldBuilder.trainingStation(slot, track)
	if st then
		dressTraining(st, track, tier)
		if track == "Treadmill" then quantumLook(st, quantum == true) end
	end
end

function WorldBuilder.buildBase(bases: Folder, slot: number)
	if bases:FindFirstChild("Base" .. slot) then
		return
	end
	local maxSlots = Config.Economy.Slots[#Config.Economy.Slots]
	local frame = baseFrame(slot)
	local model = Instance.new("Model")
	model.Name = "Base" .. slot
	model:SetAttribute("Slot", slot)
	model.Parent = bases
	local function at(x: number, y: number, z: number): CFrame
		return frame * CFrame.new(x, y, z)
	end
	local cols = Config.World.PadColumns
	local width = cols * Config.World.PadSpacing + 10
	local rows = WorldData.baseRows(maxSlots)
	local z0 = WorldData.padLocal(1, maxSlots).Z - 17.5 -- front edge (toward the plaza)
	local z1 = WorldData.padLocal(maxSlots, maxSlots).Z + 6
	-- Decorated floor: a base slab plus one coloured band per pad row; the colour steps with the
	-- base level that unlocks the row, so expansion reads on the floor.
	-- The entrance apron is always there; every pad row has its own floor tile and colour band, which
	-- EconomyService reveals as the base level unlocks the row (expandable decorated floor).
	local rowZ = function(row: number): number
		return WorldData.padLocal(row * cols + 1, maxSlots).Z
	end
	local apronEnd = rowZ(0) - Config.World.PadSpacing / 2
	cpart(model, "Floor", Vector3.new(width, 2, apronEnd - z0), at(0, 0, (z0 + apronEnd) / 2), Color3.fromRGB(200, 200, 215))
	for row = 0, rows - 1 do
		local last = row == rows - 1
		local depth = Config.World.PadSpacing + (if last then z1 - (rowZ(row) + Config.World.PadSpacing / 2) else 0)
		local tile = cpart(model, "Floor_Row" .. row, Vector3.new(width, 2, depth), at(0, 0, rowZ(row) - Config.World.PadSpacing / 2 + depth / 2), Color3.fromRGB(200, 200, 215))
		tile:SetAttribute("Row", row)
		tile:SetAttribute("Level", WorldBuilder.padLevel(row * cols + 1))
		local band = cpart(model, "Band" .. row, Vector3.new(width - 4, 0.15, Config.World.PadSpacing - 0.5), at(0, 1.05, rowZ(row)), Color3.fromHSV((WorldBuilder.padLevel(row * cols + 1) - 1) / 8, 0.35, 0.95))
		band.CanCollide = false
		band:SetAttribute("Row", row)
		band:SetAttribute("Level", WorldBuilder.padLevel(row * cols + 1))
		-- Decoration on the band that appears with the row: a lamp at each end.
		for _, sx in { -1, 1 } do
			local lamp = scenery(cpart(model, ("Lamp%d_%d"):format(row, sx), Vector3.new(0.8, 3, 0.8), at(sx * (width / 2 - 1), 3, rowZ(row)), Color3.fromHSV((WorldBuilder.padLevel(row * cols + 1) - 1) / 8, 0.6, 1), Enum.Material.Neon))
			lamp:SetAttribute("Row", row)
		end
	end
	-- Decorative fence surrounds the camp; the front has a wide entrance. Every piece
	-- is non-colliding, non-touching and non-queryable, including its posts and rails.
	local fence = Instance.new("Folder")
	fence.Name = "DecorativeFence"
	fence.Parent = model
	local fenceColor = Color3.fromRGB(231, 210, 173)
	local half = width / 2 + 1
	local front, back = z0 - 1, z1 + 1
	local function rail(name: string, x: number, z: number, w: number, depth: number)
		for _, y in { 2.3, 4.2 } do
			scenery(cpart(fence, name .. y, Vector3.new(w, 0.6, depth), at(x, y, z), fenceColor, Enum.Material.Wood))
		end
	end
	local length = back - front
	for _, sx in { -1, 1 } do
		rail("Side" .. sx, sx * half, (front + back) / 2, 0.6, length)
		rail("Front" .. sx, sx * (half + 10) / 2, front, half - 10, 0.6)
		for n = 0, 4 do
			scenery(cpart(fence, ("SidePost%d_%d"):format(sx, n), Vector3.new(1, 5, 1), at(sx * half, 3, front + length * n / 4), fenceColor, Enum.Material.Wood))
		end
		scenery(cpart(fence, "EntrancePost" .. sx, Vector3.new(1, 5, 1), at(sx * 10, 3, front), fenceColor, Enum.Material.Wood))
	end
	rail("Back", 0, back, width + 2, 0.6)
	buildTraining(model, slot, at, width, back)
	-- Path from the plaza ring to the base entrance.
	local entranceZ = WorldData.padLocal(1, maxSlots).Z - 20
	local pos, _ = WorldData.baseCenter(slot)
	local plaza = Config.World.PlazaCenter
	local dir = (Vector3.new(plaza.X, 0, plaza.Z) - pos).Unit
	local entrance = (frame * CFrame.new(0, 0, entranceZ)).Position
	local pathLen = (Vector3.new(plaza.X, 0, plaza.Z) - entrance).Magnitude - Config.World.PlazaRadius + 4
	local pathMid = entrance + dir * (pathLen / 2)
	cpart(model, "Path", Vector3.new(20, 2, pathLen), CFrame.lookAt(Vector3.new(pathMid.X, 0, pathMid.Z), Vector3.new(pathMid.X, 0, pathMid.Z) + dir), Color3.fromRGB(190, 190, 205))
	-- Pads: all 64 exist; the ones above the current base level are dark until bought.
	local pads = Instance.new("Folder")
	pads.Name = "Pads"
	pads.Parent = model
	for i = 1, maxSlots do
		local lp = WorldData.padLocal(i, maxSlots)
		local pad = cpart(pads, "Pad_" .. i, Vector3.new(5, 0.5, 5), at(lp.X, 1.25, lp.Z), Color3.fromRGB(110, 110, 130))
		pad:SetAttribute("Pad", i)
		pad:SetAttribute("Slot", slot)
		pad:SetAttribute("Level", WorldBuilder.padLevel(i))
		pad.CanQuery = true
	end
	-- Stations at the front edge: sell, collect all, offline chest, storage. Each box becomes its chest
	-- (dressStation) on the floor top (y 1); the box is the fallback when the chest is missing.
	local frontZ = WorldData.padLocal(1, maxSlots).Z - 9
	local function station(name: string, x: number, color: Color3, label: string, action: string, kind: string?)
		local p = cpart(model, name, Vector3.new(6, 4, 4), at(x, 3, frontZ), color, Enum.Material.SmoothPlastic)
		billboard(p, label, dressStation(p, name, at(x, 1, frontZ)) or 4, 200)
		if kind then
			prompt(p, action, label, { Kind = kind, Slot = slot })
		end
		return p
	end
	station("SellStation", -21, Color3.fromRGB(255, 120, 90), "SELL STATION", "Sell spare creatures", "Sell")
	station("CollectAll", -7, Color3.fromRGB(90, 220, 120), "COLLECT ALL", "Collect all", "CollectAll")
	local chest = station("Chest", 7, Color3.fromRGB(255, 205, 60), "OFFLINE CHEST", "Open", "Chest")
	chest.Material = Enum.Material.Neon
	station("Storage", 21, Color3.fromRGB(120, 160, 255), "STORAGE & UPGRADES", "Manage creatures", "Manage")
	-- Avatar sign on posts at the entrance edge, facing the plaza.
	local signZ = WorldData.padLocal(1, maxSlots).Z - 15
	local signPosts = {}
	for _, sx in { -1, 1 } do
		table.insert(signPosts, cpart(model, "SignPost" .. sx, Vector3.new(1, 12, 1), at(sx * 13, 6, signZ), Color3.fromRGB(70, 60, 80)))
	end
	local sign = cpart(model, "Sign", Vector3.new(26, 8, 1), at(0, 14, signZ), Color3.fromRGB(35, 35, 60))
	sign.CanCollide, sign.CanTouch, sign.CanQuery = false, false, false
	-- With the display model the carrier becomes its inner panel, outside the front fence, on brown pillars.
	if signTemplate(SIGNAGE.CampModelId) then
		sign.Size = SIGNAGE.SignCampTextSize
		sign.CFrame = at(0, SIGNAGE.SignCampY, signZ - SIGNAGE.SignCampOutset)
		if dressSign(sign, SIGNAGE.CampModelId, SIGNAGE.SignCampHeight, SIGNAGE.SignCampDrop) then
			hideSupports(signPosts)
			signPillars(model, sign, SIGNAGE.SignCampLegShare, SIGNAGE.SignCampPillarSize, true)
		end
	end
	sign:SetAttribute("Slot", slot)
	-- Title, owner and rate share one left edge; the avatar sits on the right.
	local title = surfaceText(sign, Enum.NormalId.Front, ("BASE %d"):format(slot), "Title", Color3.fromRGB(255, 220, 90))
	title.Size = UDim2.fromScale(0.62, 0.44)
	title.Position = UDim2.fromScale(0.04, 0.02)
	title.TextXAlignment = Enum.TextXAlignment.Left
	surfaceText(sign, Enum.NormalId.Front, "Open base", "Owner", Color3.new(1, 1, 1))
	local ownerGui = sign:FindFirstChild("GuiOwner") :: SurfaceGui
	local ol = ownerGui:FindFirstChild("Text") :: TextLabel
	ol.Size = UDim2.fromScale(0.62, 0.3)
	ol.Position = UDim2.fromScale(0.04, 0.46)
	ol.TextXAlignment = Enum.TextXAlignment.Left
	local total = Instance.new("TextLabel")
	total.Name = "Total"
	total.BackgroundTransparency = 1
	total.TextScaled = true
	total.Font = Enum.Font.FredokaOne
	total.TextColor3 = Color3.fromRGB(120, 255, 140)
	total.TextStrokeTransparency = 0
	total.Size = UDim2.fromScale(0.62, 0.24)
	total.Position = UDim2.fromScale(0.04, 0.74)
	total.TextXAlignment = Enum.TextXAlignment.Left
	total.Text = "$0 / sec"
	total.Parent = ownerGui
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.BackgroundTransparency = 1
	avatar.Size = UDim2.fromScale(0.3, 0.9)
	avatar.Position = UDim2.fromScale(0.7, 0.05)
	avatar.SizeConstraint = Enum.SizeConstraint.RelativeYY
	avatar.Parent = ownerGui
	-- Personal spawn at the entrance side.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn" .. slot
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = at(28, 1.5, WorldData.padLocal(1, maxSlots).Z - 10)
	spawn.Color = Color3.fromRGB(90, 160, 230)
	spawn.Parent = bases
end

-- Static procedural elf keepers avoid motion and use no external assets.
local function keeper(parent: Model, x: number, z: number, color: Color3)
	local skin = Color3.fromRGB(255, 218, 178)
	local function piece(name: string, size: Vector3, cf: CFrame, c: Color3, shape: Enum.PartType?)
		return scenery(cpart(parent, name, size, cf, c, Enum.Material.SmoothPlastic, shape))
	end
	local torso = piece("Torso", Vector3.new(2.4, 3, 1.4), CFrame.new(x, 5.5, z + 3), color)
	torso:SetAttribute("Keeper", true)
	torso:SetAttribute("Elf", true)
	piece("Head", Vector3.new(2.2, 2.2, 2.2), CFrame.new(x, 8.2, z + 3), skin, Enum.PartType.Ball)
	for _, sx in { -1, 1 } do
		piece("Arm" .. sx, Vector3.new(0.8, 2.6, 0.8), CFrame.new(x + sx * 1.8, 5.5, z + 3), color)
		piece("ElfEar" .. sx, Vector3.new(1.4, 0.55, 0.45), CFrame.new(x + sx * 1.45, 8.45, z + 3) * CFrame.Angles(0, 0, math.rad(sx * 25)), skin)
		piece("Eye" .. sx, Vector3.new(0.24, 0.3, 0.15), CFrame.new(x + sx * 0.4, 8.35, z + 1.91), Color3.fromRGB(37, 33, 48))
	end
	piece("Legs", Vector3.new(2, 3, 1.2), CFrame.new(x, 2.5, z + 3), Color3.fromRGB(60, 60, 90))
	piece("HatBrim", Vector3.new(2.8, 0.35, 2.8), CFrame.new(x, 9.25, z + 3), Color3.fromRGB(43, 119, 76))
	piece("ElfHat", Vector3.new(1.5, 2, 1.5), CFrame.new(x, 10.3, z + 3) * CFrame.Angles(0, 0, math.rad(12)), Color3.fromRGB(52, 157, 91))
end

-- Shop buildings and workers are Creator Store models, cleaned by tools/rbxm_to_rbxmx.py into
-- assets/shop-models and embedded as ReplicatedStorage.Assets.ShopModels.<id> (rights unverified, see
-- docs/ZONE-ASSET-AUDIT.md). Both buildings are exported facing -X and both rigs facing +Z; the buildings are turned
-- to face -Z (the launch lobby) like the old keepers, with the worker standing behind the counter facing the same way.
local SHOP_CLASSES = { Model = true, Folder = true, Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, UnionOperation = true, SpecialMesh = true, BlockMesh = true, CylinderMesh = true, Decal = true, Texture = true, SurfaceAppearance = true }
local RIG_CLASSES = { Motor6D = true, Weld = true, Attachment = true, Accessory = true, Hat = true, Shirt = true, Pants = true, CharacterMesh = true, Humanoid = true }
local FLOOR_TOP = 1 -- lobby floor surface
local SHOP_YAW = -math.pi / 2

-- Asset ids and idle phase only; the sizes and standing spots are tuning in Config.ShopModels.
local SHOP_MODELS = {
	Power = { building = "113237302623779", worker = "7315192066", phase = 0 },
	Speed = { building = "9405571711", worker = "7907970704", phase = math.pi },
}

local function shopSource(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("ShopModels")
	local source = library and library:FindFirstChild(id)
	return if source and source:IsA("Model") then source else nil
end

-- The files are already cleaned; repeat the allowlist and the inert flags at runtime anyway.
local function cleanShopModel(model: Model, rig: boolean)
	for _, item in model:GetDescendants() do
		if not (SHOP_CLASSES[item.ClassName] or (rig and RIG_CLASSES[item.ClassName])) then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
		elseif item:IsA("Humanoid") then
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			item.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			item.NameDisplayDistance, item.HealthDisplayDistance = 0, 0
			item.AutoRotate, item.BreakJointsOnDeath = false, false
		end
	end
end

-- A Humanoid switches its torso collision back on after the rig enters the world (on the server and on every
-- client), so CanCollide = false alone does not keep players out of the worker. The rig parts also join a group
-- that never collides with the default group (players, scenery), and the flag is forced off whenever it flips.
local WORKER_GROUP = "ShopWorkers"
local function lockWorker(worker: Model)
	if not PhysicsService:IsCollisionGroupRegistered(WORKER_GROUP) then
		PhysicsService:RegisterCollisionGroup(WORKER_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(WORKER_GROUP, "Default", false)
	for _, item in worker:GetDescendants() do
		if item:IsA("BasePart") then
			item.CollisionGroup = WORKER_GROUP
			item.CanCollide = false
			item:GetPropertyChangedSignal("CanCollide"):Connect(function()
				if item.CanCollide then
					item.CanCollide = false
				end
			end)
		end
	end
end

-- Returns the height of the building's top (nil, placing nothing, when either model is missing from the library).
local function placeShopModels(m: Model, d: { [string]: any }, x: number, frontZ: number): number?
	local spec, tuning = SHOP_MODELS[d.kind], Config.ShopModels[d.kind]
	local building, worker = shopSource(spec.building), shopSource(spec.worker)
	if not (building and worker) then
		warn("WorldBuilder: missing shop model for " .. d.model)
		return nil
	end
	local b = building:Clone()
	cleanShopModel(b, false)
	b.Name = "Building"
	b.Parent = m
	local c0, s0 = b:GetBoundingBox()
	local k = tuning.Width / s0.Z
	b:ScaleTo(k)
	local c, size = b:GetBoundingBox()
	local rot = CFrame.Angles(0, SHOP_YAW, 0)
	-- Depth runs along the source X axis, so it becomes world Z: the front wall sits at frontZ.
	local target = Vector3.new(x, FLOOR_TOP + size.Y / 2, frontZ + size.X / 2)
	b:PivotTo(CFrame.new(target) * rot * CFrame.new(-c.Position) * b:GetPivot())
	-- The standing spot follows the same transform (scaled about the old box centre, then turned).
	local spot = rot:VectorToWorldSpace((tuning.Spot - c0.Position) * k)
	local floorY = FLOOR_TOP + (tuning.Spot.Y - (c0.Position.Y - s0.Y / 2)) * k
	local w = worker:Clone()
	cleanShopModel(w, true)
	w.Name = "Worker"
	w.Parent = m
	lockWorker(w)
	w:ScaleTo(tuning.WorkerScale)
	local wc, wsize = w:GetBoundingBox()
	local ground = Vector3.new(target.X + spot.X, floorY, target.Z + spot.Z)
	-- Both rigs are exported facing +Z; turn them to face the customers at -Z.
	w:PivotTo(CFrame.new(ground + Vector3.new(0, wsize.Y / 2, 0)) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-wc.Position) * w:GetPivot())
	w:SetAttribute("IdleBase", w:GetPivot())
	w:SetAttribute("IdlePhase", spec.phase)
	return FLOOR_TOP + size.Y
end

function WorldBuilder.buildShops(shops: Folder)
	if shops:FindFirstChild("PowerShop") then
		return
	end
	local defs = {
		{ model = "PowerShop", kind = "Power", title = "SPIT POWER SHOP", x = -34, color = Color3.fromRGB(255, 120, 60) },
		{ model = "SpeedShop", kind = "Speed", title = "RUNNING SPEED SHOP", x = 34, color = Color3.fromRGB(70, 190, 255) },
	}
	for _, d in defs do
		local m = Instance.new("Model")
		m.Name = d.model
		m:SetAttribute("Kind", d.kind)
		m.Parent = shops
		local x, z = d.x, 42
		-- The counter and its prompt stay exactly where they were; with the model shop it is only invisible.
		local counter = cpart(m, "Counter", Vector3.new(14, 3.5, 4), CFrame.new(x, 2.75, z - 1), d.color)
		counter:SetAttribute("Kind", d.kind)
		prompt(counter, "Open shop", d.title, { Kind = "Shop", Shop = d.kind })
		local top = placeShopModels(m, d, x, z - 3)
		if top then
			counter.Transparency = 1
			scenery(counter)
			local sign = scenery(cpart(m, "Sign", Vector3.new(1, 1, 1), CFrame.new(x, top + 4, z + 3), d.color))
			sign.Transparency = 1
			billboard(sign, d.title, 0, 320).TextColor3 = d.color
			continue
		end
		-- Fallback when the models are missing: the procedural stand and the static elf keeper.
		local sign = cpart(m, "Sign", Vector3.new(16, 4, 0.6), CFrame.new(x, 14, z + 3), Color3.fromRGB(35, 35, 60))
		surfaceText(sign, Enum.NormalId.Front, d.title, nil, d.color)
		surfaceText(sign, Enum.NormalId.Back, d.title, "B", d.color)
		for _, sx in { -1, 1 } do
			cpart(m, "Post" .. sx, Vector3.new(0.8, 12, 0.8), CFrame.new(x + sx * 7.5, 6, z + 3), Color3.fromRGB(70, 60, 80))
		end
		-- Colorful market awning and trim frame the existing counter and prompt.
		for stripe = 0, 7 do
			local awning = scenery(cpart(m, "Awning" .. stripe, Vector3.new(2, 0.7, 7), CFrame.new(x - 7 + stripe * 2, 12.4, z), if stripe % 2 == 0 then d.color else Color3.fromRGB(255, 239, 201), Enum.Material.Fabric))
			awning.Orientation = Vector3.new(-8, 0, 0)
		end
		scenery(cpart(m, "CounterTrim", Vector3.new(14.5, 0.5, 4.5), CFrame.new(x, 4.6, z - 1), Color3.fromRGB(255, 220, 112), Enum.Material.Wood))
		local glow = scenery(cpart(m, "Glow", Vector3.new(14, 0.4, 5), CFrame.new(x, 1.2, z - 1), d.color, Enum.Material.Neon))
		glow.Transparency = 0.4
		keeper(m, x, z, d.color)
	end
end

function WorldBuilder.spawnFor(slot: number): SpawnLocation?
	local s = workspace:FindFirstChild("Bases") and workspace.Bases:FindFirstChild("Spawn" .. slot)
	return s :: SpawnLocation?
end

return WorldBuilder
