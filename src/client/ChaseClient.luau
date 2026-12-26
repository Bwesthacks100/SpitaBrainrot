--!strict
-- Client side of a run: reacts to RunState / RunSync from the server. Reveal gets the rarity
-- effect, the cinematic camera move and the carry pose; Escape hands controls and camera back
-- and drives the HUD; Resolved plays the dissolve / squash. Nothing here decides an outcome.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local Types = require(Shared:WaitForChild("Types"))

local ClientState = require(script.Parent:WaitForChild("ClientState"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local ChaseHud = require(script.Parent:WaitForChild("ChaseHud"))
local WallVisual = require(script.Parent:WaitForChild("WallVisual"))

local ChaseClient = {}

local player = Players.LocalPlayer
local current: Types.RunState? = nil -- own run in Escape
local correction = 0
local stepConn: RBXScriptConnection? = nil
local claimed = false
local countdownRun = 0 -- runId whose countdown is on screen; 0 cancels it
local savedArms: { [Motor6D]: CFrame } = {}

local function character(): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	return char, char and char:FindFirstChild("HumanoidRootPart") :: BasePart?, char and char:FindFirstChildOfClass("Humanoid")
end

-- Auto-carry pose: both arms raised to hold the creature above the head (local, cosmetic).
local function carryPose(on: boolean)
	if not on then
		for m, c0 in savedArms do
			if m.Parent then
				m.C0 = c0
			end
		end
		table.clear(savedArms)
		return
	end
	local char = character()
	if not char then
		return
	end
	for _, name in { "RightShoulder", "LeftShoulder" } do
		local m = char:FindFirstChild(name, true)
		if m and m:IsA("Motor6D") and not savedArms[m] then
			savedArms[m] = m.C0
			m.C0 = m.C0 * CFrame.Angles(0, 0, if name == "RightShoulder" then math.rad(160) else math.rad(-160))
		end
	end
end

local function burst(at: Vector3, color: Color3, rarity: string)
	local index = 1
	for i, entry in Config.Rarity do
		if entry.Name == rarity then
			index = i
			break
		end
	end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.Position = at
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.Speed = NumberRange.new(10, 30 + index * 4)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Size = NumberSequence.new(1.2 + index * 0.1, 0)
	e.LightEmission = 1
	e.Rate = 0
	e.Parent = p
	e:Emit(20 + index * 12) -- higher rarity, bigger burst
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, 12 + index * 3, 3
	light.Parent = p
	task.delay(2.5, function()
		p:Destroy()
	end)
end

local function splat(at: Vector3, color: Color3)
	local d = Instance.new("Part")
	d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
	d.Shape = Enum.PartType.Cylinder
	d.Size = Vector3.new(0.3, 1, 1)
	d.Color = color
	d.Material = Enum.Material.Glass
	d.CFrame = CFrame.new(at.X, 1.2, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	d.Parent = workspace
	local grow = Vector3.new(0.3, 9, 9)
	local t0 = os.clock()
	local c: RBXScriptConnection
	c = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - t0) / 0.3, 0, 1)
		d.Size = Vector3.new(0.3, 1, 1):Lerp(grow, a)
		if a >= 1 then
			c:Disconnect()
		end
	end)
	task.delay(Config.Chase.CaptureSeconds + 1.5, function()
		d:Destroy()
	end)
end

local function stopStep()
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- Fully back to normal: camera, controls, pose, HUD. Called on every run exit.
function ChaseClient.reset()
	stopStep()
	current = nil
	claimed = false
	countdownRun = 0
	ClientState.runCamera = false
	carryPose(false)
	local _, _, hum = character()
	ChaseHud.reset(hum)
	CameraRig.recover()
end

local function wallNow(st: Types.RunState): number
	local t = Workspace:GetServerTimeNow() - (st.startedAt or 0)
	return ChaseMath.wallPos(st.wallStart or 0, st.wallSpeed or 0, t) + correction
end

local function startEscape(st: Types.RunState)
	ClientState.runCamera = false
	CameraRig.recover() -- Custom camera and controls back for the run home
	current, correction, claimed = st, 0, false
	ChaseHud.startEscape()
	stopStep()
	stepConn = RunService.RenderStepped:Connect(function()
		local cur = current
		local _, root, hum = character()
		local cam = workspace.CurrentCamera
		if not cur or not root or not cam then
			return
		end
		local home = ChaseMath.home()
		local s = ChaseMath.alongAlley(root.Position, home, Config.World.Forward)
		local look = cam.CFrame.LookVector
		ChaseHud.update(s, wallNow(cur), cur.landing or 0, home - root.Position, Vector3.new(look.X, 0, look.Z), ClientState.reducedMotion or not ClientState.shake, hum)
		-- Ask the server to re-check once home. The claim proves nothing; it only skips one frame.
		if not claimed and s <= 0 then
			claimed = true
			Remotes.get("RunFinishClaim"):FireServer(cur.runId)
		end
	end)
