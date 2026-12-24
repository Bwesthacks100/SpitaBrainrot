--!strict
-- Training feedback (ASK-47), all local and display only; the server decides every gain.
--  * Stations: the treadmill belt scrolls (the source's belt image as a top-face texture), the console screens and
--    the platform's glow trim take the tier's Look colour, brighter with its Grade, and the Look's source emitters
--    (Config.Training.Looks, dropped by the cleaner) are rebuilt at rates per graphics level times Grade / 5. Only
--    stations within FxDistance of the camera move or emit; reduced motion stops the belt and the particles.
--  * The player: the pack's run animation while the server says you stand on your treadmill (attribute "Training"),
--    "+N" popups for every TrainingGain (no bounce under reduced motion) and a small Speed / Power HUD on a station.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local T = Config.Training
local TrainingFx = {}
local SpitAudio = require(script.Parent:WaitForChild("SpitAudio"))
local SHOT = Config.TrainingShot

-- Cosmetic only: successful releases are broadcast by the server, including at the stat cap.
function TrainingFx.shot(shot: any)
	if type(shot) ~= "table" or typeof(shot.origin) ~= "Vector3" or typeof(shot.impact) ~= "Vector3" then return end
	local camera = workspace.CurrentCamera
	if camera and (camera.CFrame.Position - shot.origin).Magnitude > SHOT.ShotViewDistance then return end
	local ball = Instance.new("Part")
	ball.Name = "TrainingSpit"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * SHOT.ShotBallSize
	ball.Color = SHOT.ShotColor
	ball.Material = Enum.Material.Neon
	ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery = true, false, false, false
	ball.Position = shot.origin
	ball.Parent = workspace
	SpitAudio.play(shot.powerLevel, shot.origin)
	local started = os.clock()
	local duration = math.clamp(tonumber(shot.duration) or SHOT.ShotSeconds, 0.1, 1)
	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function()
		local t = math.clamp((os.clock() - started) / duration, 0, 1)
		ball.Position = shot.origin:Lerp(shot.impact, t) + Vector3.new(0, SHOT.ShotArc * t * (1 - t), 0)
		if t >= 1 then
			connection:Disconnect()
			ball.Name = "TrainingImpact"
			ball.Size = Vector3.one * SHOT.ShotImpactSize
			task.delay(SHOT.ShotImpactSeconds, function() ball:Destroy() end)
		end
	end)
end
local started = false

-- Latest TrainingSync (also read by ShopClient's tier panel).
TrainingFx.snapshot = {} :: { [string]: any }
local listeners: { () -> () } = {}

-- Rebirths behind the training multiplier, from the snapshot.
function TrainingFx.rebirths(): number
	return TrainingFx.snapshot.rebirths or 0
end

function TrainingFx.onSnapshot(fn: () -> ())
	table.insert(listeners, fn)
end

type Station = { model: Model, belt: Texture?, emitters: { { emitter: ParticleEmitter, rates: { number } } }, grade: number, look: number }
local stations: { [Model]: Station } = {}

local function lookOf(n: number): any
	return T.Looks[math.clamp(n, 1, #T.Looks)]
end

local function clearFx(st: Station)
	for _, e in st.emitters do
		e.emitter.Parent:Destroy()
	end
	table.clear(st.emitters)
	local glow = st.model:FindFirstChild("TrainingGlow")
	if glow then
		glow:Destroy()
	end
	-- The belt texture lives on the Visual's Conveyor, which survives a grade change: destroy it (and any stray copy)
	-- so a redress never stacks a second, stationary texture under the scrolling one.
	if st.belt then
		st.belt:Destroy()
	end
	for _, d in st.model:GetDescendants() do
		if d.Name == "TrainingBelt" and d:IsA("Texture") then
			d:Destroy()
		end
	end
	st.belt = nil
end

-- Rebuilds one station's effects for its current Look and Grade.
local function dress(st: Station)
	clearFx(st)
	local model = st.model
	local visual = model:FindFirstChild("Visual")
	local hitbox = model:FindFirstChild("Hitbox") :: BasePart?
	if not (visual and hitbox) then
		return
	end
	st.look = (model:GetAttribute("Look") :: number?) or 1
	st.grade = (model:GetAttribute("Grade") :: number?) or 1
	local look = lookOf(st.look)
	local glowColour = Color3.new(0.12, 0.12, 0.16):Lerp(look.Glow, 0.4 + 0.12 * st.grade)
	if model:GetAttribute("Track") == "Treadmill" then
		local belt = visual:FindFirstChild("Conveyor") :: BasePart?
		if belt then
			local tex = Instance.new("Texture")
			tex.Name = "TrainingBelt"
			tex.Texture = T.BeltTexture
			tex.Face = Enum.NormalId.Top
			tex.StudsPerTileU, tex.StudsPerTileV = 3, belt.Size.Z
			tex.Transparency = 0.5
			tex.Parent = belt
			st.belt = tex
		end
		for _, d in visual:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Screen" then
				d.Color = glowColour
			end
		end
	else
		-- The platform has one model: its four looks are a glow trim around the lane, brighter per grade.
		local trim = Instance.new("Part")
		trim.Name = "TrainingGlow"
		trim.Anchored, trim.CanCollide, trim.CanTouch, trim.CanQuery, trim.CastShadow = true, false, false, false, false
		trim.Material = Enum.Material.Neon
		trim.Color = glowColour
		trim.Transparency = 0.55 - 0.07 * st.grade
		trim.Size = Vector3.new(hitbox.Size.X + 0.8, 0.1, hitbox.Size.Z + 0.8)
		trim.CFrame = hitbox.CFrame * CFrame.new(0, -hitbox.Size.Y / 2 - T.PlatformDeck + 0.06, 0)
		trim.Parent = model
	end
	for i, spec in look.Emitters do
		local holder = Instance.new("Part")
		holder.Name = "TrainingFx" .. i
		holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
		holder.Transparency = 1
		holder.Size = Vector3.new(hitbox.Size.X, 0.2, hitbox.Size.Z)
		holder.CFrame = hitbox.CFrame * CFrame.new(0, -hitbox.Size.Y / 2 + 0.3, 0)
		holder.Parent = model
		local e = Instance.new("ParticleEmitter")
		e.Texture = spec.Texture
		e.Shape = Enum.ParticleEmitterShape.Box
		e.EmissionDirection = Enum.NormalId.Top
		e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
		e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, spec.Size), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.2), NumberSequenceKeypoint.new(1, 1) })
		e.Color = ColorSequence.new(spec.Color)
		e.LightEmission = spec.LightEmission
		e.LockedToPart = true
		e.Rate = 0
		e.Enabled = false
		e.Parent = holder
		table.insert(st.emitters, { emitter = e, rates = spec.Rates })
	end
