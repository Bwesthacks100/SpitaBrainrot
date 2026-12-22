--!strict
-- Shop workers pace along their counter, locally and for the camera's nearby shops only. The server keeps the
-- rigs still (anchored, non-collidable) and publishes each worker's standing spot as the IdleBase attribute;
-- this module only moves them inside the small box of ShopIdleMath. Reduced motion puts them back and stops.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ShopIdleMath = require(Shared:WaitForChild("ShopIdleMath"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local ShopWorkerIdle = {}
local started = false

local function workers(shops: Instance): { Model }
	local list = {}
	for _, shop in shops:GetChildren() do
		local w = shop:FindFirstChild("Worker")
		if w and w:IsA("Model") and w:GetAttribute("IdleBase") then
			table.insert(list, w)
		end
	end
	return list
end

function ShopWorkerIdle.start()
	if started then
		return
	end
	started = true
	local shops = workspace:WaitForChild("Shops")
	local home: { [Model]: boolean } = {}
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += math.min(dt, 0.1)
		local cam = workspace.CurrentCamera
		for _, w in workers(shops) do
			local base = w:GetAttribute("IdleBase") :: CFrame
			local near = cam ~= nil and (cam.CFrame.Position - base.Position).Magnitude <= Config.ShopWorker.AnimateDistance
			if ClientState.reducedMotion or not near then
				if not home[w] then
					home[w] = true
					w:PivotTo(base)
				end
			else
				home[w] = false
				local p = ShopIdleMath.pose(elapsed, (w:GetAttribute("IdlePhase") :: number?) or 0, false)
				w:PivotTo(base * CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, math.rad(p.yaw), 0))
			end
		end
	end)
end

return ShopWorkerIdle
