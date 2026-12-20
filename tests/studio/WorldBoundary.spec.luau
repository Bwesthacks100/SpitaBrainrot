--!strict
-- Run in the live server after world bootstrap. Checks the new boundary only; no teleporting.
local W = require(game.ReplicatedStorage.Shared.Config).World
local D = require(game.ReplicatedStorage.Shared.WorldData)
local boundary = workspace:WaitForChild("WorldBoundary")
local grass = boundary:WaitForChild("Grass") :: BasePart
assert(grass.CanCollide and grass.Material == Enum.Material.Grass, "grass must be collidable")
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { boundary }
local halfX, halfZ = grass.Size.X / 2, grass.Size.Z / 2
for x = -halfX + 10, halfX - 10, 25 do
	for z = grass.Position.Z - halfZ + 10, grass.Position.Z + halfZ - 10, 25 do
		local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), params)
		assert(hit and hit.Instance == grass, ("missing grass at %s,%s"):format(x, z))
	end
end
for _, name in { "NorthWall", "SouthWall", "EastWall", "WestWall" } do
	local wall = boundary:WaitForChild(name) :: BasePart
	assert(wall.CanCollide and wall.Size.Y >= 20, name .. " is not a barrier")
end
local north = boundary.NorthWall :: BasePart
local south = boundary.SouthWall :: BasePart
local east = boundary.EastWall :: BasePart
local west = boundary.WestWall :: BasePart
assert(north.Size.X >= east.Position.X - west.Position.X and south.Size.X >= east.Position.X - west.Position.X, "end walls have corner gaps")
assert(east.Size.Z >= north.Position.Z - south.Position.Z and west.Size.Z >= north.Position.Z - south.Position.Z, "side walls have corner gaps")
for slot = 1, W.SpawnSlots do
	local spawn = workspace.Bases:WaitForChild("Spawn" .. slot) :: BasePart
	local pos = spawn.Position
	assert(math.abs(pos.X) < halfX - 4 and pos.Z > south.Position.Z + 4 and pos.Z < north.Position.Z - 4, "spawn outside perimeter")
	local target = Vector3.new(W.PlazaCenter.X, pos.Y, W.PlazaCenter.Z)
	assert(not workspace:Raycast(pos, target - pos, params), "new boundary blocks base-plaza route")
end
local logical = 1e9
local localDistance = D.localDistance(logical)
local L = require(game.ReplicatedStorage.Shared.LaunchMath)
local wallStart = (logical + L.lead(logical)) * localDistance / logical
assert(W.SafeLineZ - wallStart > south.Position.Z + 4, "late-game chase wall outside perimeter")
assert(not workspace:Raycast(Vector3.new(0, 4, W.SafeLineZ), Vector3.new(0, 0, -localDistance), params), "boundary obstructs chase centerline")
print("WorldBoundary regression PASS")
