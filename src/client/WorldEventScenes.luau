--!strict
-- Plaza scenes for two world events (Config.WorldEventScenes, ASK-55), drawn on this client from the WorldEvent
-- attribute the server sets; EventsClient keeps the tint, shower and banner. Volcano: the spit fountain turns to lava
-- and erupts (lava, smoke, embers, glow, rumble, a burst every few seconds with a light optional shake). Alien: the
-- ship (Assets.WorldEvents) flies in, lands over a beam, aliens step out and wander, then all of it leaves before the
-- event ends. Everything lives in one workspace folder per scene; when the event ends or changes, the scene stops,
-- the fountain gets its colours back and the folder is destroyed. Every part is anchored and never collides,
-- touches or answers a query, so nothing here can reach a spit, a chase or a prompt.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local S = Config.WorldEventScenes
local V = S.Volcano
local A = S.Alien
local SHIP_ID, ALIEN_ID = "93095867317942", "4709665913"
local FOLDER = "SpitWorldEventScene"

export type Scene = { id: string, folder: Folder, phase: string, stop: (immediate: boolean) -> (), refresh: (() -> ())?, pulse: (() -> ())? }

local WorldEventScenes = {}
local current: Scene? = nil

local function level(): number
	return math.clamp(ClientState.graphics or 3, 1, 3)
end

local function plaza(): (Vector3, number)
	local c = Config.World.PlazaCenter
	local lobby = workspace:FindFirstChild("Lobby")
	local floor = lobby and lobby:FindFirstChild("Plaza") and (lobby :: any).Plaza:FindFirstChild("Floor")
	-- The floor is a Cylinder lying on its side: its top is at Y + Size.X / 2.
	local top = if floor and floor:IsA("BasePart") then floor.Position.Y + floor.Size.X / 2 else c.Y + 1
	return Vector3.new(c.X, top, c.Z), top
end

