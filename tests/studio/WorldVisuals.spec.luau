--!strict
-- Run after the world bootstrap in the live server. These are structural checks, not visual approval.
local Config = require(game.ReplicatedStorage.Shared.Config)
local Lighting = game:GetService("Lighting")
assert(Lighting.Brightness >= 3 and Lighting:FindFirstChildOfClass("Sky").StarCount > 0)
assert(#workspace.WorldStars:GetChildren() == 24)
for _, name in { "NorthWall", "SouthWall", "EastWall", "WestWall" } do
	local wall = workspace.WorldBoundary:FindFirstChild(name) :: BasePart
	assert(wall and wall.CanCollide and wall.Material == Enum.Material.Brick, name)
end
local count = 0
for slot = 1, Config.World.SpawnSlots do
	local base = workspace.Bases:FindFirstChild("Base" .. slot)
	local fence = base and base:FindFirstChild("DecorativeFence")
	assert(fence and #fence:GetChildren() > 10, "missing fence " .. slot)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { fence }
	for _, p in fence:GetChildren() do
		assert(p:IsA("BasePart") and not p.CanCollide and not p.CanTouch and not p.CanQuery, p:GetFullName())
		assert(not workspace:Raycast(p.Position + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), params), "fence intercepts ray")
		count += 1
	end
	for _, station in { "SellStation", "CollectAll", "Chest", "Storage" } do
		assert(base:FindFirstChild(station):FindFirstChildOfClass("ProximityPrompt"), station)
	end
end
local themes = {}
for _, zone in workspace.Alley.Zones:GetChildren() do
	if zone:IsA("Folder") then
		local theme = zone:GetAttribute("Theme")
		themes[theme] = true
		-- Grassland's palms (Config.ZoneDressing ReplacesScenery) take the place of its blob trees; the Infinity Realm's
		-- placeholder blocks are cleared the same way (they glared against its sky).
		assert(zone:FindFirstChild("Floor") and (if theme == "Grassland" or theme == "Infinity Realm" then #zone.Scenery:GetChildren() == 0 else zone.Scenery:FindFirstChild("Prop1_-1" .. (if theme == "Lava Canyon" then "Lava" elseif theme == "Frozen Wasteland" then "Ice" elseif theme == "Candy Valley" then "Candy" elseif theme == "Cloud Kingdom" then "Cloud" elseif theme == "Golden Kingdom" or theme == "Celestial Realm" then "Pillar" elseif theme == "Outer Space" then "Star" elseif theme == "Black Hole" or theme == "Dimensional Rift" then "Rift" else "Crystal")) ~= nil), theme)
		for _, p in zone.Scenery:GetChildren() do
			if p:IsA("BasePart") and string.sub(p.Name, 1, 4) == "Prop" then
				assert(not p.CanCollide and not p.CanTouch and not p.CanQuery and p.Position.Y > 9, p:GetFullName())
			end
		end
	end
end
for _, zone in Config.Zones do assert(themes[zone.Theme], zone.Theme) end
for _, name in { "PowerShop", "SpeedShop" } do
	local shop = workspace.Shops:FindFirstChild(name)
	-- Creator Store building and worker (ShopModels.spec checks them in depth); the elf keeper is only the fallback.
	assert(shop and shop:FindFirstChild("Building") and shop:FindFirstChild("Worker"), name)
	assert(shop.Counter:FindFirstChildOfClass("ProximityPrompt"), name .. " prompt")
end
print(("WorldVisuals structural PASS: %d fence pieces, %d themes, 2 shops"):format(count, #Config.Zones))
