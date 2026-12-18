--!strict
-- Builds the graybox world by script: lobby, safe line, launch pad, marked alley, personal spawns.
-- Idempotent: rebuilds only parts that are missing, never deletes foreign instances.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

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

	-- Personal spawns: one per player slot (assigned in Bootstrap via Player.RespawnLocation).
	for i = 1, W.SpawnSlots do
		local x = (i - (W.SpawnSlots + 1) / 2) * 12
		local pos = Vector3.new(x, 1.5, 55)
		if not bases:FindFirstChild("Spawn" .. i) then
			local s = Instance.new("SpawnLocation")
			s.Name = "Spawn" .. i
			s.Anchored = true
			s.Neutral = true
			s.Duration = 0
			s.Size = Vector3.new(8, 1, 8)
			s.Position = pos
			s.Color = Color3.fromRGB(90, 160, 230)
			s.Parent = bases
		end
	end
end

function WorldBuilder.spawnFor(slot: number): SpawnLocation?
	local s = workspace:FindFirstChild("Bases") and workspace.Bases:FindFirstChild("Spawn" .. slot)
	return s :: SpawnLocation?
end

return WorldBuilder