local function inert(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow = false
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Transparency = 1
	p.Material = Enum.Material.SmoothPlastic
	inert(p)
	p.Parent = parent
	return p
end

local function sound(parent: Instance, id: string, volume: number, pitch: number, range: number, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Looped = looped
	s.RollOffMaxDistance = range
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.SoundGroup = SettingsApply.effectsGroup()
	s.Parent = parent
	return s
end

local function emitter(parent: Instance, name: string, texture: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
	return e
end

local function newFolder(id: string): Folder
	local f = Instance.new("Folder")
	f.Name = FOLDER
	f:SetAttribute("Event", id)
	f.Parent = workspace
	return f
end

-- Seconds since the running event started and seconds left (every event lasts Config.Events.WorldDuration, see
-- EventsMath.eventOf), or nil when the end time is unknown.
local function elapsed(): (number?, number?)
	local ends = workspace:GetAttribute("WorldEventEnds")
	if type(ends) ~= "number" then
		return nil, nil
	end
	local left = ends - workspace:GetServerTimeNow()
	return Config.Events.WorldDuration - left, left
end

local function humanoid(): Humanoid?
	local ch = Players.LocalPlayer and Players.LocalPlayer.Character
	return ch and ch:FindFirstChildOfClass("Humanoid")
end

-- ---- Volcano ----

-- The fountain parts that turn to lava; their colours (and the blob's green spray) come back on stop.
local FOUNTAIN = { "SpitBlob", "Column", "SpitPool" }

local function volcano(id: string): Scene
	local folder = newFolder(id)
	local centre = plaza()
	local vent = part(folder, "Vent", Vector3.new(6, 1, 6), CFrame.new(centre + V.Vent - Vector3.new(0, 1, 0)))
	local lava = emitter(vent, "Lava", V.LavaTexture)
	lava.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 120)), ColorSequenceKeypoint.new(0.4, V.LavaColor), ColorSequenceKeypoint.new(1, V.CrustColor) })
	lava.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, V.LavaSize), NumberSequenceKeypoint.new(1, V.LavaSize * 0.3) })
	lava.Speed = NumberRange.new(V.LavaSpeed[1], V.LavaSpeed[2])
	lava.Lifetime = NumberRange.new(V.LavaLife[1], V.LavaLife[2])
	lava.SpreadAngle = Vector2.new(V.LavaSpread, V.LavaSpread)
	lava.Acceleration = Vector3.new(0, V.Gravity, 0)
	lava.LightEmission = 0.5
	local embers = emitter(vent, "Embers", V.EmberTexture)
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), V.LavaColor)
	embers.Size = NumberSequence.new(0.5, 0.1)
	embers.Speed = NumberRange.new(V.LavaSpeed[1] * 0.5, V.LavaSpeed[2])
	embers.Lifetime = NumberRange.new(V.LavaLife[1], V.LavaLife[2] * 1.5)
	embers.SpreadAngle = Vector2.new(V.LavaSpread * 2, V.LavaSpread * 2)
	embers.Acceleration = Vector3.new(0, V.Gravity * 0.3, 0)
	embers.LightEmission = 1
	local smoke = emitter(vent, "Smoke", V.SmokeTexture)
	smoke.Color = ColorSequence.new(Color3.fromRGB(90, 70, 65), Color3.fromRGB(40, 36, 36))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, V.SmokeSize * 0.5), NumberSequenceKeypoint.new(1, V.SmokeSize) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	smoke.Speed = NumberRange.new(V.SmokeSpeed[1], V.SmokeSpeed[2])
	smoke.Lifetime = NumberRange.new(V.SmokeLife[1], V.SmokeLife[2])
	smoke.SpreadAngle = Vector2.new(15, 15)
	smoke.RotSpeed = NumberRange.new(-20, 20)
	local glow = Instance.new("PointLight")
	glow.Color = V.LavaColor
	glow.Brightness = V.GlowBrightness
	glow.Range = V.GlowRange
	glow.Parent = vent
	-- The cone: stepped basalt cylinders with a glowing lava rim, risen out of the floor (and sunk again on stop).
	local cone = Instance.new("Model")
	cone.Name = "Cone"
	cone.Parent = folder
	local steps = #V.ConeRadii
	local stepH = V.ConeTop / steps
	local function slab(name: string, r: number, h: number, y: number, color: Color3, mat: Enum.Material): Part
		local p = part(cone, name, Vector3.new(h, r * 2, r * 2), CFrame.new(centre.X, centre.Y + y, centre.Z) * CFrame.Angles(0, 0, math.rad(90)))
		p.Shape = Enum.PartType.Cylinder
		p.Transparency = 0
		p.Color = color
		p.Material = mat
		return p
	end
	for i, r in V.ConeRadii do
		slab("Step" .. i, r, stepH, stepH * (i - 0.5), V.RockColor, Enum.Material.Basalt)
	end
	slab("Rim", V.ConeRadii[steps] + 0.5, 0.4, V.ConeTop, V.LavaColor, Enum.Material.Neon)
	local risen = cone:GetPivot()
	cone:PivotTo(risen - Vector3.new(0, V.ConeTop + 1, 0))
	local riseConn: RBXScriptConnection? = nil
	local function move(up: boolean)
		if riseConn then
			riseConn:Disconnect()
		end
		local t0 = os.clock()
		riseConn = RunService.Heartbeat:Connect(function()
			local k = math.clamp((os.clock() - t0) / V.RiseSeconds, 0, 1)
			local h = if up then 1 - k else k
			cone:PivotTo(risen - Vector3.new(0, (V.ConeTop + 1) * h * h, 0))
			if k >= 1 and riseConn then
				riseConn:Disconnect()
				riseConn = nil
			end
		end)
	end
	move(true)
	local rumble = sound(vent, V.RumbleId, V.RumbleVolume, V.RumblePitch, V.SoundRange, true)
	local boom = sound(vent, V.BoomId, V.BoomVolume, V.BoomPitch, V.SoundRange, false)
	rumble:Play()

	local function refresh()
		local n = level()
		lava.Rate, smoke.Rate, embers.Rate = V.LavaRates[n], V.SmokeRates[n], V.EmberRates[n]
	end
	refresh()

	-- Lava fountain: local colours only (the server's plaza is untouched), saved for the restore.
	local saved: { [Instance]: any } = {}
	local plazaModel = workspace:FindFirstChild("Lobby") and (workspace :: any).Lobby:FindFirstChild("Plaza")
	if plazaModel then
		for _, name in FOUNTAIN do
			local p = plazaModel:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				saved[p] = p.Color
				p.Color = V.FountainLava
			end
		end
		local blob = plazaModel:FindFirstChild("SpitBlob")
		local spray = blob and blob:FindFirstChildOfClass("ParticleEmitter")
		if spray then
			saved[spray] = spray.Enabled
			spray.Enabled = false
		end
	end
	local function restore()
		for inst, v in saved do
			if inst.Parent then
				if inst:IsA("BasePart") then
					inst.Color = v
				elseif inst:IsA("ParticleEmitter") then
					inst.Enabled = v
				end
			end
		end
		table.clear(saved)
	end

	local scene: Scene
	local shakeConn: RBXScriptConnection? = nil
	local shookHum: Humanoid? = nil
	local function endShake()
		if shakeConn then
			shakeConn:Disconnect()
			shakeConn = nil
		end
		if shookHum then
			shookHum.CameraOffset = Vector3.zero
			shookHum = nil
		end
	end
	-- Optional and light: off with reduced motion or the shake setting, never while the chase owns the camera.
	local function shakeAllowed(): boolean
		return not (ClientState.reducedMotion or not ClientState.shake or ClientState.runCamera)
	end
	local function shake()
		if not shakeAllowed() then
			return
		end
		local hum = humanoid()
		local cam = workspace.CurrentCamera
		if not hum or not cam then
			return
		end
		local d = (cam.CFrame.Position - vent.Position).Magnitude
		local k = V.ShakeStrength * math.clamp(1 - d / V.ShakeRadius, 0, 1)
		if k <= 0 then
			return
		end
		endShake()
		shookHum = hum
		local t0 = os.clock()
		shakeConn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0
			if t >= V.ShakeSeconds or not shakeAllowed() then -- a setting switched off mid-pulse stops it at once
				endShake()
				return
			end
			local f = k * (1 - t / V.ShakeSeconds)
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * f, (math.random() - 0.5) * f, 0)
		end)
	end
	local function pulse()
		lava:Emit(V.PulseBurst[level()])
		boom:Play()
		glow.Brightness = V.PulseGlow
		TweenService:Create(glow, TweenInfo.new(V.ShakeSeconds * 1.5), { Brightness = V.GlowBrightness }):Play()
		shake()
	end
	local alive = true
	task.spawn(function()
		task.wait(1)
		while alive do
			pulse()
			task.wait(V.PulseSeconds)
		end
	end)

	scene = {
		id = id,
		folder = folder,
		phase = "erupting",
		refresh = refresh,
		pulse = pulse, -- one eruption burst now (the spec uses it; the loop above calls it every PulseSeconds)
		stop = function(immediate: boolean)
			if not alive then
				if immediate then
					if riseConn then
						riseConn:Disconnect()
						riseConn = nil
					end
					folder:Destroy()
				end
				return
			end
			alive = false
			scene.phase = "ending"
			move(false)
			endShake()
			restore()
			lava.Enabled, smoke.Enabled, embers.Enabled = false, false, false
			rumble:Stop()
			local function finish()
				if riseConn then
					riseConn:Disconnect()
					riseConn = nil
				end
				folder:Destroy()
			end
			if immediate then
				finish()
				return
			end
			TweenService:Create(glow, TweenInfo.new(V.FadeSeconds), { Brightness = 0 }):Play()
			task.delay(math.max(V.FadeSeconds, V.RiseSeconds), finish)
		end,
	}
	return scene