end

local function add(model: Instance)
	if not (model:IsA("Model") and model:GetAttribute("Track")) or stations[model] then
		return
	end
	local st: Station = { model = model, belt = nil, emitters = {}, grade = 1, look = 1 }
	stations[model] = st
	model:WaitForChild("Hitbox", 10)
	dress(st)
	-- A new tier swaps the Visual (new look) or only the attributes (new grade).
	model.ChildAdded:Connect(function(c)
		if c.Name == "Visual" then
			task.defer(dress, st)
		end
	end)
	model:GetAttributeChangedSignal("Grade"):Connect(function()
		task.defer(dress, st)
	end)
end

local function near(model: Model): boolean
	local cam = workspace.CurrentCamera
	local hb = model:FindFirstChild("Hitbox") :: BasePart?
	return cam ~= nil and hb ~= nil and (cam.CFrame.Position - hb.Position).Magnitude <= T.FxDistance
end

local function refreshEmitters()
	local g = ClientState.graphics
	for _, st in stations do
		local on = near(st.model) and not ClientState.reducedMotion
		for _, entry in st.emitters do
			entry.emitter.Rate = (entry.rates[g] or 0) * st.grade / 5
			entry.emitter.Enabled = on and entry.emitter.Rate > 0
			if not entry.emitter.Enabled then
				entry.emitter:Clear()
			end
		end
	end
end

-- ---- the player: animation, popups, HUD ----

local gui: ScreenGui
local popupArea: Frame
local hud: TextLabel
local track: AnimationTrack? = nil

local function stopRun()
	if track then
		track:Stop(0.2)
		track = nil
	end
end

local function playRun()
	local char = Players.LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if not animator or track then
		return
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. T.RunAnimation
	local ok, t = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if ok and t then
		t.Priority = Enum.AnimationPriority.Action
		t.Looped = true
		t:Play(0.2)
		t:AdjustSpeed(T.AnimationSpeed)
		track = t
	end
end

-- One decimal for small gains (a Weak hit adds 1.4), grouped thousands for big totals.
local function fmt(n: number): string
	local r = math.floor(n * 10 + 0.5) / 10
	if r >= 1000 then
		return UiKit.fmt(r)
	end
	return if r % 1 == 0 then tostring(math.floor(r)) else ("%.1f"):format(r)
end

local function refreshHud()
	local on = Players.LocalPlayer:GetAttribute("Training")
	local d = on and TrainingFx.snapshot[on]
	hud.Visible = d ~= nil
	if d then
		if on == "Treadmill" then
			hud.Text = ("SPEED %s / %s   +%s per second   Treadmill T%d"):format(fmt(d.stat), fmt(d.cap), fmt(d.gain), d.tier)
		else
			hud.Text = ("POWER %s / %s   +%s per Great hit   Spit Platform T%d"):format(fmt(d.stat), fmt(d.cap), fmt(d.gain), d.tier)
		end
	end
