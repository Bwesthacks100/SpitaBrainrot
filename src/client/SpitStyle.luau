--!strict
-- Renders the equipped spit cosmetic (WorldData.spitStyles): ball material and colour, trail, aura
-- particles and impact effect. Purely visual; the server only stores which style is equipped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldData = require(Shared:WaitForChild("WorldData"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local SpitStyle = {}

type Look = { material: Enum.Material, rate: number, size: number, speed: number, life: number, gravity: number, rainbow: boolean?, shape: string?, trailLife: number? }

-- Trail kind -> aura particle look.
local LOOKS: { [string]: Look } = {
	plain = { material = Enum.Material.Glass, rate = 6, size = 0.6, speed = 2, life = 0.5, gravity = 0 },
	drip = { material = Enum.Material.Glass, rate = 18, size = 0.8, speed = 1, life = 0.8, gravity = -25 },
	bubbles = { material = Enum.Material.SmoothPlastic, rate = 14, size = 1.1, speed = 3, life = 1.1, gravity = 6 },
	flame = { material = Enum.Material.Neon, rate = 40, size = 1.4, speed = 5, life = 0.5, gravity = 14 },
	frost = { material = Enum.Material.Ice, rate = 22, size = 0.7, speed = 3, life = 0.8, gravity = -4 },
	sparks = { material = Enum.Material.Neon, rate = 40, size = 0.35, speed = 14, life = 0.3, gravity = 0 },
	fumes = { material = Enum.Material.Glass, rate = 20, size = 1.6, speed = 2, life = 1.2, gravity = 5 },
	glitter = { material = Enum.Material.Metal, rate = 35, size = 0.4, speed = 6, life = 0.9, gravity = -6 },
	ribbon = { material = Enum.Material.Neon, rate = 30, size = 0.9, speed = 4, life = 0.8, gravity = 0, rainbow = true },
	stars = { material = Enum.Material.Neon, rate = 26, size = 0.7, speed = 5, life = 1.0, gravity = 0 },
	swirl = { material = Enum.Material.ForceField, rate = 30, size = 1.2, speed = 8, life = 0.7, gravity = 0 },
	aurora = { material = Enum.Material.Neon, rate = 36, size = 1.2, speed = 5, life = 1.0, gravity = 3, rainbow = true },
	comet = { material = Enum.Material.Neon, rate = 34, size = 1.0, speed = 2, life = 1.4, gravity = 0, trailLife = 2.5 }, -- long streak: the ball Trail lives 2.5x longer
	pixel = { material = Enum.Material.SmoothPlastic, rate = 22, size = 0.55, speed = 4, life = 0.7, gravity = -3, shape = "block" },
	petals = { material = Enum.Material.SmoothPlastic, rate = 16, size = 0.9, speed = 2, life = 1.6, gravity = -5, shape = "petal" },
	candy = { material = Enum.Material.SmoothPlastic, rate = 18, size = 1.0, speed = 3, life = 1.0, gravity = 5, shape = "bubble" },
}

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 90)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 220, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 110, 255)),
})

-- Shaped sprites (square pixels, flat petals, round pastel bubbles): the engine's default particle texture is a soft
-- dot and the project loads no art by id, so these kinds spawn tiny parts that drift and fade out.
local MAX_SPRITES = 40 -- alive at once per ball, whatever the rate

local function spawnSprites(ball: Part, style: WorldData.SpitStyle, look: Look, rate: number)
	if rate <= 0 then
		return
	end
	local alive = 0
	task.spawn(function()
		while ball.Parent do
			if alive < MAX_SPRITES then
				alive += 1
				local p = Instance.new("Part")
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Material = look.material
				p.Color = if look.shape == "bubble" and math.random() < 0.5 then style.accent else style.color
				local sz = look.size * (0.7 + math.random() * 0.5)
				if look.shape == "block" then
					p.Shape, p.Size = Enum.PartType.Block, Vector3.new(sz, sz, sz)
				elseif look.shape == "petal" then
					p.Shape, p.Size = Enum.PartType.Ball, Vector3.new(sz, sz * 0.15, sz * 0.6) -- a flat oval
				else
					p.Shape, p.Size = Enum.PartType.Ball, Vector3.new(sz, sz, sz)
					p.Transparency = 0.25
				end
				local drift = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * look.speed
				local from = ball.CFrame * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
				p.CFrame = from
				p.Parent = workspace
				local tw = game:GetService("TweenService"):Create(p, TweenInfo.new(look.life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = from + drift + Vector3.new(0, look.gravity * 0.1, 0), Transparency = 1, Size = p.Size * 0.3,
				})
				tw.Completed:Connect(function()
					alive -= 1
					p:Destroy()
				end)
				tw:Play()
			end
			task.wait(1 / rate)
		end
	end)
end

function SpitStyle.find(id: string?): WorldData.SpitStyle
	for _, s in WorldData.spitStyles do
		if s.id == id then
			return s
		end
	end
	return WorldData.spitStyles[1]
end

-- Restyles the ball made by FlightController (colour, material, trail colours, aura particles).
function SpitStyle.decorate(ball: Part, id: string?, reduced: boolean)
	local style = SpitStyle.find(id)
	local look = LOOKS[style.trail] or LOOKS.plain
	ball.Color = style.color
	ball.Material = look.material
	for _, d in ball:GetChildren() do
		if d:IsA("Trail") and d.Color.Keypoints[1].Value ~= Color3.new(1, 1, 1) then
			d.Color = if look.rainbow then RAINBOW else ColorSequence.new(style.color, style.accent)
			if look.trailLife then
				d.Lifetime = if reduced then d.Lifetime else d.Lifetime * look.trailLife -- reduced motion keeps the plain length
			end
		end
	end
	local rate = (if reduced then look.rate * 0.4 else look.rate) * (if ClientState.graphics <= 1 then 0.25 else 1) -- Graphics: Low
	if look.shape then
		spawnSprites(ball, style, look, rate)
		return
	end
	local e = Instance.new("ParticleEmitter")
	e.Name = "Aura"
	e.Color = if look.rainbow then RAINBOW else ColorSequence.new(style.color, style.accent)
	e.Rate = rate
	e.Size = NumberSequence.new(look.size, 0)
	e.Speed = NumberRange.new(look.speed * 0.5, look.speed)
	e.Lifetime = NumberRange.new(look.life * 0.6, look.life)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, look.gravity, 0)
	e.LightEmission = if look.material == Enum.Material.Neon then 1 else 0.3
	e.Parent = ball
end

-- Impact effect: a ring of the style's colours and more particles for the grander styles.
function SpitStyle.impact(at: Vector3, id: string?, reduced: boolean)
	local style = SpitStyle.find(id)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch = true, false, false, false
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = style.accent
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.2
	ring.Parent = workspace
	if reduced then
		ring.Size = Vector3.new(0.3, 12, 12)
		ring.Transparency = 0.6
		task.delay(0.6, function()
			ring:Destroy()
		end)
		return
	end
	local TweenService = game:GetService("TweenService")
	local tw = TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, 26, 26), Transparency = 1 })
	tw:Play()
	tw.Completed:Connect(function()
		ring:Destroy()
	end)
end

return SpitStyle
