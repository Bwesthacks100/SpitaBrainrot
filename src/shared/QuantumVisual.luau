--!strict
-- Audited static geometry only. Never loads marketplace assets at runtime.
local RS = game:GetService("ReplicatedStorage")
local QuantumVisual = {}
function QuantumVisual.create(): Model?
	local assets = RS:FindFirstChild("Assets")
	local training = assets and assets:FindFirstChild("Training")
	local source = training and training:FindFirstChild("Quantum")
	if not source or not source:IsA("Model") then return nil end
	local model = source:Clone()
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
		elseif not d:IsA("Model") then d:Destroy() end
	end
	model:PivotTo(CFrame.new())
	return model
end
return QuantumVisual
