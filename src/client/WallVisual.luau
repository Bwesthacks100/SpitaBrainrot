--!strict
-- Draws every active wall from server state (RunState Escape). Position is computed from the
-- server's start, speed and RUN time, then nudged by the server's RunSync samples. Display only:
-- a wall never hurts anyone but its own runner, and the server decides that.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local Types = require(Shared:WaitForChild("Types"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local WallVisual = {}

type Wall = {
	part: Part,
	state: Types.RunState,
	correction: number, -- server wall position minus the local estimate (studs)
	dissolving: boolean,
}

local walls: { [number]: Wall } = {}
local conn: RBXScriptConnection? = nil

-- Per-wall look (balance.md wall names): material, shout and the particles it sheds. Distinct
-- behaviour per theme: drips fall, foam rises, lightning flickers, the glitch wall jitters.
type Look = { material: Enum.Material, shout: string, rate: number, size: number, gravity: number, speed: number, flicker: number }
local LOOKS: { [string]: Look } = {
	["Angry Slime"] = { material = Enum.Material.Glass, shout = "SPLORP!", rate = 18, size = 1.6, gravity = -40, speed = 4, flicker = 0 },
	["Foam Roller"] = { material = Enum.Material.SmoothPlastic, shout = "FOAMY!", rate = 22, size = 2.2, gravity = 10, speed = 5, flicker = 0 },
	["Tsunami"] = { material = Enum.Material.Glass, shout = "SPLASH!", rate = 30, size = 2.4, gravity = -10, speed = 12, flicker = 0 },
	["Lava"] = { material = Enum.Material.Neon, shout = "BURN!", rate = 34, size = 1.8, gravity = 25, speed = 8, flicker = 0.08 },
	["Golden Crusher"] = { material = Enum.Material.Metal, shout = "CRUSH!", rate = 20, size = 0.8, gravity = -8, speed = 6, flicker = 0 },
	["Avalanche"] = { material = Enum.Material.Ice, shout = "AVALANCHE!", rate = 28, size = 2.0, gravity = -30, speed = 10, flicker = 0 },
	["Lightning"] = { material = Enum.Material.Neon, shout = "ZAP!", rate = 40, size = 0.5, gravity = 0, speed = 20, flicker = 0.25 },
	["Shadow Monster"] = { material = Enum.Material.ForceField, shout = "BOO!", rate = 16, size = 3.0, gravity = 6, speed = 3, flicker = 0.1 },
	["Celestial Wave"] = { material = Enum.Material.Neon, shout = "HALLELU!", rate = 26, size = 1.4, gravity = 12, speed = 6, flicker = 0 },
	["Gravity Wall"] = { material = Enum.Material.ForceField, shout = "PULL!", rate = 30, size = 1.2, gravity = 0, speed = -14, flicker = 0.05 },
	["Reality Glitch"] = { material = Enum.Material.Neon, shout = "GL1TCH!", rate = 36, size = 1.0, gravity = 0, speed = 9, flicker = 0.4 },
	["Dimensional Collapse"] = { material = Enum.Material.ForceField, shout = "COLLAPSE!", rate = 44, size = 2.6, gravity = 0, speed = -18, flicker = 0.15 },
}
local DEFAULT_LOOK: Look = LOOKS["Angry Slime"]

local function eyes(parent: Instance, face: Enum.NormalId, shout: string)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = parent
	for _, x in { 0.3, 0.7 } do
		local e = Instance.new("Frame")
		e.AnchorPoint = Vector2.new(0.5, 0.5)
		e.Position = UDim2.fromScale(x, 0.35)
		e.Size = UDim2.fromScale(0.16, 0.2)
		e.BackgroundColor3 = Color3.new(1, 1, 1)
		e.Parent = gui
		Instance.new("UICorner", e).CornerRadius = UDim.new(1, 0)
		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.65)
		pupil.Size = UDim2.fromScale(0.4, 0.4)
		pupil.BackgroundColor3 = Color3.new(0, 0, 0)
		pupil.Parent = e
		Instance.new("UICorner", pupil).CornerRadius = UDim.new(1, 0)
		local brow = Instance.new("Frame") -- slanted angry brow
		brow.AnchorPoint = Vector2.new(0.5, 0.5)
		brow.Position = UDim2.fromScale(x, 0.2)
		brow.Size = UDim2.fromScale(0.2, 0.04)
		brow.Rotation = if x < 0.5 then 18 else -18
		brow.BackgroundColor3 = Color3.new(0, 0, 0)
		brow.BorderSizePixel = 0
		brow.Parent = gui
	end
	local mouth = Instance.new("TextLabel")
	mouth.AnchorPoint = Vector2.new(0.5, 0.5)
	mouth.Position = UDim2.fromScale(0.5, 0.72)
	mouth.Size = UDim2.fromScale(0.5, 0.2)
	mouth.BackgroundTransparency = 1
	mouth.Text = shout
	mouth.TextScaled = true
	mouth.Font = Enum.Font.FredokaOne
	mouth.TextColor3 = Color3.new(0, 0, 0)
	mouth.Parent = gui
end

local function build(state: Types.RunState): Part
	local C = Config.Chase
	local style = (Config.RarityStyle :: any)[state.wallRarity or state.rarity or "Common"]
	local p = Instance.new("Part")
	p.Name = "Wall_" .. state.userId
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size = Vector3.new(C.WallWidth, C.WallHeight, C.WallThickness)
	p.Color = style.Color
	local look = LOOKS[state.wallName or ""] or DEFAULT_LOOK
	p.Material = look.material
	p.Transparency = 0.1
	p:SetAttribute("Flicker", look.flicker)
	eyes(p, Enum.NormalId.Front, look.shout)
	eyes(p, Enum.NormalId.Back, look.shout)
	local fx = Instance.new("ParticleEmitter")
	fx.Name = "Shed"
	fx.Color = ColorSequence.new(style.Color)
	fx.Rate = look.rate
	fx.Size = NumberSequence.new(look.size, 0)
	fx.Speed = NumberRange.new(math.abs(look.speed) * 0.5, math.abs(look.speed))
	fx.Lifetime = NumberRange.new(0.5, 1.1)
	fx.SpreadAngle = Vector2.new(60, 60)
	fx.Acceleration = Vector3.new(0, look.gravity, 0)
	fx.EmissionDirection = if look.speed < 0 then Enum.NormalId.Front else Enum.NormalId.Back
	fx.LightEmission = if look.material == Enum.Material.Neon then 1 else 0
	fx.Parent = p
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(240, 36)
	gui.StudsOffset = Vector3.new(0, C.WallHeight / 2 + 3, 0)
	gui.AlwaysOnTop = true
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = style.Color
	label.TextStrokeTransparency = 0
	label.Text = state.wallName or "Wall"
	label.Parent = gui
	p.Parent = workspace
	return p
end

local function place(w: Wall)
	local st = w.state
	local t = workspace:GetServerTimeNow() - (st.startedAt or 0)
	local s = ChaseMath.wallPos(st.wallStart or 0, st.wallSpeed or 0, t) + w.correction
	local home = ChaseMath.home()
	-- Front face at s; the body trails behind it (farther from home).
	local centre = home + Config.World.Forward * (s + Config.Chase.WallThickness / 2)
	w.part.CFrame = CFrame.new(centre.X, Config.Chase.WallHeight / 2, centre.Z)
	local flicker = w.part:GetAttribute("Flicker") :: number?
	if flicker and flicker > 0 and not w.dissolving and not ClientState.reducedMotion then
		w.part.Transparency = 0.1 + flicker * math.abs(math.sin(os.clock() * 31))
	end
end

local function ensureLoop()
	if conn then
		return
	end
	conn = RunService.RenderStepped:Connect(function()
		for _, w in walls do
			if not w.dissolving then
				place(w)
			end
		end
	end)
end

function WallVisual.spawn(state: Types.RunState)
	local existing = walls[state.userId]
	if existing and existing.state.runId == state.runId then
		existing.state = state -- Escape refreshes the held wall; no rebuild, no flicker
		return
	end
	WallVisual.remove(state.userId, false)
	local w: Wall = { part = build(state), state = state, correction = 0, dissolving = false }
	walls[state.userId] = w
	place(w)
	ensureLoop()
end

function WallVisual.sync(userId: number, serverWallS: number, serverTime: number)
	local w = walls[userId]
	if not w then
		return
	end
	local st = w.state
	local estimate = ChaseMath.wallPos(st.wallStart or 0, st.wallSpeed or 0, serverTime - (st.startedAt or 0))
	w.correction = serverWallS - estimate
end

-- `dissolve` fades the wall out (success); otherwise it vanishes at once.
function WallVisual.remove(userId: number, dissolve: boolean)
	local w = walls[userId]
	if not w then
		return
	end
	walls[userId] = nil
	w.dissolving = true
	if dissolve then
		local t0 = os.clock()
		local c: RBXScriptConnection
		c = RunService.RenderStepped:Connect(function()
			local a = (os.clock() - t0) / Config.Chase.DissolveSeconds
			if a >= 1 or not w.part.Parent then
				c:Disconnect()
				w.part:Destroy()
				return
			end
			w.part.Transparency = 0.1 + 0.9 * a
			w.part.Size = w.part.Size:Lerp(Vector3.new(Config.Chase.WallWidth, Config.Chase.WallHeight * (1 - a), Config.Chase.WallThickness), 0.2)
		end)
	else
		w.part:Destroy()
	end
end

function WallVisual.clearAll()
	for id in walls do
		WallVisual.remove(id, false)
	end
end

return WallVisual
