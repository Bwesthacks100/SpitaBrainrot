--!strict
-- The Quantum look is the existing treadmill model in a dark navy body with neon rails; no extra marketplace assets.
local RS = game:GetService("ReplicatedStorage")
local Config = require(script.Parent:WaitForChild("Config"))
local QuantumVisual = {}

local BODY = Color3.fromRGB(34, 30, 70)
local NEON = Color3.fromRGB(70, 180, 220)

-- Paints a treadmill Visual; the first paint records each part's colour and material for restore().
function QuantumVisual.paint(model: Instance)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d:GetAttribute("QuantumColor") == nil then
				d:SetAttribute("QuantumColor", d.Color)
				d:SetAttribute("QuantumMaterial", d.Material.Name)
			end
			if d.Material == Enum.Material.Neon then
				d.Color = NEON
			elseif d.Transparency < 0.5 then
				d.Color, d.Material = BODY, Enum.Material.SmoothPlastic
			end
		end
	end
end

function QuantumVisual.restore(model: Instance)
	for _, d in model:GetDescendants() do
		local c = if d:IsA("BasePart") then d:GetAttribute("QuantumColor") else nil
		if c then
			d.Color, d.Material = c :: Color3, Enum.Material[d:GetAttribute("QuantumMaterial") :: string]
			d:SetAttribute("QuantumColor", nil)
			d:SetAttribute("QuantumMaterial", nil)
		end
	end
end

-- Two neon rails along the belt's long (X) edges. `belt` is the walkable Conveyor; rails sit on its top surface.
function QuantumVisual.rails(parent: Instance, belt: BasePart)
	for side = -1, 1, 2 do
		local rail = Instance.new("Part")
		rail.Name = "QuantumNeon"
		rail.Size = Vector3.new(belt.Size.X, 0.16, 0.16)
		rail.CFrame = belt.CFrame * CFrame.new(0, belt.Size.Y / 2 + 0.08, side * (belt.Size.Z / 2 - 0.15))
		rail.Color, rail.Material = NEON, Enum.Material.Neon
		rail.Anchored, rail.CanCollide, rail.CanTouch, rail.CanQuery = true, false, false, false
		rail.Parent = parent
	end
end

-- A painted, inert copy of the first treadmill look for the shop preview.
function QuantumVisual.create(): Model?
	local assets = RS:FindFirstChild("Assets")
	local library = assets and assets:FindFirstChild("Training")
	local pack = library and library:FindFirstChild(Config.Treadmill.Source)
	local source = pack and pack:FindFirstChild("Treadmill1", true)
	if not source or not source:IsA("Model") then return nil end
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		elseif not (d:IsA("Model") or d:IsA("Folder")) then d:Destroy() end
	end
	QuantumVisual.paint(model)
	local belt = model:FindFirstChild("Conveyor")
	if belt and belt:IsA("BasePart") then QuantumVisual.rails(model, belt) end
	model:PivotTo(CFrame.new())
	return model
end
return QuantumVisual