end

-- ---- Alien ----

local function template(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("WorldEvents")
	local root = folder and folder:FindFirstChild(id)
	-- The cleaned file wraps the exported model in a Model named by the id (its pivot reads as the box centre).
	local inner = root and root:FindFirstChildWhichIsA("Model")
	return if inner then inner :: Model else nil
end

-- A model moved each frame with one BulkMoveTo: each part's offset is read once, from the base centre of the
-- model's bounding box (the templates pivot at their middle), turned by `yaw` degrees so its front faces -Z.
-- BulkMoveTo leaves the Model's WorldPivot behind, so read positions from the parts, not GetPivot.
type Mover = { parts: { BasePart }, offsets: { CFrame }, cfs: { CFrame } }
local function mover(m: Model, yaw: number): Mover
	local box, size = m:GetBoundingBox()
	local base = CFrame.new(box.Position - Vector3.new(0, size.Y / 2, 0))
	local turn = CFrame.Angles(0, math.rad(yaw), 0)
	local mv: Mover = { parts = {}, offsets = {}, cfs = {} }
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			inert(d)
			table.insert(mv.parts, d)
			table.insert(mv.offsets, turn * base:ToObjectSpace(d.CFrame))
		end
	end
	return mv
end
local function moveTo(mv: Mover, cf: CFrame)
	for i, off in mv.offsets do
		mv.cfs[i] = cf * off
	end
	workspace:BulkMoveTo(mv.parts, mv.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

type Walker = { model: Model, mv: Mover, pos: Vector3, yaw: number, target: Vector3?, idleUntil: number, y: number, down: number }

local UP = 1.5 -- seconds for the aliens to float up or down the beam

local function alien(id: string): Scene
	local folder = newFolder(id)
	local scene: Scene
	local shipT, alienT = template(SHIP_ID), template(ALIEN_ID)
	if not shipT or not alienT then
		warn("[Spit] alien scene: Assets.WorldEvents models missing")
		scene = { id = id, folder = folder, phase = "missing", stop = function()
			folder:Destroy()
		end }
		return scene
	end
	local centre, floorY = plaza()
	local spot = Vector3.new(centre.X + A.Spot.X, floorY, centre.Z + A.Spot.Z)
	local landed = CFrame.new(spot + Vector3.new(0, A.HoverHeight, 0))
	local from = landed + A.FlyFrom
	local away = landed - Vector3.new(A.FlyFrom.X, -A.FlyFrom.Y, A.FlyFrom.Z)

	local ship = shipT:Clone()
	ship.Name = "AlienShip"
	ship:ScaleTo(A.ShipScale)
	ship:PivotTo(from)
	local shipMv = mover(ship, 0)
	ship.Parent = folder
	local drone = sound(shipMv.parts[1], A.HumId, A.HumVolume, A.HumPitch, A.SoundRange, true)
	drone:Play()

	-- Beam: a see-through Neon column from the ship to the floor, with a light where it lands.
	local beam = part(folder, "Beam", Vector3.new(A.HoverHeight, A.BeamWidth, A.BeamWidth), CFrame.new(spot + Vector3.new(0, A.HoverHeight / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)))
	beam.Shape = Enum.PartType.Cylinder
	beam.Material = Enum.Material.Neon
	beam.Color = A.BeamColor
	local light = Instance.new("PointLight")
	light.Color = A.BeamColor
	light.Brightness = 0
	light.Range = A.BeamRange
	light.Parent = beam
	local beamSound = sound(beam, A.BeamId, A.BeamVolume, A.BeamPitch, A.SoundRange, true)
	local function setBeam(on: boolean, seconds: number)
		local info = TweenInfo.new(seconds)
		TweenService:Create(beam, info, { Transparency = if on then A.BeamTransparency else 1 }):Play()
		TweenService:Create(light, info, { Brightness = if on then A.BeamLight else 0 }):Play()
		if on then
			beamSound:Play()
		else
			beamSound:Stop()
		end
	end

	local walkers: { Walker } = {}
	local rng = Random.new()
	local function spawnAliens(instant: boolean)
		for i = 1, A.AlienCounts[level()] do
			local m = alienT:Clone()
			m.Name = "Alien" .. i
			m:ScaleTo(A.AlienScale)
			local a = (i - 1) * math.pi * 2 / A.AlienCounts[level()] + rng:NextNumber(0, 0.5)
			local pos = spot + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(2, A.WanderRadius * 0.5)
			local w: Walker = { model = m, mv = mover(m, A.AlienYaw), pos = pos, yaw = a, target = nil, idleUntil = os.clock() + rng:NextNumber(A.IdleSeconds[1], A.IdleSeconds[2]), y = if instant then 0 else A.HoverHeight, down = (i - 1) * 0.6 }
			moveTo(w.mv, CFrame.new(pos + Vector3.new(0, w.y, 0)) * CFrame.Angles(0, w.yaw, 0))
			m.Parent = folder
			table.insert(walkers, w)
		end
	end

	-- Phases: arriving -> landed (beam on, aliens float down and wander) -> leaving (aliens float up, beam off, ship flies away).
	local since, left = elapsed()
	local phase = "arriving"
	local phaseAt = os.clock()
	if left and left <= A.LeaveSeconds + UP then -- joined in the last seconds: the ship has already gone
		phase = "gone"
		ship:Destroy()
		beam:Destroy()
	elseif since and since >= A.ArriveSeconds then
		phase, phaseAt = "landed", os.clock() - A.ArriveSeconds
		setBeam(true, 0)
		spawnAliens(true)
	end
	local spin = 0
	local shipAt, leaveFrom = from, landed -- where the ship is (without its spin), and where its flight away starts
	local function moveShip(cf: CFrame)
		shipAt = cf
		moveTo(shipMv, cf * CFrame.Angles(0, spin, 0))
	end
	local conn: RBXScriptConnection? = nil
	local function finish()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		folder:Destroy()
	end
	local function beginLeave()
		if phase == "leaving" or phase == "gone" then
			return
		end
		phase, phaseAt = "leaving", os.clock()
		scene.phase = phase
		leaveFrom = shipAt
		if #walkers == 0 then -- still arriving: no aliens to collect, fly off from where it is
			phaseAt -= UP
		end
	end
	conn = RunService.Heartbeat:Connect(function(dt)
		if phase == "gone" then
			finish()
			return
		end
		local now = os.clock()
		local t = now - phaseAt
		spin += math.rad(A.SpinDegrees) * dt
		local bob = math.sin(now * math.pi * 2 / A.BobSeconds) * A.BobHeight
		local _, remaining = elapsed()
		if phase ~= "leaving" and remaining and remaining <= A.LeaveSeconds + UP then
			beginLeave()
			t = now - phaseAt
		end
		if phase == "arriving" then
			local k = smooth(t / A.ArriveSeconds)
			moveShip(from:Lerp(landed, k))
			if t >= A.ArriveSeconds then
				phase, phaseAt = "landed", now
				scene.phase = phase
				setBeam(true, 0.6)
				spawnAliens(false)
			end
		elseif phase == "landed" then
			moveShip(landed * CFrame.new(0, bob, 0))
			for _, w in walkers do
				if w.y > 0 then -- floating down the beam
					w.down -= dt
					if w.down <= 0 then
						w.y = math.max(0, w.y - dt * A.HoverHeight / UP)
					end
				elseif w.target then
					local to = w.target - w.pos
					local step = A.WalkSpeed * dt
					if to.Magnitude <= step then
						w.pos, w.target = w.target :: Vector3, nil
						w.idleUntil = now + rng:NextNumber(A.IdleSeconds[1], A.IdleSeconds[2])
					else
						w.pos += to.Unit * step
						w.yaw = math.atan2(-to.X, -to.Z)
					end
				elseif now >= w.idleUntil then
					local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(3, A.WanderRadius)
					w.target = spot + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
				end
				-- A small waddle while walking, a slow sway while idle.
				local walking = w.target ~= nil and w.y <= 0
				local tilt = if walking then math.sin(now * 10) * 0.12 else math.sin(now * 1.5) * 0.04
				local hop = if walking then math.abs(math.sin(now * 10)) * 0.25 else 0
				moveTo(w.mv, CFrame.new(w.pos + Vector3.new(0, w.y + hop, 0)) * CFrame.Angles(0, w.yaw, tilt))
			end
		elseif phase == "leaving" then
			if t < UP and #walkers > 0 then
				for _, w in walkers do
					w.y = math.min(A.HoverHeight, w.y + dt * A.HoverHeight / UP)
					moveTo(w.mv, CFrame.new(w.pos + Vector3.new(0, w.y, 0)) * CFrame.Angles(0, w.yaw, 0))
				end
				moveShip(landed * CFrame.new(0, bob, 0))
			else
				if #walkers > 0 then
					for _, w in walkers do
						w.model:Destroy()
					end
					table.clear(walkers)
					setBeam(false, 0.4)
					phaseAt = now - UP
					t = UP
					leaveFrom = shipAt
				end
				local k = math.clamp((t - UP) / A.LeaveSeconds, 0, 1)
				moveShip(leaveFrom:Lerp(away, k * k))
				if k >= 1 then
					phase = "gone"
					scene.phase = phase
					finish()
				end
			end
		end
	end)

	scene = {
		id = id,
		folder = folder,
		phase = phase,
		stop = function(immediate: boolean)
			if immediate then
				phase = "gone"
				scene.phase = phase
				finish()
				return
			end
			beginLeave()
		end,
	}
	return scene
end

local BUILDERS: { [string]: (string) -> Scene } = { volcano = volcano, alien = alien }

-- Starts, keeps or stops the scene to match the WorldEvent attribute. Returns the running scene, if any.
function WorldEventScenes.sync(): Scene?
	local id = workspace:GetAttribute("WorldEvent")
	local cur = current
	if cur and cur.id == id and cur.phase ~= "leaving" and cur.phase ~= "ending" and cur.phase ~= "gone" then
		return cur
	end
	if cur then
		cur.stop(false)
		current = nil
	end
	local build = if type(id) == "string" then BUILDERS[id] else nil
	if build then
		current = build(id)
	end
	return current
end

function WorldEventScenes.current(): Scene?
	return current
end

-- Every BasePart the scenes have in the world right now (the budget check in the spec).
function WorldEventScenes.partCount(): number
	local n = 0
	for _, f in workspace:GetChildren() do
		if f.Name == FOLDER then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") then
					n += 1
				end
			end
		end
	end
	return n
end

function WorldEventScenes.start()
	workspace:GetAttributeChangedSignal("WorldEvent"):Connect(WorldEventScenes.sync)
	SettingsApply.onChange(function()
		local cur = current
		if cur and cur.refresh then
			cur.refresh()
		end
	end)
	WorldEventScenes.sync()
end

return WorldEventScenes