end

local function popup(text: string, colour: Color3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.2 + math.random() * 0.6, 0.2 + math.random() * 0.6)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = colour
	t.TextStrokeTransparency = 0
	t.Text = text
	t.Parent = popupArea
	local full = UDim2.fromScale(0.3, 0.3)
	if ClientState.reducedMotion then
		-- Calm: no bounce or growth, a short fade.
		t.Size = full
		TweenService:Create(t, TweenInfo.new(T.PopupSeconds), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.delay(T.PopupSeconds, function()
			t:Destroy()
		end)
		return
	end
	t.Size = UDim2.fromScale(0, 0)
	TweenService:Create(t, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = full }):Play()
	task.delay(T.PopupSeconds, function()
		local out = TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.fromScale(0, 0) })
		out.Completed:Once(function()
			t:Destroy()
		end)
		out:Play()
	end)
end

local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpitTraining" -- its own name: no clash with the pack's GUI
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	popupArea = Instance.new("Frame")
	popupArea.Name = "PopupArea"
	popupArea.BackgroundTransparency = 1
	popupArea.AnchorPoint = Vector2.new(0.5, 0.5)
	popupArea.Position = UDim2.fromScale(0.5, 0.42)
	popupArea.Size = UDim2.fromOffset(260, 160)
	popupArea.Parent = gui
	hud = Instance.new("TextLabel")
	hud.Name = "TrainingHud"
	-- Below the character and above the charge meter, clear of the guide card and banners at the top.
	hud.AnchorPoint = Vector2.new(0.5, 1)
	hud.Position = UDim2.fromScale(0.5, 0.74)
	hud.Size = UDim2.new(0.9, 0, 0, 30)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 30)
	limit.Parent = hud
	hud.BackgroundColor3 = Color3.fromRGB(30, 28, 55)
	hud.BackgroundTransparency = 0.25
	hud.Font = Enum.Font.FredokaOne
	hud.TextSize = 18
	hud.TextColor3 = Color3.new(1, 1, 1)
	hud.TextStrokeTransparency = 0.4
	hud.Visible = false
	hud.Parent = gui
	Instance.new("UICorner", hud)
end

function TrainingFx.start()
	if started then
		return
	end
	started = true
	Remotes.get("TrainingShot").OnClientEvent:Connect(TrainingFx.shot)
	buildGui()
	local player = Players.LocalPlayer
	local function onTraining()
		if player:GetAttribute("Training") == "Treadmill" then
			playRun()
		else
			stopRun()
		end
		refreshHud()
	end
	player:GetAttributeChangedSignal("Training"):Connect(onTraining)
	player.CharacterAdded:Connect(function()
		track = nil -- the old Animator went with the old character
		task.defer(onTraining)
	end)
	Remotes.get("TrainingSync").OnClientEvent:Connect(function(s: any)
		if type(s) ~= "table" then
			return
		end
		TrainingFx.snapshot = s
		refreshHud()
		for _, fn in listeners do
			task.spawn(fn)
		end
	end)
	Remotes.get("TrainingGain").OnClientEvent:Connect(function(trackName: string, added: number, _total: number, chargeTier: string?)
		if type(added) ~= "number" or added <= 0 then
			return
		end
		local tier = chargeTier and (Config.Tiers :: any)[chargeTier]
		popup(("+%s %s"):format(fmt(added), if trackName == "Treadmill" then "SPEED" else "POWER"), if tier then tier.Color else Color3.fromRGB(120, 230, 255))
	end)
	local bases = workspace:WaitForChild("Bases")
	bases.DescendantAdded:Connect(function(d)
		task.spawn(add, d)
	end)
	for _, d in bases:GetDescendants() do
		task.spawn(add, d)
	end
	RunService.Heartbeat:Connect(function(dt)
		if ClientState.reducedMotion then
			return
		end
		for _, st in stations do
			local belt = st.belt
			if belt and near(st.model) then
				local speed = T.BeltSpeed * (if st.look >= 4 then 2 else 1)
				belt.OffsetStudsU = (belt.OffsetStudsU + speed * math.min(dt, 0.1)) % belt.StudsPerTileU
			end
		end
	end)
	SettingsApply.onChange(refreshEmitters)
	task.spawn(function()
		while true do
			refreshEmitters()
			task.wait(0.5)
		end
	end)
	Remotes.get("TrainingRequest"):FireServer("sync")
	onTraining()
end

return TrainingFx
