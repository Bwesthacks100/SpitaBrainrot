--!strict
-- Builds an original creature Model from a roster entry's part recipe (WorldData). Every roster
-- entry yields a distinct silhouette: body, head, feature, legs and tail come from the recipe.
-- Parts only: no external asset ids, so there is nothing to license or to load.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldData = require(Shared:WaitForChild("WorldData"))

local CreatureModel = {}

local SHAPES: { [string]: Enum.PartType } = {
	Ball = Enum.PartType.Ball,
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
}

local function mk(model: Model, name: string, shape: string, size: Vector3, offset: Vector3, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = SHAPES[shape] or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = CFrame.new(offset)
	p.Parent = model
	return p
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 240, 80)),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 200, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 100, 255)),
})

-- Gives a built model its mutation's look (Config.MutationLooks). Normal (or unknown) changes nothing.
function CreatureModel.applyMutation(model: Model, mutation: string?)
	local look = if mutation then (Config.MutationLooks :: any)[mutation] else nil
	if not look then
		return
	end
	model:SetAttribute("Mutation", mutation)
	local body: BasePart? = nil
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "Eye" and d.Name ~= "Wheel" then
			d.Color = d.Color:Lerp(look.Color, look.Mix)
			d.Material = look.Material
			if d.Name == "Body" then
				body = d
			end
		end
	end
	if body and look.Rate > 0 then
		local e = Instance.new("ParticleEmitter")
		e.Name = "MutationShimmer"
		e.Color = if mutation == "Rainbow" then RAINBOW else ColorSequence.new(look.Color)
		e.Rate = look.Rate
		local sh = Config.MutationShimmer
		e.Lifetime = NumberRange.new(sh.LifeMin, sh.LifeMax)
		e.Speed = NumberRange.new(sh.SpeedMin, sh.SpeedMax)
		e.Size = NumberSequence.new(sh.Size, 0)
		e.LightEmission = 1
		e.SpreadAngle = Vector2.new(180, 180)
		e.Parent = body
	end
end

