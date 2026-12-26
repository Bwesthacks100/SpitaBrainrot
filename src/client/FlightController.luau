--!strict
-- Renders a ShotResult: stretching slime ball on a ballistic arc with trail, speed lines,
-- distance counter, splash and personal best. The shooter's own flight also drives the camera.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local Types = require(Shared:WaitForChild("Types"))

local ClientState = require(script.Parent:WaitForChild("ClientState"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local ChargeMeter = require(script.Parent:WaitForChild("ChargeMeter"))
local SpitStyle = require(script.Parent:WaitForChild("SpitStyle"))
local SpitAudio = require(script.Parent:WaitForChild("SpitAudio"))

local FlightController = {}

-- Generation of the newest own flight. Delayed callbacks (recover, hide, watchdog) act only if
-- their flight is still the newest, so a finished shot can never touch the next shot's camera.
local currentOwnFlight = 0

local function makeBall(color: Color3, reduced: boolean): (Part, Attachment)
	local b = Instance.new("Part")
	b.Name = "SlimeBall"
	b.Shape = Enum.PartType.Ball
	b.Size = Vector3.one * Config.Flight.BallSize
	b.Color = color
	b.Material = Enum.Material.Glass
	b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
	b.Parent = workspace

	local a0 = Instance.new("Attachment", b)
	a0.Position = Vector3.new(0, 1, 0)
	local a1 = Instance.new("Attachment", b)
	a1.Position = Vector3.new(0, -1, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.6
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = b

	if not reduced then
		-- Speed lines: thin side trails streaming behind the ball.
		for _, x in { -2.5, 2.5 } do
			local s0 = Instance.new("Attachment", b)
			s0.Position = Vector3.new(x, 0.3, 0)
			local s1 = Instance.new("Attachment", b)
			s1.Position = Vector3.new(x, -0.3, 0)
			local line = Instance.new("Trail")
			line.Attachment0, line.Attachment1 = s0, s1
			line.Lifetime = 0.35
			line.MinLength = 0
			line.Color = ColorSequence.new(Color3.new(1, 1, 1))
			line.Transparency = NumberSequence.new(0.3, 1)
			line.WidthScale = NumberSequence.new(1, 0)
			line.Parent = b
		end
	end
	local emitter = Instance.new("Attachment", b)
	return b, emitter
end

local function splash(at: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one
	p.Position = at
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color)
	e.Speed = NumberRange.new(15, 35)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Size = NumberSequence.new(1.6, 0)
	e.Acceleration = Vector3.new(0, -60, 0)
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	e:Emit(40)
	task.delay(2, function()
		p:Destroy()
	end)
end

function FlightController.play(result: Types.ShotResult)
	if not result.ok or not result.origin or not result.impact or not result.distance or not result.flightTime then
		return
	end
	SpitAudio.play(result.powerLevel, result.origin, result.power)
	local mine = result.userId == Players.LocalPlayer.UserId
	local reduced = mine and ClientState.reducedMotion
	local tier = Config.Tiers[result.tier :: Types.TierName]
	local origin, impact, distance = result.origin, result.impact, result.distance
	local apex = LaunchMath.apexHeight(distance)
	local duration = result.flightTime
	local myFlight = 0
	if mine then
		currentOwnFlight += 1
		myFlight = currentOwnFlight
	end
	local ball = makeBall(Color3.fromRGB(110, 235, 110), reduced)
	SpitStyle.decorate(ball, result.style, reduced) -- the shooter's equipped cosmetic

	local startedAt = os.clock()
	local lastPos = origin
	local dir = (impact - origin).Unit
	local conn: RBXScriptConnection
	local done = false

	local function finish()
		if done then
			return
		end
		done = true
		conn:Disconnect()
		ball:Destroy()
		splash(impact, tier.Color)
		SpitStyle.impact(impact, result.style, reduced)
		if mine then
			ChargeMeter.showCounter(("%d studs!  %s"):format(math.floor(distance + 0.5), tier.Label))
			if result.newBest then
				ChargeMeter.showBest("NEW PERSONAL BEST!")
			else
				ChargeMeter.showBest(("Best: %d"):format(math.floor((result.personalBest or 0) + 0.5)))
			end
			ClientState.bestDistance = result.personalBest or ClientState.bestDistance
			task.delay(0.8, function()
				if currentOwnFlight == myFlight and not ClientState.runCamera then
					CameraRig.recover(true) -- back to the normal camera, still facing down the alley (ASK-54)
				end
			end)
			task.delay(4, function()
				if currentOwnFlight == myFlight then
					ChargeMeter.showCounter(nil)
				end
			end)
		end
	end

	if mine then
		ChargeMeter.showCounter("0 studs")
		CameraRig.begin(function()
			return lastPos, dir
		end, reduced)
	end

	conn = RunService.RenderStepped:Connect(function()
		local t = (os.clock() - startedAt) / duration
		if t >= 1 then
			return finish()
		end
		local pos = LaunchMath.arcPoint(origin, impact, apex, t)
		local vel = pos - lastPos
		lastPos = pos
		if vel.Magnitude > 1e-4 then
			-- Stretch along travel direction, squash across it.
			local stretch = if reduced then 1 else 1 + (Config.Flight.StretchMax - 1) * math.sin(t * math.pi)
			local cf = CFrame.lookAt(pos, pos + vel)
			ball.CFrame = cf
			ball.Size = Vector3.new(1 / math.sqrt(stretch), 1 / math.sqrt(stretch), stretch) * Config.Flight.BallSize
		else
			ball.Position = pos
		end
		if mine then
			ChargeMeter.showCounter(("%d studs"):format(math.floor(distance * t)))
		end
	end)

	-- Watchdog: never leave the camera detached if the render loop stalls.
	task.delay(duration + 2, function()
		if not done then
			finish()
		end
		if mine and currentOwnFlight == myFlight and CameraRig.isActive() and not ClientState.runCamera then
			CameraRig.recover(true)
		end
	end)
end

return FlightController
