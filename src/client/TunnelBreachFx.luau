--!strict
-- Plays the burst where the server says a spit blew a hole in the Crystal Caves roof (server/TunnelBreach).
-- Explosion 10248927232 recreated with our own emitters (Config.TunnelBreach): each bursts once, its count set
-- by the graphics level; with reduced motion only a quiet puff of ice dust and falling chunks, with no fire,
-- shockwave or light. No shake, no sound, nothing collidable, touchable or queryable.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local B = Config.TunnelBreach
local TunnelBreachFx = {}

local function numbers(points)
	local keys = {}
	for _, point in points do table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2])) end
	return NumberSequence.new(keys)
end
local function colours(points)
	local keys = {}
	for _, point in points do table.insert(keys, ColorSequenceKeypoint.new(point[1], point[2])) end
	return ColorSequence.new(keys)
end

-- Returns the burst's carrier part (destroyed after its longest particle), or nil when skipped.
function TunnelBreachFx.burst(at: Vector3): BasePart?
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - at).Magnitude > B.Distance then
		return nil
	end
	local reduced, level = ClientState.reducedMotion, ClientState.graphics
	local folder = workspace:FindFirstChild("LocalTunnelBreaches")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "LocalTunnelBreaches"
		folder.Parent = workspace
	end
	local p = Instance.new("Part")
	p.Name = "Breach"
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 2
	p.CFrame = CFrame.new(at)
	p.Parent = folder
	local longest = 0
	for _, spec in B.Emitters do
		local count = if reduced then spec.Reduced else spec.Counts[level] or 0
		if count > 0 then
			local e = Instance.new("ParticleEmitter")
			e.Name = spec.Name
			e:SetAttribute("SourceModelId", B.Source)
			e.Texture = spec.Texture
			e.EmissionDirection = Enum.NormalId[spec.Direction]
			e.Lifetime = NumberRange.new(spec.Life[1], spec.Life[2])
			e.Speed = NumberRange.new(spec.Speed[1], spec.Speed[2])
			e.SpreadAngle = Vector2.new(spec.Spread[1], spec.Spread[2])
			e.Acceleration = Vector3.new(0, spec.Rise, 0)
			e.Drag = spec.Drag
			e.Size = numbers(spec.Size)
			e.Transparency = numbers(spec.Transparency)
			e.Color = colours(spec.Color)
			e.LightEmission = spec.LightEmission
			e.LightInfluence = spec.LightInfluence
			e.Rotation = NumberRange.new(0, 360)
			-- Reduced motion keeps the chunks, spinning slowly.
			e.RotSpeed = if reduced then NumberRange.new(0, 60) else NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
			e.ZOffset = 0
			e.Rate = 0
			e.Enabled = false
			e.Parent = p
			e:Emit(count)
			e:SetAttribute("Emitted", count)
			longest = math.max(longest, spec.Life[2])
		end
	end
	-- A short glow, only without reduced motion and from graphics level 2.
	if not reduced and level >= 2 then
		local light = Instance.new("PointLight")
		light.Brightness = B.Light.Brightness
		light.Range = B.Light.Range
		light.Color = B.Light.Color
		light.Parent = p
		TweenService:Create(light, TweenInfo.new(B.Light.Seconds), { Brightness = 0 }):Play()
		longest = math.max(longest, B.Light.Seconds)
	end
	task.delay(longest + 0.5, function()
		p:Destroy()
	end)
	return p
end

function TunnelBreachFx.start()
	Remotes.get("TunnelBreach").OnClientEvent:Connect(function(at: any)
		if typeof(at) == "Vector3" then
			TunnelBreachFx.burst(at)
		end
	end)
end

return TunnelBreachFx