-- Y = 0 is the underside of the legs/wheels, which is also the model pivot.
function CreatureModel.build(entry: WorldData.Entry, mutation: string?): Model
	local r = entry.recipe
	local model = Instance.new("Model")
	model.Name = entry.name
	model:SetAttribute("CreatureId", entry.id)
	model:SetAttribute("Rarity", entry.rarity)
	model:SetAttribute("Idle", entry.idle) -- client CreatureAnimator animates models that carry this

	local color = Color3.fromHSV(r.hue, math.min(r.sat, 1), math.min(r.val, 1))
	local accent = Color3.fromHSV((r.hue + 0.5) % 1, 0.6, 0.95)
	local material = if entry.tier >= 7 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local s = 1.2 + 0.4 * r.bodyScale
	local legH = if r.legs == "wheels" then 0.9 else 1.2
	local bodyY = legH + s / 2

	local body = mk(model, "Body", r.body, if r.body == "Cylinder" then Vector3.new(s, s, s) else Vector3.new(s, s * 0.9, s * 1.2), Vector3.new(0, bodyY, 0), color, material)
	if r.body == "Cylinder" then
		body.CFrame = CFrame.new(0, bodyY, 0) * CFrame.Angles(0, 0, math.rad(90))
	end
	local headSize = s * 0.7
	local headY = bodyY + s / 2 + headSize * 0.35
	mk(model, "Head", r.head, Vector3.new(headSize, headSize, headSize), Vector3.new(0, headY, -s * 0.35), color, material)
	for _, sx in { -1, 1 } do
		mk(model, "Eye", "Ball", Vector3.new(0.3, 0.3, 0.3), Vector3.new(sx * headSize * 0.25, headY + headSize * 0.1, -s * 0.35 - headSize * 0.45), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	end

	local top = headY + headSize / 2
	if r.feature == "horns" then
		for _, sx in { -1, 1 } do
			mk(model, "Horn", "Cylinder", Vector3.new(0.9, 0.3, 0.3), Vector3.new(sx * headSize * 0.3, top + 0.3, -s * 0.35), accent, Enum.Material.SmoothPlastic).CFrame =
				CFrame.new(sx * headSize * 0.3, top + 0.3, -s * 0.35) * CFrame.Angles(0, 0, math.rad(90))
		end
	elseif r.feature == "ears" then
		for _, sx in { -1, 1 } do
			mk(model, "Ear", "Ball", Vector3.new(0.6, 0.8, 0.3), Vector3.new(sx * headSize * 0.4, top, -s * 0.35), accent, Enum.Material.SmoothPlastic)
		end
	elseif r.feature == "antenna" then
		mk(model, "Antenna", "Block", Vector3.new(0.12, 1.1, 0.12), Vector3.new(0, top + 0.5, -s * 0.35), accent, Enum.Material.SmoothPlastic)
		mk(model, "Bulb", "Ball", Vector3.new(0.4, 0.4, 0.4), Vector3.new(0, top + 1.15, -s * 0.35), accent, Enum.Material.Neon)
	elseif r.feature == "fins" then
		mk(model, "Fin", "Block", Vector3.new(0.12, 1.0, 0.9), Vector3.new(0, bodyY + s / 2 + 0.4, s * 0.1), accent, Enum.Material.SmoothPlastic)
	elseif r.feature == "crown" then
		mk(model, "Crown", "Cylinder", Vector3.new(0.35, 0.8, 0.8), Vector3.new(0, top + 0.15, -s * 0.35), Color3.fromRGB(255, 205, 60), Enum.Material.Neon).CFrame =
			CFrame.new(0, top + 0.15, -s * 0.35) * CFrame.Angles(0, 0, math.rad(90))
	end

	if r.legs == "wheels" then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				mk(model, "Wheel", "Cylinder", Vector3.new(0.3, 0.9, 0.9), Vector3.new(sx * s * 0.45, 0.45, sz * s * 0.4), Color3.fromRGB(40, 40, 50), Enum.Material.SmoothPlastic)
			end
		end
	else
		local rows = if r.legs == "four" then { -0.35, 0.35 } else { 0 }
		for _, sz in rows do
			for _, sx in { -1, 1 } do
				mk(model, "Leg", "Block", Vector3.new(0.4, legH, 0.4), Vector3.new(sx * s * 0.28, legH / 2, sz * s), accent, Enum.Material.SmoothPlastic)
			end
		end
	end
	if r.tail then
		mk(model, "Tail", "Ball", Vector3.new(0.5, 0.5, 1.1), Vector3.new(0, bodyY, s * 0.75), accent, Enum.Material.SmoothPlastic)
	end
	-- Parts are built around the origin with the feet at y = 0; the pivot stays there (no PrimaryPart),
	-- so PivotTo(CFrame) rests the lowest geometry exactly on that CFrame.
	model.WorldPivot = CFrame.new(0, 0, 0)
	CreatureModel.applyMutation(model, mutation)
	return model
end

-- Icon: a ViewportFrame showing the model (the catalog `icon` field resolves to this).
function CreatureModel.icon(entry: WorldData.Entry, mutation: string?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Icon_" .. entry.id
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(40, 40)
	local model = CreatureModel.build(entry, mutation)
	model.Parent = vp
	local _, size = model:GetBoundingBox()
	local cam = Instance.new("Camera")
	local h = size.Y / 2
	local dist = math.max(size.X, size.Y, size.Z) * 1.4 + 2
	cam.CFrame = CFrame.lookAt(Vector3.new(dist * 0.6, h + dist * 0.25, -dist), Vector3.new(0, h, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	return vp
end

-- Cheap check used by tests and the build step: the number of parts and the recipe signature.
function CreatureModel.describe(model: Model): (number, string?)
	return #model:GetChildren(), model:GetAttribute("CreatureId") :: string?
end

return CreatureModel
