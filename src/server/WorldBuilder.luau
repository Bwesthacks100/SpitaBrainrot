--!strict
-- Builds the graybox world by script: lobby, safe line, launch pad, marked alley, personal spawns.
-- Idempotent: rebuilds only parts that are missing, never deletes foreign instances.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))
local WorldData = require(Shared:WaitForChild("WorldData"))

local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local WorldBuilder = {}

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
	return { position = Config.World.PadPosition, radius = Config.Shot.PadRadius }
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

	local padPart = part(lobby, "LaunchPad", Vector3.new(Config.Shot.PadRadius * 2, 0.4, Config.Shot.PadRadius * 2), pad, Color3.fromRGB(150, 70, 210))
	padPart.Shape = Enum.PartType.Cylinder
	padPart.Size = Vector3.new(0.4, Config.Shot.PadRadius * 2, Config.Shot.PadRadius * 2)
	padPart.Orientation = Vector3.new(0, 0, 90)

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

local function scenery(p: Part): Part
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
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
local THEME_LOOK: { [string]: { floor: Color3, wall1: Color3, wall2: Color3, rim: Color3 } } = {}
local function lookFor(zone: WorldData.Zone)
	local c = zone.color
	local look = THEME_LOOK[zone.theme]
	if not look then
		look = {
			floor = c:Lerp(Color3.fromRGB(120, 120, 130), 0.55),
			wall1 = c:Lerp(Color3.new(1, 1, 1), 0.25),
			wall2 = c:Lerp(Color3.new(0, 0, 0), 0.35),
			rim = c:Lerp(Color3.fromRGB(80, 200, 90), 0.4),
		}
		THEME_LOOK[zone.theme] = look
	end
	return look
end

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
		local look = lookFor(zone)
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
		local fl = cpart(f, "Floor", Vector3.new(W.AlleyWidth, 0.04, span), CFrame.new(0, 1.02, zMid), look.floor)
		fl.CanCollide = false
		-- Checkerboard walls: alternating blocks, 24 studs each side.
		local blocks = math.max(1, math.floor(span / 24))
		local bl = span / blocks
		for b = 0, blocks - 1 do
			local z = home - zone.localLo - (b + 0.5) * bl
			local col = if (b + zone.index) % 2 == 0 then look.wall1 else look.wall2
			for _, sx in { -1, 1 } do
				cpart(f, ("Wall%d_%d"):format(b, sx), Vector3.new(2, 14, bl), CFrame.new(sx * (halfW + 1), 7, z), col)
				scenery(cpart(f, ("Rim%d_%d"):format(b, sx), Vector3.new(6, 0.6, bl), CFrame.new(sx * (halfW + 5), 14.3, z), look.rim, Enum.Material.Grass))
			end
		end
		-- Gate with theme and wall names at the zone start.
		local zStart = home - zone.localLo
		for _, sx in { -1, 1 } do
			scenery(cpart(f, "Post" .. sx, Vector3.new(2, 20, 2), CFrame.new(sx * (halfW + 1), 10, zStart), zone.color, Enum.Material.Neon))
		end
		local beam = scenery(cpart(f, "Gate", Vector3.new(W.AlleyWidth + 6, 5, 2), CFrame.new(0, 19, zStart), zone.color:Lerp(Color3.new(0, 0, 0), 0.4)))
		surfaceText(beam, Enum.NormalId.Front, ("%s  |  %s"):format(zone.theme, zone.wall), nil)
		surfaceText(beam, Enum.NormalId.Back, ("%s  |  %s"):format(zone.theme, zone.wall), "B")
		-- Props: three per side, deterministic so rebuilds match.
		for n = 1, 3 do
			local z = home - zone.localLo - span * (n / 4)
			for _, sx in { -1, 1 } do
				local x = sx * (halfW + 12 + ((n + zone.index) % 3) * 4)
				local kind = (zone.index + n) % 3
				if kind == 0 then
					scenery(cpart(f, ("Trunk%d_%d"):format(n, sx), Vector3.new(10, 2, 2), CFrame.new(x, 6, z), Color3.fromRGB(120, 80, 50), Enum.Material.Wood, Enum.PartType.Cylinder)).CFrame = CFrame.new(x, 6, z) * CFrame.Angles(0, 0, math.rad(90))
					scenery(cpart(f, ("Crown%d_%d"):format(n, sx), Vector3.new(9, 9, 9), CFrame.new(x, 14, z), look.rim, Enum.Material.Grass, Enum.PartType.Ball))
				elseif kind == 1 then
					scenery(cpart(f, ("Crystal%d_%d"):format(n, sx), Vector3.new(4, 14, 4), CFrame.new(x, 8, z) * CFrame.Angles(0, math.rad(n * 35), math.rad(12 * sx)), zone.color, Enum.Material.Neon))
				else
					scenery(cpart(f, ("Rock%d_%d"):format(n, sx), Vector3.new(9, 6, 8), CFrame.new(x, 4, z) * CFrame.Angles(0, math.rad(n * 50), 0), look.wall2, Enum.Material.Slate))
				end
			end
		end
		-- Distant goal: one tall translucent beacon per zone, visible from the launch pad.
		local beacon = scenery(cpart(f, "Beacon", Vector3.new(10, 220, 10), CFrame.new((if zone.index % 2 == 0 then 1 else -1) * 90, 110, zMid), zone.color, Enum.Material.Neon))
		beacon.Transparency = 0.55
	end
	local endGate = scenery(cpart(zonesF, "InfinityGate", Vector3.new(60, 80, 4), CFrame.new(0, 40, home - W.AlleyLength - 24), Color3.fromRGB(255, 255, 255), Enum.Material.Neon))
	endGate.Transparency = 0.5
	surfaceText(endGate, Enum.NormalId.Front, "INFINITY", nil, Color3.fromRGB(60, 20, 120))