end

local function onRunState(st: Types.RunState)
	local mine = st.userId == player.UserId
	if st.phase == "Escape" then
		if mine then
			startEscape(st)
		end
		WallVisual.spawn(st)
		return
	end
	if st.phase == "Resolved" then
		WallVisual.remove(st.userId, st.outcome == "success")
		if not mine then
			return
		end
		local _, root, hum = character()
		stopStep()
		current = nil
		countdownRun = 0
		ChaseHud.stopEscape(hum)
		carryPose(false)
		if st.outcome == "success" then
			if root then
				burst(root.Position + Vector3.new(0, 4, 0), (Config.RarityStyle :: any)[st.rarity or "Common"].Color, st.rarity or "Common")
			end
			ChaseHud.success(st, ClientState.reducedMotion)
		elseif st.outcome == "captured" then
			if root then
				splat(root.Position, (Config.RarityStyle :: any)[st.rarity or "Common"].Color)
			end
			ChaseHud.captured(st, ClientState.reducedMotion)
		else
			ChaseHud.reset(hum)
		end
		-- Camera and controls return even when the run was aborted (death, reset, disconnect).
		ClientState.runCamera = false
		CameraRig.recover()
		return
	end
	if st.phase == "Reveal" then
		WallVisual.spawn(st) -- the wall waits behind the landing point, held until RUN
	end
	if not mine then
		return
	end
	if st.phase == "Reveal" then
		ClientState.runCamera = true
		carryPose(true)
		local style = (Config.RarityStyle :: any)[st.rarity or "Common"]
		local at = (st.impact or Vector3.zero) + Vector3.new(0, 3, 0)
		burst(at + Vector3.new(0, 3, 0), style.Color, st.rarity or "Common")
		ChaseHud.reveal(st, ClientState.reducedMotion)
		local home = ChaseMath.home()
		CameraRig.cinematic(function()
			local _, root = character()
			local p = if root then root.Position else at
			-- Behind the runner (farther from home), looking straight up the hallway toward home (ASK-54: along the
			-- alley axis, not angled at the pad's centre).
			local eye = p + Config.World.Forward * 22 + Vector3.new(0, 10, 0)
			return CFrame.lookAt(eye, Vector3.new(p.X, p.Y + 4, home.Z))
		end, if ClientState.reducedMotion then 0.05 else Config.Chase.CinematicSeconds)
		-- After cinematic(): it recovers an active flight camera first, which would re-enable controls.
		CameraRig.setControlsEnabled(false)
	elseif st.phase == "Countdown" then
		task.spawn(function()
			local runId = st.runId
			countdownRun = runId
			local runAt = st.startedAt or 0
			local shown = 0
			while Workspace:GetServerTimeNow() < runAt do
				local left = math.ceil(runAt - Workspace:GetServerTimeNow())
				if left ~= shown and left >= 1 and left <= Config.Chase.CountdownSeconds then
					shown = left
					ChaseHud.countdown(tostring(left))
				end
				task.wait(0.05)
				if countdownRun ~= runId then
					return -- run ended or reset while counting
				end
			end
			ChaseHud.countdown("RUN!")
		end)
	end
end

function ChaseClient.start()
	ChaseHud.onPlace(function(itemId: string)
		Remotes.get("PlaceCreature"):FireServer(itemId)
	end)
	Remotes.get("PlaceResult").OnClientEvent:Connect(function(itemId: string, ok: boolean, reason: string?)
		ChaseHud.placed(itemId, ok, reason)
	end)
	ChaseHud.onEquipBest(function()
		Remotes.get("EconomyRequest"):FireServer("equipBest")
	end)
	Remotes.get("EconomyReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any)
		if action == "equipBest" then
			ChaseHud.equippedBest(ok, reason, if ok and type(data) == "table" then data.placed else nil)
		end
	end)
	Remotes.get("RunState").OnClientEvent:Connect(onRunState)
	Remotes.get("RunSync").OnClientEvent:Connect(function(sync: Types.RunSync)
		local cur = current
		if cur and cur.runId == sync.runId then
			local estimate = ChaseMath.wallPos(cur.wallStart or 0, cur.wallSpeed or 0, sync.serverTime - (cur.startedAt or 0))
			correction = sync.wallS - estimate
			WallVisual.sync(cur.userId, sync.wallS, sync.serverTime)
		end
	end)
end

return ChaseClient
