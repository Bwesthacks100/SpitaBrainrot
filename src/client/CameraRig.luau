--!strict
-- Follow camera for the player's own flight. recover() is idempotent and is called on every
-- exit path (landing, cancel, respawn, character reset, watchdog, error) so the camera can
-- never stay Scriptable.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local CameraRig = {}

local STEP = "SpitFollowCamera"
local active = false
local saved = { fov = 70 }
local follow: (() -> CFrame?)?
local boostFov = 0
local controlsOff = false

-- Controls come back through recover(), the one exit every path already calls.
function CameraRig.setControlsEnabled(on: boolean)
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if not module then
		return
	end
	pcall(function()
		local controls = (require(module :: ModuleScript) :: any):GetControls()
		if on then
			controls:Enable()
		else
			controls:Disable()
		end
	end)
	controlsOff = not on
end

function CameraRig.isActive(): boolean
	return active
end

function CameraRig.recover(faceAlley: boolean?)
	if controlsOff then
		CameraRig.setControlsEnabled(true)
	end
	local cam = workspace.CurrentCamera
	if active then
		pcall(function()
			RunService:UnbindFromRenderStep(STEP)
		end)
	end
	active = false
	follow = nil
	if cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = saved.fov
		local char = Players.LocalPlayer.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
	end
	if faceAlley then
		CameraRig.faceAlley()
	end
end

-- The flight camera's eye for a followed point (ASK-54): always behind it and above, along the alley's own axis
-- (Config.World.Forward), so it looks straight down the hallway. It never turns with the shot's direction and
-- reduced motion no longer swaps to a side view; it only drops the lag and the FOV kick.
function CameraRig.flightEye(follow: Vector3): Vector3
	local forward = Config.World.Forward
	local flat = Vector3.new(forward.X, 0, forward.Z)
	flat = if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(0, 0, -1)
	return follow - flat * 26 + Vector3.new(0, 12, 0)
end

-- Turns the normal (Custom) camera to look straight down the alley from behind the character, keeping the
-- player's zoom distance (ASK-54). Used when a launch pad charge starts and when the flight camera hands back, so
-- a shot never starts or ends in a side view. The default camera carries on from this orientation.
function CameraRig.faceAlley()
	local cam = workspace.CurrentCamera
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cam or not root or cam.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local forward = Config.World.Forward
	local flat = Vector3.new(forward.X, 0, forward.Z).Unit
	local focus = root.Position + Vector3.new(0, 1.5, 0)
	local dist = math.clamp((cam.CFrame.Position - cam.Focus.Position).Magnitude, 8, 40)
	cam.CFrame = CFrame.lookAt(focus - flat * dist * 0.94 + Vector3.new(0, dist * 0.34, 0), focus)
end

-- `getFocus` returns the world position to follow (and the travel direction, which the view ignores: it stays
-- on the alley axis). Reduced motion follows without lag or FOV kick.
function CameraRig.begin(getFocus: () -> (Vector3, Vector3)?, reduced: boolean)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if active then
		CameraRig.recover()
	end
	saved.fov = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	active = true
	boostFov = 0
	local smooth: Vector3? = nil
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function(dt)
		local ok = pcall(function()
			local pos = getFocus()
			if not pos then
				return
			end
			local target = pos
			if reduced then
				cam.CFrame = CFrame.lookAt(CameraRig.flightEye(target), target)
				cam.FieldOfView = saved.fov
				return
			end
			smooth = if smooth then smooth:Lerp(target, 1 - math.exp(-8 * dt)) else target
			cam.CFrame = CFrame.lookAt(CameraRig.flightEye(smooth :: Vector3), target)
			boostFov = boostFov + (Config.Flight.FovBoost - boostFov) * (1 - math.exp(-3 * dt))
			cam.FieldOfView = saved.fov + boostFov
		end)
		if not ok then
			CameraRig.recover()
		end
	end)
end

-- One frame of the cinematic move (ASK-54): eye and focus point each slide from the start view to the target
-- view, with the eye lifted over the top in the middle. A plain CFrame lerp between "down the hallway" and
-- "back toward home" swung the camera through a side view; this keeps the look in the hallway's own plane
-- whenever both views are, so the turn goes up and over instead of sideways.
function CameraRig.cinematicFrame(startCF: CFrame, target: CFrame, a: number): CFrame
	local reach = 30
	local eye = startCF.Position:Lerp(target.Position, a) + Vector3.new(0, math.sin(a * math.pi) * 18, 0)
	local focus = (startCF.Position + startCF.LookVector * reach):Lerp(target.Position + target.LookVector * reach, a)
	local flat = Vector3.new(focus.X - eye.X, 0, focus.Z - eye.Z)
	if flat.Magnitude < 0.05 then
		focus += target.LookVector * 0.1 -- never look exactly straight down (lookAt has no roll then)
	end
	return CFrame.lookAt(eye, focus)
end

-- Smooth move from the current view to `getTarget()` over `seconds`, then holds it. Scriptable
-- until recover() runs. Used for the cinematic move to the impact point.
function CameraRig.cinematic(getTarget: () -> CFrame?, seconds: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	if active then
		CameraRig.recover()
	end
	saved.fov = cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	active = true
	local startCF = cam.CFrame
	local t0 = os.clock()
	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, function()
		local ok = pcall(function()
			local target = getTarget()
			if not target then
				return
			end
			local a = math.clamp((os.clock() - t0) / seconds, 0, 1)
			a = a * a * (3 - 2 * a)
			cam.CFrame = if a >= 1 then target else CameraRig.cinematicFrame(startCF, target, a)
		end)
		if not ok then
			CameraRig.recover()
		end
	end)
end

return CameraRig