end

function WorldBuilder.buildSky()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.5
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.25
		a.Haze = 1.2
		a.Color = Color3.fromRGB(190, 215, 255)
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
	-- Station pads on the ring (marked, with labels; the features behind them come in later tasks).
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
		if st.screen then -- stations with a screen of their own open it from a prompt (ProgressionService)
			prompt(pad, "Open", st.name, { Kind = "Station", Station = st.name })
		end
		local tag = scenery(cpart(stations, st.name .. "_Tag", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(0, 6, 0)), st.color, Enum.Material.Neon, Enum.PartType.Ball))
		tag.Transparency = 0.4
		billboard(tag, st.name:upper(), 2.5, 200)
	end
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
	-- Stations at the front edge: sell, collect all, offline chest, storage.
	local frontZ = WorldData.padLocal(1, maxSlots).Z - 9
	local function station(name: string, x: number, color: Color3, label: string, action: string, kind: string?)
		local p = cpart(model, name, Vector3.new(6, 4, 4), at(x, 3, frontZ), color, Enum.Material.SmoothPlastic)
		billboard(p, label, 4, 200)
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
	for _, sx in { -1, 1 } do
		cpart(model, "SignPost" .. sx, Vector3.new(1, 12, 1), at(sx * 13, 6, signZ), Color3.fromRGB(70, 60, 80))
	end
	local sign = cpart(model, "Sign", Vector3.new(26, 8, 1), at(0, 14, signZ), Color3.fromRGB(35, 35, 60))
	sign:SetAttribute("Slot", slot)
	surfaceText(sign, Enum.NormalId.Front, ("BASE %d"):format(slot), "Title", Color3.fromRGB(255, 220, 90)).Size = UDim2.fromScale(0.6, 0.45)
	surfaceText(sign, Enum.NormalId.Front, "Open base", "Owner", Color3.new(1, 1, 1))
	local ownerGui = sign:FindFirstChild("GuiOwner") :: SurfaceGui
	local ol = ownerGui:FindFirstChild("Text") :: TextLabel
	ol.Size = UDim2.fromScale(0.6, 0.3)
	ol.Position = UDim2.fromScale(0, 0.55)
	local total = Instance.new("TextLabel")
	total.Name = "Total"
	total.BackgroundTransparency = 1
	total.TextScaled = true
	total.Font = Enum.Font.FredokaOne
	total.TextColor3 = Color3.fromRGB(120, 255, 140)
	total.TextStrokeTransparency = 0
	total.Size = UDim2.fromScale(0.6, 0.25)
	total.Position = UDim2.fromScale(0, 0.8)
	total.Text = "$0 / sec"
	total.Parent = ownerGui
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.BackgroundTransparency = 1
	avatar.Size = UDim2.fromScale(0.3, 0.9)
	avatar.Position = UDim2.fromScale(0.68, 0.05)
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

-- Power and Speed shop stands in the launch lobby, each with an animated keeper.
local function keeper(parent: Model, x: number, z: number, color: Color3)
	local torso = cpart(parent, "Torso", Vector3.new(2.4, 3, 1.4), CFrame.new(x, 5.5, z + 3), color)
	local head = cpart(parent, "Head", Vector3.new(2.2, 2.2, 2.2), CFrame.new(x, 8.2, z + 3), Color3.fromRGB(255, 220, 180), Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	for _, sx in { -1, 1 } do
		cpart(parent, "Arm" .. sx, Vector3.new(0.8, 2.6, 0.8), CFrame.new(x + sx * 1.8, 5.5, z + 3), color)
	end
	cpart(parent, "Legs", Vector3.new(2, 3, 1.2), CFrame.new(x, 2.5, z + 3), Color3.fromRGB(60, 60, 90))
	-- Idle bob: a looping tween on the head and the arms (replicates to clients; no per-frame code).
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
	TweenService:Create(head, info, { CFrame = head.CFrame * CFrame.new(0, 0.5, 0) }):Play()
	for _, sx in { -1, 1 } do
		local arm = parent:FindFirstChild("Arm" .. sx) :: Part
		TweenService:Create(arm, info, { CFrame = arm.CFrame * CFrame.new(0, 0.35, 0) * CFrame.Angles(math.rad(35), 0, 0) }):Play()
	end
	torso:SetAttribute("Keeper", true)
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
		local counter = cpart(m, "Counter", Vector3.new(14, 3.5, 4), CFrame.new(x, 2.75, z - 1), d.color)
		counter:SetAttribute("Kind", d.kind)
		prompt(counter, "Open shop", d.title, { Kind = "Shop", Shop = d.kind })
		local sign = cpart(m, "Sign", Vector3.new(16, 4, 0.6), CFrame.new(x, 14, z + 3), Color3.fromRGB(35, 35, 60))
		surfaceText(sign, Enum.NormalId.Front, d.title, nil, d.color)
		surfaceText(sign, Enum.NormalId.Back, d.title, "B", d.color)
		for _, sx in { -1, 1 } do
			cpart(m, "Post" .. sx, Vector3.new(0.8, 12, 0.8), CFrame.new(x + sx * 7.5, 6, z + 3), Color3.fromRGB(70, 60, 80))
		end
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
