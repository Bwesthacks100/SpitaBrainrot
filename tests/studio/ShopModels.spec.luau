--!strict
-- Run after the world is built (live server, or WorldBuilder.build() in edit):
-- require(game.ServerScriptService.ShopModelsSpec) -> number of checks, or an error naming the first failure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Config = require(ReplicatedStorage.Shared.Config)
local ShopIdleMath = require(ReplicatedStorage.Shared.ShopIdleMath)
local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local banned = { "Script", "LocalScript", "ModuleScript", "Animator", "AnimationController", "Camera", "TouchTransmitter", "WrapTarget", "ParticleEmitter", "PointLight", "Sound", "ClickDetector", "ProximityPrompt" }
local library = ReplicatedStorage.Assets.ShopModels
for _, id in { "113237302623779", "9405571711", "7315192066", "7907970704" } do
	check(library:FindFirstChild(id) ~= nil, "library is missing " .. id)
end
local defs = { { name = "PowerShop", kind = "Power", x = -34, title = "SPIT POWER SHOP" }, { name = "SpeedShop", kind = "Speed", x = 34, title = "RUNNING SPEED SHOP" } }
for _, d in defs do
	local shop = workspace.Shops:FindFirstChild(d.name) :: Model
	check(shop ~= nil and shop:GetAttribute("Kind") == d.kind, d.name .. " exists with its Kind")
	-- Interaction is unchanged: same counter spot, same single prompt, same attributes.
	local counter = shop:FindFirstChild("Counter") :: BasePart
	check(counter ~= nil and counter:GetAttribute("Kind") == d.kind, d.name .. " counter Kind")
	check((counter.Position - Vector3.new(d.x, 2.75, 41)).Magnitude < 1e-3, d.name .. " counter spot")
	check(counter.Anchored and not counter.CanCollide and counter.Transparency == 1, d.name .. " counter is invisible and inert")
	local prompt = counter:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
	check(prompt ~= nil and prompt.Enabled and prompt.ActionText == "Open shop" and prompt.ObjectText == d.title, d.name .. " prompt text")
	check(prompt:GetAttribute("Kind") == "Shop" and prompt:GetAttribute("Shop") == d.kind, d.name .. " prompt attributes")
	local prompts = 0
	for _, item in shop:GetDescendants() do
		if item:IsA("ProximityPrompt") then prompts += 1 end
	end
	check(prompts == 1, d.name .. " has exactly one prompt")
	local building, worker = shop:FindFirstChild("Building") :: Model, shop:FindFirstChild("Worker") :: Model
	check(building ~= nil and worker ~= nil, d.name .. " has its building and worker")
	check(shop:FindFirstChild("Keeper") == nil and shop:FindFirstChild("Torso") == nil, d.name .. " procedural keeper is not used when the models are present")
	local partCount = 0
	for _, model in { building, worker } do
		for _, item in model:GetDescendants() do
			for _, cls in banned do
				check(not item:IsA(cls), model.Name .. " has " .. item.ClassName)
			end
			if item:IsA("BasePart") then
				partCount += 1
				check(item.Anchored and not item.CanTouch and not item.CanQuery, item:GetFullName() .. " is inert")
				-- A Humanoid turns torso collision back on by itself, so the worker also sits in a group that
				-- never collides with players.
				local safe = not item.CanCollide or (model == worker and item.CollisionGroup == "ShopWorkers")
				check(safe, item:GetFullName() .. " cannot block a player")
			end
		end
	end
	check(partCount > 20 and partCount < 400, d.name .. " part budget " .. partCount)
	-- The worker rig: a neutral Humanoid (clothing needs one) and Motor6Ds, facing the customers at -Z.
	check(PhysicsService:IsCollisionGroupRegistered("ShopWorkers") and not PhysicsService:CollisionGroupsAreCollidable("ShopWorkers", "Default"), "workers never collide with the default group")
	local hum = worker:FindFirstChildWhichIsA("Humanoid", true) :: Humanoid
	check(hum ~= nil and hum.DisplayDistanceType == Enum.HumanoidDisplayDistanceType.None and hum.HealthDisplayType == Enum.HumanoidHealthDisplayType.AlwaysOff and hum.NameDisplayDistance == 0, d.name .. " worker Humanoid is neutral")
	check(worker:FindFirstChildWhichIsA("Motor6D", true) ~= nil and worker:FindFirstChildWhichIsA("Shirt", true) ~= nil, d.name .. " worker keeps its rig and clothes")
	local head = worker:FindFirstChild("Head", true) :: BasePart
	check(head.CFrame.LookVector.Z < -0.9, d.name .. " worker faces the customers")
	-- Worker stays inside its box, in the shop, behind the counter, across many idle steps and with reduced motion.
	local base = worker:GetAttribute("IdleBase") :: CFrame
	local phase = worker:GetAttribute("IdlePhase") :: number
	check(typeof(base) == "CFrame" and (base.Position - worker:GetPivot().Position).Magnitude < 1e-3, d.name .. " IdleBase is the standing spot")
	local bcf, bsize = building:GetBoundingBox()
	local W = Config.ShopWorker
	local reach = 0
	for step = 0, 4800 do
		local pose = ShopIdleMath.pose(step * 0.05, phase, false)
		check(ShopIdleMath.inBox(pose), d.name .. " pose left the box at step " .. step)
		local at = (base * CFrame.new(pose.x, 0, pose.z)).Position
		local inside = bcf:PointToObjectSpace(at)
		check(math.abs(inside.X) <= bsize.X / 2 and math.abs(inside.Z) <= bsize.Z / 2, d.name .. " worker left the building at step " .. step)
		check(at.Z - W.BoxHalfDepth >= counter.Position.Z + counter.Size.Z / 2 - 0.5, d.name .. " worker stepped in front of the counter at step " .. step)
		check(math.abs(at.X - d.x) <= W.BoxHalfWidth + 1.5, d.name .. " worker strayed sideways")
		reach = math.max(reach, math.abs(pose.x))
		local still = ShopIdleMath.pose(step * 0.05, phase, true)
		check(still.x == 0 and still.z == 0 and still.yaw == 0, d.name .. " reduced motion stands still")
	end
	check(reach > W.BoxHalfWidth * 0.95, d.name .. " worker really paces")
	-- Sign title floats above the building; it is only a label, not geometry.
	local sign = shop:FindFirstChild("Sign") :: BasePart
	check(sign.Transparency == 1 and not sign.CanCollide and sign:FindFirstChildOfClass("BillboardGui") ~= nil, d.name .. " title billboard")
end
print(("ShopModels PASS: %d checks"):format(checks))
return checks
