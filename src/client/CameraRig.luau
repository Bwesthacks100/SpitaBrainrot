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

function CameraRig.recover()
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
end

-- `getFocus` returns the world position to follow and the travel direction; reduced motion
-- uses a fixed side view with no FOV kick or lag.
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
			local pos, dir = getFocus()
			if not pos then
				return
			end
			local target = pos
			if reduced then
				cam.CFrame = CFrame.lookAt(target + Vector3.new(60, 18, 0), target)
				cam.FieldOfView = saved.fov
				return
			end
			smooth = if smooth then smooth:Lerp(target, 1 - math.exp(-8 * dt)) else target
			local back = -dir.Unit * 26
			cam.CFrame = CFrame.lookAt((smooth :: Vector3) + back + Vector3.new(0, 12, 0), target)
			boostFov = boostFov + (Config.Flight.FovBoost - boostFov) * (1 - math.exp(-3 * dt))
			cam.FieldOfView = saved.fov + boostFov
		end)
		if not ok then
			CameraRig.recover()
		end
	end)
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
			cam.CFrame = startCF:Lerp(target, a)
		end)
		if not ok then
			CameraRig.recover()
		end
	end)
end

return CameraRig
