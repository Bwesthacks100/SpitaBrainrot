--!strict
-- Run after the world is built (live server, or WorldBuilder.build() in edit):
-- require(game.ServerScriptService.ZoneAssetPartsSpec) -> part count, or an error naming the first failure.
-- Half the alley's walkway (Config.World.AlleyWidth / 2, ASK-52): the walls' inner faces stand at +-HW, centres at +-(HW + 1).
local HW = require(game.ReplicatedStorage.Shared.Config).World.AlleyWidth / 2
local required = {
 ["Candy Valley"] = {"1912827351", "5665068710", "423398288", "1262979664", "14450337905", "142465452"},
 ["Cloud Kingdom"] = {"9371680959", "101651862787665"},
 ["Lava Canyon"] = {"11687389472", "12656184355", "3108354047", "11687402067", "144047304"},
 ["Crystal Caves"] = {"11687409605", "5533397292", "16069327423", "108938727946471"},
 ["Frozen Wasteland"] = {"11687409605", "5533397292", "16069327423", "16164235601", "132757970707421", "15508125361", "15353654638"},
 ["Black Hole"] = {"101651862787665", "118326031"},
 ["Outer Space"] = {"105836608538550", "11399290832"},
 ["Golden Kingdom"] = {"8654579793", "3049278531"},
 ["Celestial Realm"] = {"1211457946", "137388531247424"},
 ["Dimensional Rift"] = {"10947935377"},
 ["Infinity Realm"] = {"105836608538550", "11399290832", "122988610792524"},
}
local found = {}
local partCount = 0
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:IsA("Folder") then
  local theme = zone:GetAttribute("Theme")
  local group = zone:FindFirstChild("ImportedStaticVisuals")
  assert(group, "Missing imported visual folder: " .. theme)
  found[theme] = {}
  for _, item in group:GetDescendants() do
   local id = item:GetAttribute("SourceModelId")
   if id then found[theme][id] = true end
   if item:IsA("BasePart") then
    assert(item.Anchored and not item.CanCollide and not item.CanTouch and not item.CanQuery, item:GetFullName())
    partCount += 1
   else
    local ok = item:IsA("Model") or item:IsA("Folder") or item:IsA("Decal") or item:IsA("Texture") or item:IsA("SpecialMesh") or item:IsA("BlockMesh") or item:IsA("CylinderMesh") or item:IsA("SurfaceAppearance")
     -- The Infinity Realm's skybox faces (one image each) are the only GUIs.
     or (item:IsA("SurfaceGui") or item:IsA("ImageLabel")) and item:FindFirstAncestor("SkyboxBox") ~= nil
    assert(ok, "Unexpected imported instance: " .. item.ClassName)
   end
  end
 end
end
for theme, ids in required do
 for _, id in ids do assert(found[theme] and found[theme][id], theme .. ": " .. id) end
end
local golden
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Golden Kingdom" then golden = z end end
assert(golden and golden.ImportedStaticVisuals.SuppliedFloor.Transparency >= 0.5, "golden floor is softened")
-- Complete cleaned models: two per zone, every part outside the chase walls.
local fullModels = {["Outer Space"] = "11399290832", ["Dimensional Rift"] = "10947935377"}
local wallX = workspace.Alley.Zones:GetAttribute("WallX") or HW + 2
for _, zone in workspace.Alley.Zones:GetChildren() do
 local id = zone:IsA("Folder") and fullModels[zone:GetAttribute("Theme")]
 if id then
  for _, side in {-1, 1} do
   local model = zone.ImportedStaticVisuals:FindFirstChild("Model_" .. id .. "_" .. side)
   assert(model and model:GetAttribute("SourceModelId") == id, zone.Name .. ": model " .. id .. " side " .. side)
   for _, p in model:GetDescendants() do
    if p:IsA("BasePart") then
     local r, h = p.CFrame, p.Size / 2
     local reachX = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
     assert(math.abs(r.X) - reachX > wallX, p:GetFullName() .. " reaches the chase walls")
    end
   end
  end
 end
end
-- Frozen Wasteland restyle: Snow trees, Ice Crystals, snow mounds, patches and drifts, Ice Wall
-- (11687409605) as the floor, and ice wall (5533397292) skins on both faces of each collision wall, which
-- keeps its size, position and collision. Inside the hallway, decorations stay low, along the walls and
-- out of the clear centre lane, except three walk-through Snow trees in the path; four giant Snow trees
-- stand outside with canopies that may hang over the walls; a low snow layer covers the walking floor;
-- nothing floats and nothing in the lane can be hit or collided with.
local frozen
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Frozen Wasteland" then frozen = z end end
local visuals = frozen.ImportedStaticVisuals
local laneHalf = require(game.ReplicatedStorage.Shared.Config).ZoneDressing["Frozen Wasteland"].LaneHalfWidth
local floorTop = frozen.Floor.Position.Y + frozen.Floor.Size.Y / 2
local sourceWall = game.ReplicatedStorage.Assets.ZoneModels["5533397292"]:FindFirstChildWhichIsA("BasePart", true)
local sourceRatio = sourceWall.Size.Y / sourceWall.Size.Z
assert(visuals.SuppliedFloor:GetAttribute("SourceModelId") == "11687409605" and visuals.SuppliedFloor.Material == Enum.Material.Ice, "frozen floor")
for _, id in {"15508125361", "132757970707421", "16069327423", "16164235601", "15353654638", "11687409605", "5533397292"} do
 assert(not visuals:FindFirstChild("Asset_" .. id .. "_1") and not visuals:FindFirstChild("Asset_" .. id .. "_-1"), "the old " .. id .. " recipe copies are gone")
end
local inside, insideCrystals, insideTrees, giantTrees, insideSides = 0, 0, 0, 0, {}
local counts = {}
for _, model in visuals:GetChildren() do
 local id = model:IsA("Model") and string.match(model.Name, "^Standing_(%d+)_")
 if id then
  counts[id] = (counts[id] or 0) + 1
  local _, size = model:GetBoundingBox()
  local walkThrough = model:GetAttribute("WalkThrough") == true
  local overhang = model:GetAttribute("Overhang") == true
  if id == "15508125361" then
   -- Giant 120-stud trees outside; walk-through copies inside at a quarter of the asset's 42.7 studs.
   assert(walkThrough ~= overhang, model.Name .. " is either a hallway or a giant tree")
   local want = if walkThrough then 42.7 / 4 else 120
   assert(math.abs(size.Y - want) < 0.5, model.Name .. " height " .. size.Y)
   if walkThrough then insideTrees += 1 else giantTrees += 1 end
   -- The trunk (the model's centre) of a giant tree stands well outside the walls.
   if overhang then assert(math.abs(model:GetBoundingBox().X) >= wallX + 20, model.Name .. " trunk is too close") end
  else
   assert(not walkThrough and not overhang, model.Name .. " only Snow trees walk through or overhang")
  end
  for _, p in model:GetDescendants() do
   if p:IsA("BasePart") then
    local r, h = p.CFrame, p.Size / 2
    local reachX = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
    local reachY = math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z
    if not overhang and math.abs(r.X) - reachX <= wallX then
     -- Inside the hallway: clear of the centre lane and low (crystals up to 5 studs, patches flat).
     inside += 1
     if walkThrough then
      -- In the walking path; noninteractive like every part here, so players pass straight through.
      assert(r.Y + reachY <= floorTop + 11, p:GetFullName() .. " is too tall for a hallway tree")
     else
      insideSides[math.sign(r.X)] = true
      assert(math.abs(r.X) - reachX >= laneHalf, p:GetFullName() .. " reaches into the centre lane")
      assert(r.Y + reachY <= floorTop + 5.2, p:GetFullName() .. " is too tall inside the hallway")
      if id == "132757970707421" then insideCrystals += 1 else assert(r.Y + reachY <= floorTop + 0.8, p:GetFullName() .. " is not low") end
     end
    end
    assert(r.Y - reachY < 1.5, p:GetFullName() .. " stands on the ground")
    assert(math.abs(p.Position.Z - (frozen.Floor.Position.Z)) < frozen.Floor.Size.Z / 2, p:GetFullName() .. " stays in the zone")
   end
  end
 end
end
assert(counts["15508125361"] == 7 and giantTrees == 4 and counts["132757970707421"] == 6, "four giant and three hallway trees, six crystals")
assert(counts["15353654638"] == 5 and counts["16164235601"] == 4 and counts["16069327423"] == 8, "snow mounds, patches and drifts")
assert(insideCrystals == 4 and insideTrees == 3 and inside >= 15 and insideSides[-1] and insideSides[1], "crystals and snow lining both walls, three walk-through trees")
-- Floor snow: tiles of Realistic snow covering the whole walking floor, low, noninteractive (checked above).
local snowLength = 0
for _, tile in visuals.FloorSnow:GetChildren() do
 assert(tile:IsA("MeshPart") and tile:GetAttribute("SourceModelId") == "16164235601", tile:GetFullName())
 assert(tile.Size.X >= frozen.Floor.Size.X - 0.01 and tile.Position.Y - tile.Size.Y / 2 >= floorTop - 0.01 and tile.Position.Y + tile.Size.Y / 2 <= floorTop + 0.6, tile.Name .. " covers the floor low")
 snowLength += tile.Size.Z
end
assert(#visuals.FloorSnow:GetChildren() == 3 and math.abs(snowLength - frozen.Floor.Size.Z) < 0.01, "snow covers the walking floor")
-- Nothing in the lane can be queried or collided with: an overlap query of the whole lane volume finds no
-- part except players' characters (walk-through trees, snow and everything decorative are CanQuery off).
local params = OverlapParams.new()
params.RespectCanCollide = false
local found = {}
for _, part in workspace:GetPartBoundsInBox(CFrame.new(0, floorTop + 7, frozen.Floor.Position.Z), Vector3.new(laneHalf * 2, 13.5, frozen.Floor.Size.Z - 2), params) do
 local model = part:FindFirstAncestorWhichIsA("Model")
 if not (model and model:FindFirstChildOfClass("Humanoid")) then table.insert(found, part:GetFullName()) end
end
assert(#found == 0, "the lane holds queryable parts: " .. table.concat(found, ", "))
-- The decorations are CanQuery off, so rays cannot see them; the lane check above is the geometric guarantee.
-- These rays along the centre lane catch anything collidable or queryable added to the path.
local zStart, zEnd = frozen.Floor.Position.Z + frozen.Floor.Size.Z / 2, frozen.Floor.Position.Z - frozen.Floor.Size.Z / 2
for _, x in {-laneHalf + 0.5, -laneHalf / 2, 0, laneHalf / 2, laneHalf - 0.5} do
 for _, y in {floorTop + 0.25, 2, 4, 8, 12} do
  local hit = workspace:Raycast(Vector3.new(x, y, zStart - 1), Vector3.new(0, 0, zEnd - zStart + 2))
  assert(not hit, ("lane ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
end
for _, prop in frozen.Scenery:GetChildren() do
 if prop:IsA("BasePart") then
  local r, h = prop.CFrame, prop.Size / 2
  local reachY = math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z
  assert(r.Y - reachY < 1.5, prop:GetFullName() .. " floats")
 end
end
local walls = 0
for _, wall in frozen:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  walls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  for _, facing in {{name = "Skin", out = -1}, {name = "SkinOut", out = 1}} do
   local skin = visuals.WallSkins:FindFirstChild(wall.Name .. facing.name)
   assert(skin and skin:IsA("MeshPart") and skin:GetAttribute("SourceModelId") == "5533397292", wall.Name .. facing.name)
   local up = skin.CFrame.UpVector
   -- The modelled face (mesh -Y) looks into the alley (Skin) or away from it (SkinOut).
   assert(up.X * math.sign(wall.Position.X) * -facing.out > 0.99, wall.Name .. facing.name .. " faces the wrong way")
   -- Full length and height, grounded from below the floor, level with the wall.
   assert(skin.Size.X >= wall.Size.Z and skin.Position.Z == wall.Position.Z and skin.Position.Y - skin.Size.Z / 2 <= 0 and skin.Position.Y + skin.Size.Z / 2 >= wall.Position.Y + wall.Size.Y / 2, wall.Name .. facing.name .. " covers the wall")
   -- 3D relief kept: the source part's depth-to-height ratio, not squashed to the wall's thickness.
   assert(math.abs(skin.Size.Y / skin.Size.Z - sourceRatio) < 0.01 and skin.Size.Y > wall.Size.X, wall.Name .. facing.name .. " is flattened")
   -- Its back plane sits on the far face of the collision wall, so the relief stands proud of the near face.
   local backX = skin.Position.X + up.X * skin.Size.Y / 2
   assert(math.abs(backX - (wall.Position.X + up.X * wall.Size.X / 2)) < 0.01, wall.Name .. facing.name .. " back plane")
   local frontX = skin.Position.X - up.X * skin.Size.Y / 2
   if facing.out == -1 then assert(math.abs(frontX) >= laneHalf, wall.Name .. " relief reaches into the centre lane") end
  end
 end
end
assert(walls == 6 and #visuals.WallSkins:GetChildren() == 12, "six walls skinned on both faces")
-- Golden Kingdom: a translucent shell of the moving floor's source part (3049278531) over each chase wall,
-- its texture on both long faces, covering the wall from below the ground; the walls keep their collision.
local gold
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Golden Kingdom" then gold = z end end
local floorTexture = gold.ImportedStaticVisuals.SuppliedFloor:FindFirstChildOfClass("Texture")
local goldWalls = 0
for _, wall in gold:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  goldWalls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1, wall.Name .. " is unchanged")
  local shell = gold.ImportedStaticVisuals.MovingWalls:FindFirstChild(wall.Name .. "Gold")
  assert(shell and shell:GetAttribute("SourceModelId") == "3049278531" and shell:GetAttribute("MovingTexture"), wall.Name .. " gold shell")
  assert(shell.Position == wall.Position and shell.Size.X > wall.Size.X and shell.Size.Y > wall.Size.Y and shell.Size.Z > wall.Size.Z and shell.Position.Y - shell.Size.Y / 2 <= 0, wall.Name .. " shell covers the wall")
  local faces = {}
  for _, t in shell:GetChildren() do
   if t:IsA("Texture") then
    assert(t.Texture == floorTexture.Texture, shell.Name .. " uses the floor's texture")
    faces[t.Face] = true
   end
  end
  assert(faces[Enum.NormalId.Left] and faces[Enum.NormalId.Right], shell.Name .. " textures both faces")
 end
end
assert(goldWalls == 6 and #gold.ImportedStaticVisuals.MovingWalls:GetChildren() == 6, "six gold wall shells")
-- Gold coin piles (25638529) scattered across the walking floor: walk-through, low enough not to hide a
-- player, inside the walls and the zone, and nothing in the walkway can be queried or collided with.
local goldTop = gold.ImportedStaticVisuals.SuppliedFloor.Position.Y + gold.ImportedStaticVisuals.SuppliedFloor.Size.Y / 2
local piles = 0
for _, model in gold.ImportedStaticVisuals:GetChildren() do
 if model:IsA("Model") and model:GetAttribute("SourceModelId") == "25638529" then
  piles += 1
  assert(model:GetAttribute("WalkThrough"), model.Name .. " walks through")
  for _, p in model:GetDescendants() do
   if p:IsA("BasePart") then
    local r, h = p.CFrame, p.Size / 2
    local reachX = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
    local reachY = math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z
    assert(math.abs(r.X) + reachX <= wallX, p:GetFullName() .. " leaves the walkway")
    assert(r.Y + reachY <= goldTop + 2 and r.Y - reachY >= goldTop - 0.5, p:GetFullName() .. " is not a low pile on the floor")
    assert(math.abs(r.Z - gold.Floor.Position.Z) < gold.Floor.Size.Z / 2, p:GetFullName() .. " stays in the zone")
   end
  end
 end
end
assert(piles == 10, "ten coin piles, got " .. piles)
local goldFound = {}
local goldParams = OverlapParams.new()
goldParams.RespectCanCollide = false
for _, part in workspace:GetPartBoundsInBox(CFrame.new(0, goldTop + 7, gold.Floor.Position.Z), Vector3.new(2 * HW - 1, 13, gold.Floor.Size.Z - 2), goldParams) do
 local model = part:FindFirstAncestorWhichIsA("Model")
 if not (model and model:FindFirstChildOfClass("Humanoid")) then table.insert(goldFound, part:GetFullName()) end
end
assert(#goldFound == 0, "the gold walkway holds queryable parts: " .. table.concat(goldFound, ", "))
-- Lava Canyon restyle: Lava Wall (11687402067) as the walking floor, rows of rock wall (3108354047) that
-- enclose both faces of each side's unchanged collision walls with real depth, eight walk-through Lava
-- Trees (144047304) either side of a clear centre, and nothing in the walkway that can be hit.
local lava
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Lava Canyon" then lava = z end end
local lavaVisuals = lava.ImportedStaticVisuals
local lavaDressing = require(game.ReplicatedStorage.Shared.Config).ZoneDressing["Lava Canyon"]
local lavaTop = lava.Floor.Position.Y + lava.Floor.Size.Y / 2
local lavaZ, lavaLen = lava.Floor.Position.Z, lava.Floor.Size.Z
local lavaFloor = lavaVisuals.SuppliedFloor
assert(lavaFloor:GetAttribute("SourceModelId") == "11687402067" and lavaFloor.Material == Enum.Material.CrackedLava, "lava floor")
assert(lavaFloor.Size.X >= lava.Floor.Size.X - 0.01 and math.abs(lavaFloor.Size.Z - lavaLen) < 0.01 and lavaFloor.Position.Z == lavaZ, "lava floor covers the walkway")
assert(not lavaVisuals:FindFirstChild("Asset_3108354047_1") and not lavaVisuals:FindFirstChild("Asset_3108354047_-1"), "the floating rock-wall recipe copies are gone")
-- World-axis extent of a set of parts.
local function extent(parts)
 local lo, hi = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
 for _, p in parts do
  local r, h = p.CFrame, p.Size / 2
  local reach = Vector3.new(
   math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
   math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
   math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z)
  lo, hi = lo:Min(r.Position - reach), hi:Max(r.Position + reach)
 end
 return lo, hi
end
local function partsOf(model)
 local list = {}
 for _, p in model:GetDescendants() do if p:IsA("BasePart") then table.insert(list, p) end end
 return list
end
-- The source row runs along X with its depth along Z; placed, it runs along the alley with its depth across.
local srcLo, srcHi = extent(partsOf(game.ReplicatedStorage.Assets.ZoneModels["3108354047"]))
local srcRatio = (srcHi.Z - srcLo.Z) / (srcHi.Y - srcLo.Y)
local lavaWalls = 0
for _, side in {-1, 1} do
 local wallTop, zLo, zHi = 0, math.huge, -math.huge
 for _, wall in lava:GetChildren() do
  if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") and math.sign(wall.Position.X) == side then
   lavaWalls += 1
   assert(wall.CanCollide and wall.CanQuery and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
   wallTop = math.max(wallTop, wall.Position.Y + wall.Size.Y / 2)
   zLo, zHi = math.min(zLo, wall.Position.Z - wall.Size.Z / 2), math.max(zHi, wall.Position.Z + wall.Size.Z / 2)
  end
 end
 local rows, covered = 0, 0
 for _, row in lavaVisuals.RockWalls:GetChildren() do
  local parts = partsOf(row)
  local lo, hi = extent(parts)
  if math.sign(lo.X + hi.X) == side then
   rows += 1
   assert(row:GetAttribute("SourceModelId") == "3108354047" and #parts == 12, row.Name .. " is a whole rock-wall copy")
   -- The model's own depth-to-height ratio (scaled evenly), not flattened to the wall's thickness.
   assert(math.abs((hi.X - lo.X) / (hi.Y - lo.Y) - srcRatio) < 0.02, row.Name .. " depth ratio " .. (hi.X - lo.X) / (hi.Y - lo.Y) .. " vs " .. srcRatio)
   -- Grounded below the floor, full height (every slab top above the wall top), proud of both faces, and
   -- clear of the centre lane.
   assert(lo.Y <= 0, row.Name .. " is grounded")
   for _, p in parts do
    local plo, phi = extent({p})
    assert(phi.Y >= wallTop, p:GetFullName() .. " is below the wall top")
    assert(plo.Y <= lavaTop, p:GetFullName() .. " floats")
   end
   assert(math.min(math.abs(lo.X), math.abs(hi.X)) <= HW - 1 and math.max(math.abs(lo.X), math.abs(hi.X)) >= HW + 3, row.Name .. " covers both faces with depth")
   assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= lavaDressing.LaneHalfWidth, row.Name .. " reaches into the centre lane")
   assert(lo.Z >= zLo - 0.05 and hi.Z <= zHi + 0.05, row.Name .. " stays in the zone")
   covered += hi.Z - lo.Z
  end
 end
 assert(rows >= 1 and math.abs(covered - (zHi - zLo)) < 0.1, "rock rows cover side " .. side .. " end to end (" .. covered .. " of " .. (zHi - zLo) .. ")")
end
assert(lavaWalls == 6, "six lava walls")
-- Walk-through Lava Trees: eight, four per side, medium, grounded, inside the walls and the zone, and every
-- part outside the clear centre (|x| < TreeLaneHalfWidth).
local trees, treeSides = 0, {[-1] = 0, [1] = 0}
for _, model in lavaVisuals:GetChildren() do
 if model:IsA("Model") and string.match(model.Name, "^Standing_144047304_") then
  trees += 1
  assert(model:GetAttribute("WalkThrough") and model:GetAttribute("SourceModelId") == "144047304", model.Name .. " walks through")
  local lo, hi = extent(partsOf(model))
  treeSides[math.sign(lo.X + hi.X)] += 1
  assert(hi.Y - lo.Y >= 8 and hi.Y - lo.Y <= 11, model.Name .. " is medium: " .. (hi.Y - lo.Y))
  assert(lo.Y >= lavaTop - 0.1 and lo.Y < 1.5, model.Name .. " stands on the floor")
  assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= lavaDressing.TreeLaneHalfWidth and lo.X * hi.X > 0, model.Name .. " reaches the centre")
  assert(math.max(math.abs(lo.X), math.abs(hi.X)) <= wallX, model.Name .. " leaves the walkway")
  assert(lo.Z >= lavaZ - lavaLen / 2 and hi.Z <= lavaZ + lavaLen / 2, model.Name .. " stays in the zone")
 end
end
assert(trees == 8 and treeSides[-1] == 4 and treeSides[1] == 4, "eight trees, four per side")
-- Nothing in the walkway can be queried or collided with: an overlap query of the whole walkway (trees,
-- rock relief and all) finds only players' characters, and rays along it hit nothing.
local lavaFound = {}
for _, part in workspace:GetPartBoundsInBox(CFrame.new(0, lavaTop + 7, lavaZ), Vector3.new(2 * HW - 0.5, 13.5, lavaLen - 2), goldParams) do
 local model = part:FindFirstAncestorWhichIsA("Model")
 if not (model and model:FindFirstChildOfClass("Humanoid")) then table.insert(lavaFound, part:GetFullName()) end
end
assert(#lavaFound == 0, "the lava walkway holds queryable parts: " .. table.concat(lavaFound, ", "))
for _, x in {-(HW - 1), -(HW - 5), -lavaDressing.LaneHalfWidth + 0.5, 0, lavaDressing.LaneHalfWidth - 0.5, HW - 5, HW - 1} do
 for _, y in {lavaTop + 0.25, 2, 4, 8, 12} do
  local hit = workspace:Raycast(Vector3.new(x, y, lavaZ + lavaLen / 2 - 1), Vector3.new(0, 0, -(lavaLen - 2)))
  assert(not hit, ("lava ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
end
-- Crystal Caves: one continuous ice cave tunnel of overlapping Ice Cave Entrance (108938727946471) copies
-- from just behind the start sign to the zone end. Ice walls and roof enclose the hallway with no gaps (rays
-- against a queryable copy), the whole walkway stays clear to TunnelClearHeight (parts' bounds and rays),
-- nothing in it can be hit in the live world, and the collision walls keep their size, position and collision.
local crystal
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Crystal Caves" then crystal = z end end
local cave = require(game.ReplicatedStorage.Shared.Config).ZoneDressing["Crystal Caves"]
local caveVisuals = crystal.ImportedStaticVisuals
local caveTop = crystal.Floor.Position.Y + crystal.Floor.Size.Y / 2
local caveZ, caveLen = crystal.Floor.Position.Z, crystal.Floor.Size.Z
local caveStart, caveEnd = caveZ + caveLen / 2, caveZ - caveLen / 2
local halfWalk = crystal.Floor.Size.X / 2
for _, side in {-1, 1} do
 assert(not caveVisuals:FindFirstChild("Model_108938727946471_" .. side), "the outside cave copies are gone")
 -- The oversized Realistic snow sheet (a recipe copy whose mesh has no InitialSize) no longer covers the floor.
 assert(not caveVisuals:FindFirstChild("Asset_16164235601_" .. side), "the Realistic snow sheet is gone")
end
for _, item in caveVisuals:GetDescendants() do assert(item:GetAttribute("SourceModelId") ~= "16164235601", item:GetFullName() .. " is Realistic snow") end
-- World extent of parts from their corners (a wedge has none on its top front edge).
local function cornerExtent(parts)
 local lo, hi = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
 for _, p in parts do
  local h = p.Size / 2
  for _, c in {Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1)} do
   if not (p:IsA("WedgePart") and c.Y > 0 and c.Z < 0) then
    local w = p.CFrame:PointToWorldSpace(h * c)
    lo, hi = lo:Min(w), hi:Max(w)
   end
  end
 end
 return lo, hi
end
local tunnel = caveVisuals.IceTunnel
local copies = tunnel:GetChildren()
assert(#copies == tunnel:GetAttribute("Copies") and #copies >= 2, "tunnel copies")
assert(tunnel:GetAttribute("ShellOverlap") >= cave.TunnelOverlap, "copies overlap by at least TunnelOverlap of the walls' and roof's length")
table.sort(copies, function(a, b) return tonumber(string.match(a.Name, "%d+$")) < tonumber(string.match(b.Name, "%d+$")) end)
local tunnelParts = 0
local prevLo
for i, copy in copies do
 assert(copy:IsA("Model") and copy.Name == "IceTunnel_" .. i and copy:GetAttribute("SourceModelId") == "108938727946471", copy:GetFullName())
 for _, name in cave.TunnelSkip do assert(not copy:FindFirstChild(name, true), copy.Name .. " still has " .. name) end
 for _, name in {cave.TunnelWalls[1], cave.TunnelWalls[2], cave.TunnelRoof, "EntranceIcicles"} do assert(copy:FindFirstChild(name, true), copy.Name .. " lacks " .. name) end
 local parts = partsOf(copy)
 assert(#parts == 60, copy.Name .. " has " .. #parts .. " parts")
 tunnelParts += #parts
 local lo, hi = cornerExtent(parts)
 -- Inside the zone, reaching at most TunnelOverrun into its gates (within their depth); each copy overlaps the
 -- one before. The first copy's walls and roof both start at the zone start (its sign) and the last copy's
 -- both end at the zone end.
 assert(cave.TunnelOverrun < crystal.Gate.Size.Z / 2, "the overrun stays inside the gates")
 assert(hi.Z <= caveStart + cave.TunnelOverrun + 0.01 and lo.Z >= caveEnd - cave.TunnelOverrun - 0.01, copy.Name .. " leaves the zone")
 for _, name in {cave.TunnelWalls[1], cave.TunnelWalls[2], cave.TunnelRoof} do
  local group = {}
  for _, p in parts do if p:FindFirstAncestor(name) then table.insert(group, p) end end
  local glo, ghi = cornerExtent(group)
  if i == 1 then assert(ghi.Z >= caveStart, copy.Name .. " " .. name .. " starts at " .. ghi.Z) end
  if i == #copies then assert(glo.Z <= caveEnd, copy.Name .. " " .. name .. " ends at " .. glo.Z) end
 end
 if prevLo then assert(hi.Z > prevLo, copy.Name .. " does not overlap the copy before") end
 prevLo = lo.Z
 -- Scaled to the hallway: ice from the walls' inner faces out past their outer faces, up over the walls.
 assert(lo.X <= -(HW + 2) and hi.X >= HW + 2 and lo.Y <= caveTop and hi.Y >= 25, copy.Name .. " size")
 for _, p in parts do
  local plo, phi = cornerExtent({p})
  -- Nothing across the walkway between the floor and the clear height: the whole width stays open.
  local inWalk = plo.X < halfWalk - cave.TunnelInset - 0.01 and phi.X > -halfWalk + cave.TunnelInset + 0.01
  assert(not (inWalk and plo.Y < caveTop + cave.TunnelClearHeight and phi.Y > caveTop), p:GetFullName() .. " reaches into the walkway")
 end
end
-- Coverage and clearance with real geometry: a queryable copy of the tunnel, hit by rays, then removed.
local probe = tunnel:Clone()
for _, p in probe:GetDescendants() do if p:IsA("BasePart") then p.CanQuery = true end end
probe.Parent = workspace
local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = {probe}
local ok, err = pcall(function()
 -- Every stud of the zone, and both of its ends.
 local zs = {}
 for z = caveStart, caveEnd, -1 do table.insert(zs, z) end
 table.insert(zs, caveEnd)
 for _, z in zs do
  -- Ice walls on both sides where the collision walls stand, from the floor to the clear height (icicles
  -- hang below the roof above it; the roof rays cover that).
  for _, side in {-1, 1} do
   for _, y in {caveTop + 0.5, 7, 13.5, caveTop + cave.TunnelClearHeight - 0.5} do
    local hit = workspace:Raycast(Vector3.new(0, y, z), Vector3.new(side * 30, 0, 0), only)
    assert(hit and math.abs(hit.Position.X) >= halfWalk - cave.TunnelInset - 0.01 and math.abs(hit.Position.X) <= HW + 2, ("wall gap at z=%.1f y=%.1f side %d"):format(z, y, side))
   end
  end
  -- A roof over the whole width, above the clear height.
  for _, x in {-(HW - 1), -6, 0, 6, HW - 1} do
   local hit = workspace:Raycast(Vector3.new(x, caveTop + 1, z), Vector3.new(0, 60, 0), only)
   assert(hit and hit.Position.Y >= caveTop + cave.TunnelClearHeight, ("roof gap at x=%.1f z=%.2f"):format(x, z))
  end
 end
 -- Rays along the walkway hit no cave geometry anywhere up to the clear height.
 for _, x in {-(HW - 0.5), -8, -4, 0, 4, 8, HW - 0.5} do
  for _, y in {caveTop + 0.25, 2, 4, 8, 12, caveTop + cave.TunnelClearHeight - 0.5} do
   local hit = workspace:Raycast(Vector3.new(x, y, caveStart + 2), Vector3.new(0, 0, -(caveLen + 4)), only)
   assert(not hit, ("walkway ray at x=%.1f y=%.1f meets %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
  end
 end
end)
probe:Destroy()
assert(ok, err)
-- In the live world nothing in the walkway can be queried or collided with: an overlap query finds only
-- players' characters, and rays along it hit nothing.
local caveFound = {}
for _, part in workspace:GetPartBoundsInBox(CFrame.new(0, caveTop + 0.25 + (cave.TunnelClearHeight - 0.25) / 2, caveZ), Vector3.new(halfWalk * 2 - 0.5, cave.TunnelClearHeight - 0.25, caveLen - 2), goldParams) do
 local model = part:FindFirstAncestorWhichIsA("Model")
 if not (model and model:FindFirstChildOfClass("Humanoid")) then table.insert(caveFound, part:GetFullName()) end
end
assert(#caveFound == 0, "the crystal walkway holds queryable parts: " .. table.concat(caveFound, ", "))
for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
 for _, y in {caveTop + 0.25, 2, 4, 8, 12} do
  local hit = workspace:Raycast(Vector3.new(x, y, caveStart - 1), Vector3.new(0, 0, -(caveLen - 2)))
  assert(not hit, ("crystal ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
end
-- The collision walls keep their size, position and collision; only their look is hidden behind the ice.
local caveWalls = 0
for _, wall in crystal:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  caveWalls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  assert(wall.Transparency == (if cave.TunnelHidesWalls then 1 else 0), wall.Name .. " look")
 end
end
assert(caveWalls == 20, "twenty crystal walls")
-- Ice wall (5533397292) floor tiles over the whole walking floor: modelled face up, low relief on the floor,
-- wider than the walkway, end to end; players walk on the flat real floor beneath (collidable rays find it).
local tileLength = 0
for _, tile in caveVisuals.FloorTiles:GetChildren() do
 assert(tile:IsA("MeshPart") and tile:GetAttribute("SourceModelId") == cave.FloorTileModel, tile:GetFullName())
 assert(tile.CFrame.UpVector.Y < -0.999 and math.abs(tile.CFrame.LookVector.X) > 0.999, tile.Name .. " lies flat, modelled face up, along the alley")
 assert(tile.Size.Z >= halfWalk * 2 and math.abs(tile.Position.X) < 0.01, tile.Name .. " spans the walkway")
 assert(tile.Position.Y - tile.Size.Y / 2 >= caveTop and tile.Position.Y + tile.Size.Y / 2 <= caveTop + cave.FloorTileRelief + 0.01 and cave.FloorTileRelief <= 0.5, tile.Name .. " is low on the floor")
 assert(math.abs(tile.Position.Z - caveZ) + tile.Size.X / 2 <= caveLen / 2 + 0.01, tile.Name .. " stays in the zone")
 tileLength += tile.Size.X
end
assert(#caveVisuals.FloorTiles:GetChildren() >= 1 and math.abs(tileLength - caveLen) < 0.01, "ice tiles cover the walking floor end to end")
local solid = RaycastParams.new()
solid.RespectCanCollide = true
solid.FilterType = Enum.RaycastFilterType.Exclude
local bodies = {}
for _, plr in game.Players:GetPlayers() do if plr.Character then table.insert(bodies, plr.Character) end end
solid.FilterDescendantsInstances = bodies
for z = caveStart - 1, caveEnd + 1, -7 do
 for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
  local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), solid)
  -- The alley's own floor (or a distance marker strip on it), never anything from the zone.
  local flat = hit and (hit.Instance == workspace.Alley.Floor and math.abs(hit.Position.Y - 1) < 0.01 or string.match(hit.Instance.Name, "^Marker_") and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11)
  assert(flat, ("the walking surface at x=%.1f z=%.1f is %s"):format(x, z, hit and hit.Instance:GetFullName() or "missing"))
 end
end
-- The start sign stays in front of the cave mouth.
assert(math.abs(crystal.Gate.Position.Z - caveStart) < 0.01, "the sign stands at the zone start")
-- Spits fly through the roof: a shot's flight is computed (LaunchMath.arcPoint, as clients draw it) and nothing
-- on its path queries the world, and every cave part is CanCollide, CanQuery and CanTouch off, so the roof
-- cannot stop, deflect or shorten one. Along the arc of a spit that crosses the roof, raycasts and
-- spit-ball-sized overlap queries find no cave part.
local LaunchMath = require(game.ReplicatedStorage.Shared.LaunchMath)
local TunnelBreach = require(game.ServerScriptService.Server.TunnelBreach)
local breachConfig = require(game.ReplicatedStorage.Shared.Config).TunnelBreach
local spitFrom, spitTo = Vector3.new(2, 1, 0), Vector3.new(2, 1, -350)
local spitApex = LaunchMath.apexHeight(350)
local crossAt, crossT = TunnelBreach.crossing(spitFrom, spitTo, spitApex)
assert(crossAt and crossT and crossT > 0 and crossT < 1 and math.abs(crossAt.Z - caveZ) < caveLen / 2, "a 350-stud spit's arc crosses the roof")
local any = OverlapParams.new()
any.RespectCanCollide = false
local ballSize = require(game.ReplicatedStorage.Shared.Config).Flight.BallSize
local last = spitFrom
for i = 1, 400 do
 local point = LaunchMath.arcPoint(spitFrom, spitTo, spitApex, i / 400)
 local hit = workspace:Raycast(last, point - last)
 assert(not (hit and hit.Instance:IsDescendantOf(tunnel)), "a spit ray meets " .. (hit and hit.Instance:GetFullName() or ""))
 for _, part in workspace:GetPartBoundsInRadius(point, ballSize, any) do
  assert(not part:IsDescendantOf(tunnel), "a spit overlap finds " .. part:GetFullName())
 end
 last = point
end
-- The other side of the crossing check: a spit landing before the tunnel or flying over it breaks nothing.
assert(TunnelBreach.crossing(spitFrom, Vector3.new(2, 1, -200), LaunchMath.apexHeight(200)) == nil, "a short spit breaks no roof")
assert(TunnelBreach.crossing(spitFrom, Vector3.new(2, 1, -900), LaunchMath.apexHeight(900)) == nil, "a long spit passes over")
-- The hole: only roof pieces near the crossing hide (Transparency only; collision, query and touch stay off),
-- at most MaxHoles at once (the oldest heals early), and every piece shows again when its holes heal.
TunnelBreach.healAll()
local roofPieces = TunnelBreach.roof()
assert(roofPieces and #roofPieces > 0, "roof pieces")
for _, p in roofPieces do
 local lo = cornerExtent({p})
 assert(lo.Y >= caveTop + cave.TunnelClearHeight - 0.01 and p:IsDescendantOf(tunnel), p:GetFullName() .. " is not roof")
end
local before = {}
for _, p in partsOf(tunnel) do before[p] = p.Transparency end
local hole = TunnelBreach.breach(crossAt, 0.5)
assert(hole and #hole.parts > 0, "the breach opens a hole")
for _, p in hole.parts do
 assert(p.Transparency == 1 and table.find(roofPieces, p) and (p.Position - crossAt).Magnitude <= breachConfig.HoleRadius + p.Size.Magnitude / 2, p:GetFullName() .. " hole piece")
 assert(not p.CanCollide and not p.CanQuery and not p.CanTouch, p:GetFullName() .. " stays noninteractive")
end
local holes = {hole}
for i = 1, breachConfig.MaxHoles do
 table.insert(holes, TunnelBreach.breach(crossAt + Vector3.new(0, 0, -30 * i), 0.5))
end
assert(#TunnelBreach.openHoles() == breachConfig.MaxHoles and holes[1].healed, "at most MaxHoles open; the oldest healed first")
task.wait(0.8)
assert(#TunnelBreach.openHoles() == 0, "holes heal")
for _, p in partsOf(tunnel) do assert(p.Transparency == before[p], p:GetFullName() .. " did not heal") end
for _, wall in crystal:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then assert(wall.CanCollide and wall.Size.Y == 14, wall.Name .. " is unchanged") end
end
-- Cloud Kingdom has two pairs of unchanged walls, eight skins and one uninterrupted brick surface.
local cloud
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:GetAttribute("Theme") == "Cloud Kingdom" then cloud = zone end
end
local decor = cloud.ImportedStaticVisuals
local brick = decor.SuppliedFloor
local length, centre = cloud.Floor.Size.Z, cloud.Floor.Position.Z
assert(brick.Material == Enum.Material.Brick and brick.Size == cloud.Floor.Size and brick.Position == Vector3.new(0, 1.055, centre))
assert(#decor.WallPanels:GetChildren() == 8 and length == 70)
for i = 0, 1 do
 for _, side in {-1, 1} do
  local wall = cloud[("Wall%d_%d"):format(i, side)]
  assert(wall.CanCollide and wall.CanQuery and wall.Size == Vector3.new(2, 14, length / 2))
  assert(wall.Position == Vector3.new(side * (HW + 1), 7, centre + (0.5 - i) * length / 2))
  for _, normal in {-1, 1} do
   local panel = decor.WallPanels[wall.Name .. (if normal == 1 then "Right" else "Left")]
   assert(panel.CFrame.LookVector:Dot(Vector3.xAxis * normal) > 0.999 and panel.CFrame.UpVector.Y > 0.999)
   assert((panel.Size - Vector3.new(wall.Size.Z, 14, 0.3)).Magnitude < 0.001)
   assert((panel.Position - wall.Position - Vector3.xAxis * normal * 1.14).Magnitude < 0.001)
   assert(math.abs(panel.Position.X) - panel.Size.Z / 2 > HW - 0.3, "clear centre lane")
   local front = 0
   for _, face in panel:GetChildren() do
    if face.Face == Enum.NormalId.Front and face.Texture ~= "" then front += 1 end
   end
   assert(front == 3, "tiled front and both decals")
  end
 end
end
local lane = OverlapParams.new()
lane.FilterDescendantsInstances = bodies
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, centre), Vector3.new(2 * HW - 1, 12.5, length - 0.2), lane) == 0, "cloud walkway blocked")
local rays = RaycastParams.new()
rays.FilterDescendantsInstances = bodies
for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
 for _, y in {1.25, 2, 4, 8, 12} do
  assert(not workspace:Raycast(Vector3.new(x, y, centre + length / 2 - 0.1), Vector3.new(0, 0, 0.2 - length), rays), "cloud lane hit")
 end
 for z = centre - length / 2 + 1, centre + length / 2 - 1, 2 do
  local hit = workspace:Raycast(Vector3.new(x, 10, z), -20 * Vector3.yAxis, solid)
  assert(hit and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11 and hit.Position.Y >= 0.99, "flat collision floor")
 end
end
-- Sample both a landing in the zone and a shot beyond it, filtering to the new visuals only.
rays.FilterType, lane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
rays.FilterDescendantsInstances, lane.FilterDescendantsInstances = {decor}, {decor}
for _, z in {centre, centre - length} do
 local target, previous = Vector3.new(2, 1, z), spitFrom
 for step = 1, 500 do
  local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
  assert(not workspace:Raycast(previous, point - previous, rays), "cloud spit ray")
  assert(#workspace:GetPartBoundsInRadius(point, ballSize, lane) == 0, "cloud spit overlap")
  previous = point
 end
 assert((previous - target).Magnitude < 0.001)
end
-- Candy Valley: two entrance stands, wall-top pads, a brick floor, sprinkle skins on unchanged walls, candy
-- clouds and a sky canopy. The walkway stays clear, the collision floor flat, and spits meet nothing.
local candy
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:GetAttribute("Theme") == "Candy Valley" then candy = zone end
end
local sweets = require(game.ReplicatedStorage.Shared.Config).ZoneDressing["Candy Valley"]
local flight = require(game.ReplicatedStorage.Shared.Config).Flight
local cv = candy.ImportedStaticVisuals
local cLen, cMid = candy.Floor.Size.Z, candy.Floor.Position.Z
local cStart, cEnd = cMid + cLen / 2, cMid - cLen / 2
assert(cLen == 150 and math.abs(candy.Gate.Position.Z - cStart) < 0.01, "candy zone and sign")
-- Twelve unchanged collision walls, each with a sprinkle skin on both faces: full height from below the
-- ground, the plate's 0.4-stud thickness, its image tiled on the face turned away from the wall.
local cWalls = 0
for _, wall in candy:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  cWalls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Transparency == 0 and (wall.Size - Vector3.new(2, 14, 25)).Magnitude < 1e-3 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  for _, normal in {-1, 1} do
   local skin = cv.CandyWalls[wall.Name .. (if normal == 1 then "Right" else "Left")]
   assert(skin.CFrame.UpVector:Dot(Vector3.xAxis * normal) > 0.999 and math.abs(skin.CFrame.RightVector.Z) > 0.999, skin.Name .. " faces away from the wall, along it")
   assert((skin.Size - Vector3.new(wall.Size.Z, 0.4, 14)).Magnitude < 1e-3 and math.abs(skin.Position.Z - wall.Position.Z) < 1e-3, skin.Name .. " covers the wall")
   assert(math.abs(skin.Position.Y - 7) < 1e-3, skin.Name .. " stands from y = 0 (below the floor) to the wall top")
   assert(math.abs(skin.Position.X) - 0.2 >= HW - 0.41 and math.abs(skin.Position.X) + 0.2 <= HW + 2.41, skin.Name .. " hugs the wall, centre lane clear")
   local tex = skin:FindFirstChildOfClass("Texture")
   assert(tex and tex.Face == Enum.NormalId.Top and tex.Texture == "rbxassetid://22598391" and tex.StudsPerTileU == sweets.WallSkinTile and not skin:FindFirstChildOfClass("Decal"), skin.Name .. " tiled sprinkles")
  end
 end
end
assert(cWalls == 12 and #cv.CandyWalls:GetChildren() == 24, "twenty-four skins on twelve walls")
-- Brick floor: flat at the overlay level, inside the walking floor, wall to wall and end to end.
local bricks = cv.CandyFloor:GetChildren()
local bLo, bHi = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
for _, b in bricks do
 assert(b:IsA("Part") and math.abs(b.Size.Y - 0.04) < 1e-4 and math.abs(b.Position.Y - 1.055) < 1e-4 and b.CFrame.UpVector.Y > 0.9999, b:GetFullName() .. " lies flat")
 assert(math.abs(b.Position.X) + b.Size.X / 2 <= HW + 0.001 and math.abs(b.Position.Z - cMid) + b.Size.Z / 2 <= cLen / 2 + 0.001, b:GetFullName() .. " stays on the walking floor")
 bLo = bLo:Min(b.Position - b.Size / 2)
 bHi = bHi:Max(b.Position + b.Size / 2)
end
assert(math.abs(bLo.X + HW) < 1e-3 and math.abs(bHi.X - HW) < 1e-3 and math.abs(bLo.Z - cEnd) < 1e-3 and math.abs(bHi.Z - cStart) < 1e-3, "bricks reach both walls and both ends")
local covered, samples = 0, 0
for z = cEnd + 0.25, cStart - 0.25, 0.5 do
 for x = -(HW - 0.25), HW - 0.25, 0.5 do
  samples += 1
  for _, b in bricks do
   local d = Vector3.new(x, 1.055, z) - b.Position
   if math.abs(d.X) <= b.Size.X / 2 and math.abs(d.Z) <= b.Size.Z / 2 then covered += 1 break end
  end
 end
end
assert(covered / samples >= 0.99, ("bricks cover %.1f%% of the floor"):format(100 * covered / samples))
-- Wall-top pads: big, on the rim above head height, at most WallTopReach over the walkway, end to end on both
-- sides and at least a stud clear of the gate posts at either end.
local padZ, padOuter = {[-1] = {}, [1] = {}}, 0
for _, pad in cv.WallTopPads:GetChildren() do
 local inner = math.abs(pad.Position.X) - pad.Size.X / 2
 assert(pad:FindFirstChildOfClass("SpecialMesh") and pad.Size.X >= 12 and pad.Size.Y >= 3.4, pad.Name .. " is big")
 assert(inner >= HW - sweets.WallTopReach - 1e-3 and inner < HW and sweets.WallTopReach <= 2, pad.Name .. " barely overhangs the walkway")
 assert(pad.Position.Y - pad.Size.Y / 2 >= 14.6 - 1e-3, pad.Name .. " sits on the rim")
 assert(math.abs(pad.Position.Z - cMid) + pad.Size.Z / 2 <= cLen / 2 - 1, pad.Name .. " clears the gate posts")
 padOuter = math.max(padOuter, inner + pad.Size.X)
 table.insert(padZ[math.sign(pad.Position.X)], pad.Position.Z)
end
for _, side in {-1, 1} do
 table.sort(padZ[side])
 assert(#padZ[side] == 11 and padZ[side][1] - cEnd < 7 and cStart - padZ[side][11] < 7, "pads line the whole wall top")
end
-- Entrance stands: full height on the ground just past the gate, outside the walls, the pads and the sign.
local gateHalf = candy.Gate.Size.X / 2
assert(padOuter < sweets.StandInner and gateHalf < sweets.StandInner, "pads and sign end before the stands")
for _, side in {-1, 1} do
 local stand = cv["CandyStand_" .. side]
 local _, size = stand:GetBoundingBox()
 assert(math.abs(size.Y - sweets.StandHeight) < 0.01, "stand height")
 local lo, hi = cornerExtent(partsOf(stand))
 assert(math.sign(lo.X + hi.X) == side and math.min(math.abs(lo.X), math.abs(hi.X)) >= sweets.StandInner - 0.01, "stand " .. side .. " is outside the lane, pads and sign")
 assert(hi.Z <= cStart - sweets.StandAt + 0.01 and lo.Z >= cStart - 15, "stand " .. side .. " is just past the gate")
 assert(math.abs(lo.Y - 1) < 0.05, "stand " .. side .. " stands on the ground")
end
-- Candy clouds above the walkway, high over players, the sign and the usual camera; the sky canopy above the
-- highest any spit flies, over this zone only.
for i, cloud in cv.CandyClouds:GetChildren() do
 local mesh = cloud:FindFirstChildOfClass("SpecialMesh")
 assert(mesh and (mesh.Scale * sweets.CloudMeshSize - cloud.Size).Magnitude < 1e-3, cloud.Name .. " part matches the drawn mesh")
 assert(cloud.Position.Y - cloud.Size.Y / 2 >= sweets.CloudBottom - 0.01 and sweets.CloudBottom >= candy.Gate.Position.Y + candy.Gate.Size.Y / 2 + 10, cloud.Name .. " floats high")
 assert(math.abs(cloud.Position.X) <= HW and math.abs(cloud.Position.Z - cMid) < cLen / 2, cloud.Name .. " is over the walkway")
end
assert(#cv.CandyClouds:GetChildren() == #sweets.CloudAt, "candy clouds")
local canopy = cv.CandySky
assert(canopy.Transparency == 1 and canopy.Position.Y - canopy.Size.Y / 2 > flight.ApexMax + flight.BallSize and canopy.Size.Z == cLen and canopy.Position.Z == cMid, "sky canopy over the zone, above every spit")
local images = 0
for _, d in canopy:GetChildren() do
 if d:IsA("Decal") and d.Texture == sweets.SkyTexture then images += 1 end
end
assert(images == 2, "sky image on both faces")
-- Decor is invisible to queries, so prove the walkway by bounds: nothing but the floor bricks enters the space
-- players and the chase use (across the lane, from just above the floor to above the walls).
for _, p in cv:GetDescendants() do
 if p:IsA("BasePart") and not p:IsDescendantOf(cv.CandyFloor) then
  local lo, hi = cornerExtent({p})
  local inside = hi.X > -(HW - 0.5) and lo.X < HW - 0.5 and hi.Y > 1.1 and lo.Y < 14.5 and hi.Z > cEnd and lo.Z < cStart
  assert(not inside, p:GetFullName() .. " enters the candy walkway")
 end
end
local cOverlap = OverlapParams.new()
cOverlap.FilterDescendantsInstances = bodies
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, cMid), Vector3.new(2 * HW - 1, 12.5, cLen - 0.2), cOverlap) == 0, "candy walkway blocked")
local cRays = RaycastParams.new()
cRays.FilterDescendantsInstances = bodies
for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
 for _, y in {1.25, 2, 4, 8, 12} do
  local hit = workspace:Raycast(Vector3.new(x, y, cStart - 0.1), Vector3.new(0, 0, 0.2 - cLen), cRays)
  assert(not hit, ("candy lane ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
 for z = cEnd + 1, cStart - 1, 2 do
  local hit = workspace:Raycast(Vector3.new(x, 10, z), -20 * Vector3.yAxis, solid)
  assert(hit and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11 and hit.Position.Y >= 0.99, "flat candy collision floor")
 end
end
-- Spits landing in the zone and flying beyond it: no ray or spit-sized overlap meets any candy decor.
local sweetRays, sweetLane = RaycastParams.new(), OverlapParams.new()
sweetRays.FilterType, sweetLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
sweetRays.FilterDescendantsInstances, sweetLane.FilterDescendantsInstances = {cv}, {cv}
for _, z in {cMid, cEnd - 200} do
 local target, previous = Vector3.new(2, 1, z), spitFrom
 for step = 1, 500 do
  local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
  assert(not workspace:Raycast(previous, point - previous, sweetRays), "candy spit ray")
  assert(#workspace:GetPartBoundsInRadius(point, ballSize, sweetLane) == 0, "candy spit overlap")
  previous = point
 end
end
-- Grassland (the first zone, Common): vine walls on both faces of unchanged walls, a grass floor, two tiki idols
-- at the front, tiki torches along both walls behind them, and palms outside the walls and in front of the gate.
-- The centre lane stays clear from the floor to the sky, the collision floor flat, the safe line, pad, sign and
-- spawns uncovered, and spits meet nothing.
local grass
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:GetAttribute("Theme") == "Grassland" then grass = zone end
end
local gCfg = require(game.ReplicatedStorage.Shared.Config)
local green = gCfg.ZoneDressing.Grassland
local gv = grass.ImportedStaticVisuals
local gLen, gMid = grass.Floor.Size.Z, grass.Floor.Position.Z
local gStart, gEnd = gMid + gLen / 2, gMid - gLen / 2
local lane = green.LaneHalfWidth
assert(gLen == 100 and gStart == gCfg.World.SafeLineZ and math.abs(grass.Gate.Position.Z - gStart) < 0.01, "first zone starts at the safe line, sign at its start")
-- Eight unchanged collision walls, each with whole vine panels on both faces: vines (green Slate) facing away from
-- the wall, the panel's back on the wall's face, full height from below the floor, end to end along the wall.
local gWalls = 0
for _, wall in grass:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  gWalls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Transparency == 0 and (wall.Size - Vector3.new(2, 14, 25)).Magnitude < 1e-3 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  for _, normal in {-1, 1} do
   local face = wall.Position.X + normal * wall.Size.X / 2
   local covered = 0
   for i = 1, 10 do
    local panel = gv.VineWalls:FindFirstChild(wall.Name .. (if normal == 1 then "Right" else "Left") .. i)
    if not panel then break end
    local lo, hi = cornerExtent(partsOf(panel))
    assert(math.abs((if normal == 1 then lo.X else hi.X) - face) < 0.01 and math.abs(hi.X - lo.X) > 1.2, panel.Name .. " backs onto the wall face and keeps its depth")
    assert(math.abs(lo.Y - green.VineBottom) < 0.01 and math.abs(hi.Y - green.VineHeight) < 0.01, panel.Name .. " full height from below the floor")
    assert(lo.Z >= wall.Position.Z - wall.Size.Z / 2 - 0.01 and hi.Z <= wall.Position.Z + wall.Size.Z / 2 + 0.01, panel.Name .. " stays on its wall")
    covered += hi.Z - lo.Z
    -- Vines face out: the green slats stand farther from the wall than the wooden posts.
    local slat, post = 0, 0
    for _, p in partsOf(panel) do
     local d = math.abs(p.Position.X - face)
     if p.Material == Enum.Material.Slate then slat = math.max(slat, d) elseif p.Material == Enum.Material.Wood then post = math.max(post, d) end
    end
    assert(slat > post, panel.Name .. " turns its vines away from the wall")
   end
   assert(math.abs(covered - wall.Size.Z) < 0.05, wall.Name .. " vines cover it end to end on side " .. normal)
  end
 end
end
assert(gWalls == 8 and #gv.VineWalls:GetChildren() == 48, "forty-eight vine panels on eight walls")
-- Grass floor: one flat plate over the whole walking floor, the pack's grass image tiled, the dirt images gone.
local gFloor = gv.SuppliedFloor
local gTex = gFloor:FindFirstChildOfClass("Texture")
assert(gFloor:GetAttribute("SourceModelId") == green.GrassFloorModel and (gFloor.Size - Vector3.new(2 * HW, 0.04, gLen)).Magnitude < 1e-3 and (gFloor.Position - Vector3.new(0, 1.055, gMid)).Magnitude < 1e-3 and gFloor.CFrame.UpVector.Y > 0.9999, "grass floor end to end, flat")
assert(gTex and gTex.Face == Enum.NormalId.Top and gTex.Texture == "rbxassetid://7198833394" and gTex.StudsPerTileU == green.GrassFloorTile and not gFloor:FindFirstChildOfClass("Decal"), "tiled grass")
-- Two tiki idols at the front, one against each wall, out of the centre lane, standing on the floor.
local idolZ = math.huge
for _, side in {-1, 1} do
 local idol = gv["TikiIdol_" .. side]
 local lo, hi = cornerExtent(partsOf(idol))
 assert(math.abs(hi.Y - lo.Y - green.TikiHeight) < 0.01 and math.abs(lo.Y - 1.08) < 0.01, idol.Name .. " stands on the floor")
 assert(math.sign(lo.X + hi.X) == side and math.min(math.abs(lo.X), math.abs(hi.X)) >= lane and math.max(math.abs(lo.X), math.abs(hi.X)) <= HW, idol.Name .. " against its wall, lane clear")
 -- ASK-54: "the front" is just past the launch pad, which now covers the first 18 studs past the gate.
 local padFar = gCfg.World.PadPosition.Z - gCfg.Shot.PadDepth / 2
 assert(hi.Z < padFar and lo.Z >= gStart - green.TikiAt - 3, idol.Name .. " is at the front, past the launch pad")
 idolZ = math.min(idolZ, lo.Z)
end
-- Tiki torches: nine per side behind the idols to the zone's end, against the walls, out of the lane, with their
-- flame point on top for the client.
local torchCount = {[-1] = 0, [1] = 0}
local torchZ = -math.huge
for _, torch in gv.TikiTorches:GetChildren() do
 local lo, hi = cornerExtent(partsOf(torch))
 local side = math.sign(lo.X + hi.X)
 torchCount[side] += 1
 assert(math.abs(hi.Y - lo.Y - green.TorchHeight) < 0.01 and math.abs(lo.Y - 1.08) < 0.01, torch.Name .. " stands on the floor")
 assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= lane and math.max(math.abs(lo.X), math.abs(hi.X)) <= HW, torch.Name .. " against its wall, lane clear")
 assert(hi.Z < idolZ and lo.Z >= gEnd, torch.Name .. " is behind the idols, inside the zone")
 local flame = torch:GetAttribute("FlameAt")
 assert(typeof(flame) == "Vector3" and math.abs(flame.Y - hi.Y) < 0.01 and flame.X > lo.X and flame.X < hi.X and flame.Z > lo.Z and flame.Z < hi.Z, torch.Name .. " flame point on its bowl")
 torchZ = math.max(torchZ, hi.Z)
end
assert(torchCount[-1] == green.TorchCount and torchCount[1] == green.TorchCount and green.TorchCount >= 6, "torches line both walls")
-- Palms: every part outside the walls (so no canopy over the walkway and the sky above it open); four Big Palm
-- Trees per side; those beside the zone stay within its length, those in front of the gate stay past the safe
-- line, outside the gate posts and the sign, and clear of the shops and every spawn.
local bigs, mixed, front = {[-1] = 0, [1] = 0}, 0, 0
local shopBoxes = {}
for _, shop in workspace.Shops:GetChildren() do
 local slo, shi = cornerExtent(partsOf(shop))
 table.insert(shopBoxes, {slo, shi})
end
local gateHalf = grass.Gate.Size.X / 2
for _, palm in gv:GetChildren() do
 if string.match(palm.Name, "^Palm_") then
  local lo, hi = cornerExtent(partsOf(palm))
  local side = math.sign(lo.X + hi.X)
  for _, p in partsOf(palm) do
   local plo, phi = cornerExtent({p})
   assert(plo.X >= HW + 1 - 1e-3 or phi.X <= -(HW + 1) + 1e-3, p:GetFullName() .. " reaches over the walkway")
  end
  -- Grounded; a Realistic Palm Tree sinks PalmRootSink of its height so its splayed roots are buried.
  local placed = green.Palms[tonumber(string.match(palm.Name, "_(%d+)$"))]
  local sink = if placed.Variant then green.PalmRootSink[placed.Variant] else 0
  assert(placed.Id ~= "99808919561383" or sink >= 0.1, palm.Name .. " roots are buried")
  assert(math.abs(lo.Y - (0.8 - sink * (hi.Y - lo.Y))) < 0.01, palm.Name .. " stands on the ground")
  if palm:GetAttribute("SourceModelId") == "94670173895645" then bigs[side] += 1 assert(hi.Y - lo.Y >= 50, palm.Name .. " is big") else mixed += 1 end
  if lo.Z > gStart then
   front += 1
   assert(lo.Z >= gStart + green.PalmFrontClear - 0.01 and math.min(math.abs(lo.X), math.abs(hi.X)) > gateHalf + 1, palm.Name .. " stays off the safe line and the sign")
   for _, b in shopBoxes do
    assert(hi.X < b[1].X or lo.X > b[2].X or hi.Z < b[1].Z or lo.Z > b[2].Z, palm.Name .. " stands in a shop")
   end
  else
   assert(lo.Z >= gEnd - 0.01 and hi.Z <= gStart + 0.01, palm.Name .. " stays beside the zone")
  end
  for _, spawn in workspace.Bases:GetDescendants() do
   if spawn:IsA("SpawnLocation") then
    local c = spawn.Position
    local dx, dz = math.max(lo.X - c.X, 0, c.X - hi.X), math.max(lo.Z - c.Z, 0, c.Z - hi.Z)
    assert(math.sqrt(dx * dx + dz * dz) > 30, palm.Name .. " is near a spawn")
   end
  end
 end
end
assert(bigs[-1] == 4 and bigs[1] == 4 and mixed >= 4 and front >= 2, "four big palms per side, mixed palms among them and in front of the gate")
assert(#grass.Scenery:GetChildren() == 0, "the palms replace the blob trees")
-- Nothing decorative enters the centre lane at any height (sky open over the run), nothing over the walkway rises
-- above the walls, and nothing across the alley's opening lies on the safe line (the vine panels only cover the
-- collision walls and gate posts already standing on it; palms in front stay past it, checked above).
for _, p in gv:GetDescendants() do
 if p:IsA("BasePart") and p ~= gFloor then
  local lo, hi = cornerExtent({p})
  assert(not (hi.X > -lane and lo.X < lane and hi.Y > 1.1 and hi.Z > gEnd - 1 and lo.Z < gStart + 1), p:GetFullName() .. " enters the centre lane")
  if hi.X > -HW and lo.X < HW and hi.Z > gEnd and lo.Z < gStart then assert(hi.Y <= 14.01, p:GetFullName() .. " covers the walkway's sky") end
  if not p:IsDescendantOf(gv.VineWalls) and hi.X > -(HW + 1) and lo.X < HW + 1 then assert(hi.Z < 11 or lo.Z > 13, p:GetFullName() .. " lies on the safe line") end
 end
end
local safeLine = workspace.SafeLine.SafeLine
assert((safeLine.Size - Vector3.new(120, 0.2, 2)).Magnitude < 1e-3 and safeLine.Position.Y + safeLine.Size.Y / 2 > gFloor.Position.Y + gFloor.Size.Y / 2, "the safe line shows above the grass")
-- In the live world nothing in the walkway can be queried or collided with: an overlap query of the whole walkway
-- finds only players' characters, and rays along it hit nothing.
local gOverlap = OverlapParams.new()
gOverlap.FilterDescendantsInstances = bodies
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, gMid), Vector3.new(2 * HW - 1, 12.5, gLen - 0.2), gOverlap) == 0, "grassland walkway blocked")
local gRays = RaycastParams.new()
gRays.FilterDescendantsInstances = bodies
for _, x in {-(HW - 0.5), -lane, 0, lane, HW - 0.5} do
 for _, y in {1.5, 2, 4, 8, 12} do
  local hit = workspace:Raycast(Vector3.new(x, y, gStart - 0.1), Vector3.new(0, 0, 0.2 - gLen), gRays)
  assert(not hit, ("grassland lane ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
 -- The collision floor stays flat: the alley floor, its marker strips, or the lobby floor, launch pad and safe
 -- line strip it meets (all unchanged, at most 0.21 studs above the floor).
 for z = gEnd + 1, gStart - 1, 2 do
  local hit = workspace:Raycast(Vector3.new(x, 10, z), -20 * Vector3.yAxis, solid)
  local owner = hit and hit.Instance.Parent
  local ok = hit and (owner == workspace.Alley or owner == workspace.Lobby or owner == workspace.SafeLine) and hit.Position.Y >= 0.99 and hit.Position.Y <= 1.21
  assert(ok, ("grassland floor at x=%.1f z=%.1f is %s"):format(x, z, hit and hit.Instance:GetFullName() or "missing"))
 end
end
-- Spits landing in the zone and flying beyond it: no ray or spit-sized overlap meets any decor, and (since decor is
-- CanQuery off) no point of the arc comes within a ball's size of any decorative part's bounds.
local gBoxes = {}
for _, p in gv:GetDescendants() do
 if p:IsA("BasePart") and p ~= gFloor then
  local lo, hi = cornerExtent({p})
  table.insert(gBoxes, {lo, hi})
 end
end
local grassRays, grassLane = RaycastParams.new(), OverlapParams.new()
grassRays.FilterType, grassLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
grassRays.FilterDescendantsInstances, grassLane.FilterDescendantsInstances = {gv}, {gv}
for _, z in {gMid, gEnd - 200} do
 local target, previous = Vector3.new(2, 1, z), spitFrom
 for step = 1, 500 do
  local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
  assert(not workspace:Raycast(previous, point - previous, grassRays), "grassland spit ray")
  assert(#workspace:GetPartBoundsInRadius(point, ballSize, grassLane) == 0, "grassland spit overlap")
  if point.Y > 1.2 then
   for _, b in gBoxes do
    local inside = point.X > b[1].X - ballSize and point.X < b[2].X + ballSize and point.Y > b[1].Y - ballSize and point.Y < b[2].Y + ballSize and point.Z > b[1].Z - ballSize and point.Z < b[2].Z + ballSize
    assert(not inside, ("grassland spit arc meets decor at (%.1f, %.1f, %.1f)"):format(point.X, point.Y, point.Z))
   end
  end
  previous = point
 end
end
print(("Grassland: %d vine panels, %d torches, 2 tiki idols, %d palms"):format(#gv.VineWalls:GetChildren(), #gv.TikiTorches:GetChildren(), bigs[-1] + bigs[1] + mixed))
-- Black Hole (the tenth zone, Cosmic): a swirl disc lying flat in the middle of the walkway and a grey see-through
-- pillar of the same diameter straight up from it. Both are anchored and invisible to every query, so players walk
-- and run through them, rays and overlap queries pass them by, and spits fly through unchanged; the walls and the
-- floor are untouched.
local hole
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:GetAttribute("Theme") == "Black Hole" then hole = zone end
end
local hCfg = gCfg.ZoneDressing["Black Hole"]
local hv = hole.ImportedStaticVisuals
local hLen, hMid = hole.Floor.Size.Z, hole.Floor.Position.Z
local hStart, hEnd = hMid + hLen / 2, hMid - hLen / 2
local disc, pillar = hv:FindFirstChild("BlackHole") :: BasePart, hv:FindFirstChild("BlackHolePillar") :: Part
assert(disc and pillar and disc:GetAttribute("SourceModelId") == hCfg.BlackHoleModel, "black hole and pillar exist")
-- The walls and floor are exactly as WorldBuilder makes them: eight (zone-length) wall blocks, 14 high, collidable.
assert((hole.Floor.Size - Vector3.new(2 * HW, 0.04, hLen)).Magnitude < 1e-3 and hole.Floor.Position.X == 0 and math.abs(hole.Floor.Position.Y - 1.02) < 1e-4 and hole.Floor.Material == Enum.Material.Brick and not hole.Floor.CanCollide, "floor unchanged")
local hWalls = 0
for _, wall in hole:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  hWalls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Transparency == 0 and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7 and wall.Material == Enum.Material.Brick, wall.Name .. " is unchanged")
 end
end
-- The zone's visuals are the two new parts plus the Black Brick Wall (101651862787665) scenery models outside the walls, as before.
local added = {}
for _, item in hv:GetChildren() do
 if item ~= disc and item ~= pillar then
  assert(string.match(item.Name, "^Asset_101651862787665_%-?1$"), item.Name .. " is not part of the earlier Black Hole zone")
  table.insert(added, item)
 end
end
assert(hWalls >= 2 and #added == 2 and not hv:FindFirstChild("SuppliedFloor") and not hv:FindFirstChild("WallPanels") and not hv:FindFirstChild("WallSkins"), "no wall or floor changes, only the two new parts")
-- The disc: dead centre both ways, flat, thin, just over the floor (the floor's top is 1.04), the swirl on its top.
local disc2 = disc.Size
assert(math.abs(disc.Position.X) < 1e-3 and math.abs(disc.Position.Z - hMid) < 1e-3, "black hole is in the middle of the zone and the walkway")
assert(disc.CFrame.UpVector.Y > 0.99999 and disc.CFrame.RightVector.Y == 0 and disc2.Y <= 0.2001 and math.abs(disc2.X - hCfg.BlackHoleDiameter) < 1e-3 and math.abs(disc2.Z - hCfg.BlackHoleDiameter) < 1e-3, "black hole is flat, thin and round")
assert(disc.Position.Y - disc2.Y / 2 >= 1.04 and disc.Position.Y - disc2.Y / 2 <= 1.15 and disc.Position.Y + disc2.Y / 2 < 1.4, "black hole lies flat just above the floor, nothing to trip on")
local swirl = disc:FindFirstChildOfClass("Decal")
assert(swirl and swirl.Face == Enum.NormalId.Top and swirl.Texture == "rbxassetid://43997508" and swirl.Transparency == 0 and disc.Transparency == 1, "the swirl shows on its top face")
-- The pillar: upright, directly over the disc, the same diameter, starting on the disc and running to the sky,
-- grey and see-through.
assert(pillar.Shape == Enum.PartType.Cylinder and math.abs(pillar.CFrame.RightVector.Y) > 0.99999, "pillar is an upright cylinder")
assert(math.abs(pillar.Position.X - disc.Position.X) < 1e-3 and math.abs(pillar.Position.Z - disc.Position.Z) < 1e-3, "pillar is directly above the black hole")
assert(math.abs(pillar.Size.Y - disc2.X) < 1e-3 and math.abs(pillar.Size.Z - disc2.X) < 1e-3, "pillar has the black hole's diameter")
assert(pillar.Size.X == hCfg.PillarHeight and pillar.Size.X >= 1000 and math.abs(pillar.Position.Y - pillar.Size.X / 2 - (disc.Position.Y + disc2.Y / 2)) < 1e-3, "pillar starts on the black hole and runs far up")
local greyR, greyG, greyB = pillar.Color.R, pillar.Color.G, pillar.Color.B
assert(math.abs(greyR - greyG) < 0.05 and math.abs(greyG - greyB) < 0.05 and greyR > 0.3 and greyR < 0.8, "pillar is grey")
assert(pillar.Transparency >= 0.7 and pillar.Transparency < 1 and pillar.Material == hCfg.PillarMaterial, "pillar is translucent")
assert(not pillar.CastShadow and not disc.CastShadow, "no shadows")
-- The scenery models stand outside the walls, so nothing but the two new parts is anywhere near the walkway.
for _, model in added do
 for _, p in partsOf(model) do
  local lo, hi = cornerExtent({p})
  assert(lo.X > HW or hi.X < -HW, p:GetFullName() .. " is outside the walls")
 end
end
-- In the live world nothing here can be queried or collided with: the overlap query of the whole walkway, from
-- the floor to above the walls, finds nothing; so does one around the whole pillar to its top; rays lengthwise and
-- across, at foot, waist and head height and at the disc's own height, pass straight through; and the floor under
-- the black hole is still the plain alley floor.
local hOverlap = OverlapParams.new()
hOverlap.FilterDescendantsInstances = bodies
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, hMid), Vector3.new(2 * HW - 1, 12.5, hLen - 0.2), hOverlap) == 0, "black hole walkway blocked")
-- (from just over the floor, whose own top is 1.04, and the distance marker strips, whose top is 1.1: the wider disc's
-- box reaches a strip 8 studs from the zone's middle)
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 1.11 + pillar.Size.X / 2, hMid), Vector3.new(disc2.X + 2, pillar.Size.X, disc2.Z + 2), hOverlap) == 0, "black hole pillar column is queryable")
local hRays = RaycastParams.new()
hRays.FilterDescendantsInstances = bodies
for _, y in {1.15, 1.2, 1.3, 2, 3, 5, 8, 12, 50, 300, 1400} do
 for _, x in {-(HW - 0.5), -3, 0, 3, HW - 0.5} do
  local hit = workspace:Raycast(Vector3.new(x, y, hStart - 0.1), Vector3.new(0, 0, 0.2 - hLen), hRays)
  assert(not hit, ("black hole lengthwise ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
 for _, dz in {-3, 0, 3} do
  local hit = workspace:Raycast(Vector3.new(-(HW - 0.5), y, hMid + dz), Vector3.new(2 * HW - 1, 0, 0), hRays)
  assert(not hit, ("black hole crosswise ray at y=%.2f dz=%d hits %s"):format(y, dz, hit and hit.Instance:GetFullName() or ""))
 end
end
for _, x in {-4, 0, 4} do
 local down = workspace:Raycast(Vector3.new(x, 10, hMid), -20 * Vector3.yAxis, solid)
 assert(down and down.Instance == workspace.Alley.Floor and math.abs(down.Position.Y - 1) < 0.01, "the floor under the black hole is the alley floor")
end
local upward = workspace:Raycast(Vector3.new(0, 1.05, hMid), Vector3.new(0, 2000, 0), hRays)
assert(not upward, "a ray straight up through the pillar finds nothing")
-- Spits fly through the pillar unchanged: the flight is LaunchMath's (nothing here feeds it), the arcs of spits
-- landing at the middle of the zone and beyond it run through the pillar's volume, and along them rays and
-- ball-sized overlaps (including those filtered to the black hole's own parts) find nothing.
local holeRays, holeLane = RaycastParams.new(), OverlapParams.new()
holeRays.FilterType, holeLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
holeRays.FilterDescendantsInstances, holeLane.FilterDescendantsInstances = {hv}, {hv}
local crossed = 0
for _, z in {hMid, hEnd - 200} do
 local target, previous = Vector3.new(2, 1, z), spitFrom
 for step = 1, 500 do
  local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
  assert(not workspace:Raycast(previous, point - previous, holeRays), "black hole spit ray")
  assert(#workspace:GetPartBoundsInRadius(point, ballSize, holeLane) == 0, "black hole spit overlap")
  if point.Y > 1.4 and math.abs(point.X - pillar.Position.X) < disc2.X / 2 and math.abs(point.Z - pillar.Position.Z) < disc2.X / 2 - ballSize then crossed += 1 end
  previous = point
 end
end
assert(crossed > 0, "a spit lands in and flies through the pillar's column")
print("Black Hole: disc " .. tostring(disc2) .. " at the middle, pillar " .. pillar.Size.X .. " studs, " .. crossed .. " spit samples inside the pillar")
-- Celestial Realm (the ninth zone, Divine, wall Celestial Wave): the white Light (wall) block over the whole walking
-- floor and on both faces and the top of every chase wall, full height from the ground; three Celestial Circles
-- flat on the walkway, 1 stud over the floor, spread along it. All anchored and invisible to every query, so the
-- collision walls and floor underneath are what players touch, and spits fly through.
local celestial
for _, zone in workspace.Alley.Zones:GetChildren() do
 if zone:GetAttribute("Theme") == "Celestial Realm" then celestial = zone end
end
assert(celestial and celestial.Name == "Zone09_Divine" and celestial:GetAttribute("Wall") == "Celestial Wave", "Celestial Realm is the Divine zone")
local cCfg = gCfg.ZoneDressing["Celestial Realm"]
local celV = celestial.ImportedStaticVisuals
local cLen, cMid = celestial.Floor.Size.Z, celestial.Floor.Position.Z
local cStart, cEnd = cMid + cLen / 2, cMid - cLen / 2
local depth = cCfg.LightDepth
-- The collision walls and floor keep WorldBuilder's shape: four wall blocks, 14 high, collidable; a thin non-colliding floor.
assert((celestial.Floor.Size - Vector3.new(2 * HW, 0.04, cLen)).Magnitude < 1e-3 and celestial.Floor.Position.X == 0 and math.abs(celestial.Floor.Position.Y - 1.02) < 1e-4 and not celestial.Floor.CanCollide, "floor shape unchanged")
local cWalls = {}
for _, wall in celestial:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " keeps its collision")
  table.insert(cWalls, wall)
 end
end
assert(#cWalls == 4, "four wall blocks")
-- Neutral Neon at the Play-tuned level (floor 124, walls 130 of 255; Config.ZoneDressing["Celestial Realm"] explains it).
local function white(p: BasePart): boolean
 return p.Material == Enum.Material.Neon and math.abs(p.Color.R - p.Color.G) < 0.03 and math.abs(p.Color.G - p.Color.B) < 0.03 and p.Color.R > 0.45
end
-- The floor: one Light block over the whole walking floor, end to end and wall to wall, thin, just over the real floor.
local light = celV:FindFirstChild("CelestialLight")
local lFloor = light and light:FindFirstChild("LightFloor") :: BasePart
assert(lFloor and lFloor:GetAttribute("SourceModelId") == cCfg.LightModel and white(lFloor), "white Light floor")
assert((lFloor.Size - Vector3.new(2 * HW, 0.04, cLen)).Magnitude < 1e-3 and lFloor.Position.X == 0 and math.abs(lFloor.Position.Z - cMid) < 1e-3 and math.abs(lFloor.Position.Y - 1.055) < 1e-3, "the Light floor covers the walking floor")
-- Each wall: a Light skin on both faces, touching the face, the wall's full length and height from its base on the
-- ground (y 0) to its top (14), and a Light cap over the top across the wall and both skins.
for _, wall in cWalls do
 local wLo, wHi = cornerExtent({wall})
 for _, normal in {-1, 1} do
  local skin = light:FindFirstChild(wall.Name .. (if normal == 1 then "Right" else "Left")) :: BasePart
  assert(skin and skin:GetAttribute("SourceModelId") == cCfg.LightModel and white(skin), wall.Name .. " skin " .. normal)
  local lo, hi = cornerExtent({skin})
  assert(lo.Y <= 0.001 and hi.Y >= 13.999 and math.abs(lo.Z - wLo.Z) < 1e-3 and math.abs(hi.Z - wHi.Z) < 1e-3, skin.Name .. " is full height and length, grounded")
  local face = if normal == 1 then wHi.X else wLo.X
  local near = if normal == 1 then lo.X else hi.X
  assert(math.abs(near - face) <= 0.011 and math.abs(skin.Size.X - depth) < 1e-3, skin.Name .. " lies on the wall face")
 end
 local cap = light:FindFirstChild(wall.Name .. "Top") :: BasePart
 assert(cap and white(cap), wall.Name .. " cap")
 local lo, hi = cornerExtent({cap})
 assert(lo.X <= wLo.X - depth + 1e-3 and hi.X >= wHi.X + depth - 1e-3 and math.abs(lo.Y - wHi.Y) <= 0.011, wall.Name .. " cap covers the top")
 -- The cap's inner edge (the inner skin's walkway face) keeps the walkway clear: nothing inside |x| = HW - depth.
 assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= HW - depth - 0.02, wall.Name .. " skins leave the walkway")
end
assert(#light:GetChildren() == 1 + 3 * #cWalls, "one floor, two faces and a cap per wall")
-- The circles: three Celestial Circle meshes, flat (thickness vertical), CircleDiameter across, centred on the
-- walkway and evenly spread along the zone, the underside CircleLift (1) stud over the Light floor's top (1.075).
local circleFolder = celV:FindFirstChild("CelestialCircles")
assert(circleFolder and #circleFolder:GetChildren() == cCfg.CircleCount and cCfg.CircleCount == 3, "three circles")
for i = 1, 3 do
 local c = circleFolder:FindFirstChild("CelestialCircle" .. i) :: MeshPart
 assert(c and c:IsA("MeshPart") and string.find(c.MeshId, "105397320202882") and c:GetAttribute("SourceModelId") == cCfg.CircleModel, "circle " .. i .. " is the Celestial Circle mesh")
 assert(math.abs(c.CFrame.ZVector.Y) > 0.99999, "circle " .. i .. " lies parallel to the floor")
 assert(math.abs(math.max(c.Size.X, c.Size.Y) - cCfg.CircleDiameter) < 0.01 and c.Size.Z < 0.2, "circle " .. i .. " size")
 local bottom = c.Position.Y - c.Size.Z / 2
 assert(math.abs(bottom - (1.075 + cCfg.CircleLift)) < 1e-3 and cCfg.CircleLift == 1, ("circle %d floats 1 stud over the floor (underside %.3f)"):format(i, bottom))
 assert(math.abs(c.Position.X) < 1e-3 and math.abs(c.Position.Z - (cStart - (i - 0.5) * cLen / 3)) < 1e-3, "circle " .. i .. " is spread along the zone")
 local lo, hi = cornerExtent({c})
 assert(lo.X > -HW + depth and hi.X < HW - depth and lo.Z > cEnd and hi.Z < cStart, "circle " .. i .. " stays on the walkway")
 assert(not c.CastShadow, "circle " .. i .. " casts no shadow")
end
-- Nothing else: the earlier small outside copies of the Light and the circle are gone.
for _, item in celV:GetChildren() do assert(item == light or item == circleFolder, item:GetFullName() .. " is extra") end
-- In the live world nothing here can be queried or collided with: an overlap query of the whole walkway from just
-- over the floor to the wall top finds nothing; rays lengthwise and across, at foot height, through the circles,
-- at waist, head and star height and along the inner skins, pass straight through; and the walking surface is
-- still the flat alley floor (or a distance marker strip on it) everywhere, so there is nothing to trip on.
local cOverlap = OverlapParams.new()
cOverlap.FilterDescendantsInstances = bodies
assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, cMid), Vector3.new(2 * HW - 1, 12.5, cLen - 0.2), cOverlap) == 0, "celestial walkway blocked")
local cRays = RaycastParams.new()
cRays.FilterDescendantsInstances = bodies
for _, y in {1.15, 1.5, 2.1, 2.15, 2.2, 3, 5, 8, 10, 12, 13.5} do
 for _, x in {-(HW - 0.3), -(HW - 0.5), -6, 0, 6, HW - 0.5, HW - 0.3} do
  local hit = workspace:Raycast(Vector3.new(x, y, cStart - 0.1), Vector3.new(0, 0, 0.2 - cLen), cRays)
  assert(not hit, ("celestial lengthwise ray at x=%.1f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
 end
 for i = 1, 3 do
  local z = cStart - (i - 0.5) * cLen / 3
  for _, dz in {-6, 0, 6} do
   local hit = workspace:Raycast(Vector3.new(-(HW - 0.1), y, z + dz), Vector3.new(2 * HW - 0.2, 0, 0), cRays)
   assert(not hit, ("celestial crosswise ray at y=%.2f z=%.1f hits %s"):format(y, z + dz, hit and hit.Instance:GetFullName() or ""))
  end
 end
end
for z = cStart - 0.5, cEnd + 0.5, -3.5 do
 for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
  local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), solid)
  local flat = hit and (hit.Instance == workspace.Alley.Floor and math.abs(hit.Position.Y - 1) < 0.01 or string.match(hit.Instance.Name, "^Marker_") and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11)
  assert(flat, ("the celestial walking surface at x=%.1f z=%.1f is %s"):format(x, z, hit and hit.Instance:GetFullName() or "missing"))
 end
end
-- Spits fly through unchanged: along the arcs of spits landing on the circles and beyond the zone, rays and
-- ball-sized overlaps filtered to the zone's new parts find nothing.
local celRays, celLane = RaycastParams.new(), OverlapParams.new()
celRays.FilterType, celLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
celRays.FilterDescendantsInstances, celLane.FilterDescendantsInstances = {celV}, {celV}
local lowSamples = 0
for _, z in {cStart - cLen / 6, cMid, cEnd + cLen / 6, cEnd - 200} do
 local target, previous = Vector3.new(2, 1, z), spitFrom
 for step = 1, 500 do
  local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
  assert(not workspace:Raycast(previous, point - previous, celRays), "celestial spit ray")
  assert(#workspace:GetPartBoundsInRadius(point, ballSize, celLane) == 0, "celestial spit overlap")
  if point.Z < cStart and point.Z > cEnd and point.Y < 14 then lowSamples += 1 end
  previous = point
 end
end
assert(lowSamples > 0, "a spit comes down inside the white walls")
print(("Celestial Realm: %d Light parts, 3 circles %.1f studs across at underside %.3f, %d spit samples inside the walls"):format(#light:GetChildren(), cCfg.CircleDiameter, 1.075 + cCfg.CircleLift, lowSamples))
-- Dimensional Rift (the eleventh zone, Eternal, wall Reality Glitch): glitch skins on both faces and the top of every
-- chase wall and over the whole walking floor, each with the pixel and streak layers; Neon slices along the inner skins
-- and flat on the floor; colour-split panels high over the outer walkway. All anchored and invisible to every query,
-- between the floor and the wall top, so the collision walls and floor underneath are what players touch, the walkway
-- stays clear and spits fly through. (A do block keeps the spec's top-level locals under the register limit.)
do
 local rift
 for _, zone in workspace.Alley.Zones:GetChildren() do
  if zone:GetAttribute("Theme") == "Dimensional Rift" then rift = zone end
 end
 assert(rift and rift.Name == "Zone11_Eternal" and rift:GetAttribute("Wall") == "Reality Glitch", "Dimensional Rift is the Eternal zone")
 local rCfg = gCfg.ZoneDressing["Dimensional Rift"]
 local riftV = rift.ImportedStaticVisuals
 local rLen, rMid = rift.Floor.Size.Z, rift.Floor.Position.Z
 local rStart, rEnd = rMid + rLen / 2, rMid - rLen / 2
 local depth = rCfg.SkinDepth
 local inner = HW - depth
 local function close(a: Color3, b: Color3): boolean
  return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.01
 end
 assert((rift.Floor.Size - Vector3.new(2 * HW, 0.04, rLen)).Magnitude < 1e-3 and rift.Floor.Position.X == 0 and math.abs(rift.Floor.Position.Y - 1.02) < 1e-4 and not rift.Floor.CanCollide, "rift floor shape unchanged")
 local walls = {}
 for _, wall in rift:GetChildren() do
  if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
   assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Transparency == 0 and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " keeps its collision")
   table.insert(walls, wall)
  end
 end
 assert(#walls == 4, "four rift wall blocks")
 -- A face carries the two configured layers, tiles set explicitly (a template with no saved size cannot change them).
 local function layers(p: BasePart, face: Enum.NormalId, pixelTile: number, streakTile: number?)
  local pixels, streaks = p:FindFirstChild("Pixels") :: Texture, p:FindFirstChild("Streaks") :: Texture
  assert(pixels and pixels:IsA("Texture") and pixels.Texture == rCfg.PixelTexture and pixels.Face == face and pixels.StudsPerTileU == pixelTile and pixels.StudsPerTileV == pixelTile, p.Name .. " pixel layer")
  if streakTile then
   assert(streaks and streaks:IsA("Texture") and streaks.Texture == rCfg.StreakTexture and streaks.Face == face and streaks.StudsPerTileU == streakTile and streaks.StudsPerTileV == streakTile, p.Name .. " streak layer")
  end
 end
 local skins = riftV:FindFirstChild("GlitchSkins")
 local gFloor = skins and skins:FindFirstChild("GlitchFloor") :: BasePart
 assert(gFloor and gFloor:GetAttribute("SourceModelId") == rCfg.SkinSource, "glitch floor")
 assert((gFloor.Size - Vector3.new(2 * HW, 0.04, rLen)).Magnitude < 1e-3 and gFloor.Position.X == 0 and math.abs(gFloor.Position.Z - rMid) < 1e-3 and math.abs(gFloor.Position.Y - 1.055) < 1e-3, "the glitch floor covers the walking floor")
 layers(gFloor, Enum.NormalId.Top, rCfg.FloorTile, rCfg.StreakTile)
 for _, wall in walls do
  local wLo, wHi = cornerExtent({wall})
  for _, normal in {-1, 1} do
   local skin = skins:FindFirstChild(wall.Name .. (if normal == 1 then "Right" else "Left")) :: BasePart
   assert(skin and skin:GetAttribute("SourceModelId") == rCfg.SkinSource and close(skin.Color, rCfg.SkinColor), wall.Name .. " glitch skin " .. normal)
   local lo, hi = cornerExtent({skin})
   assert(lo.Y <= 0.001 and hi.Y >= 13.999 and hi.Y <= 14.001 and math.abs(lo.Z - wLo.Z) < 1e-3 and math.abs(hi.Z - wHi.Z) < 1e-3, skin.Name .. " is full height and length, grounded")
   local face = if normal == 1 then wHi.X else wLo.X
   local near = if normal == 1 then lo.X else hi.X
   assert(math.abs(near - face) <= 0.011 and math.abs(skin.Size.X - depth) < 1e-3, skin.Name .. " lies on the wall face")
   layers(skin, if normal == 1 then Enum.NormalId.Right else Enum.NormalId.Left, rCfg.PixelTile, rCfg.StreakTile)
  end
  local cap = skins:FindFirstChild(wall.Name .. "Top") :: BasePart
  assert(cap, wall.Name .. " glitch cap")
  local lo, hi = cornerExtent({cap})
  assert(lo.X <= wLo.X - depth + 1e-3 and hi.X >= wHi.X + depth - 1e-3 and math.abs(lo.Y - wHi.Y) <= 0.011, wall.Name .. " cap covers the top")
  assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= inner - 0.02, wall.Name .. " skins leave the walkway")
  layers(cap, Enum.NormalId.Top, rCfg.PixelTile, rCfg.StreakTile)
 end
 assert(#skins:GetChildren() == 1 + 3 * #walls, "one floor, two faces and a cap per wall")
 -- Every air part (slices and panels) lies between the floor and the wall top, inside the walls and the zone.
 local air = {}
 local function bounded(p: BasePart, margin: number)
  local lo, hi = cornerExtent({p})
  assert(lo.Y - margin >= 1.04 and hi.Y + margin <= 14, ("%s between the floor and the wall top (%.2f-%.2f)"):format(p.Name, lo.Y, hi.Y))
  assert(lo.X - margin >= -inner and hi.X + margin <= inner and lo.Z > rEnd and hi.Z < rStart, p.Name .. " inside the walls and the zone")
  table.insert(air, p)
  return lo, hi
 end
 local slices = riftV:FindFirstChild("GlitchSlices")
 assert(slices and #slices:GetChildren() == rCfg.WallSlices + rCfg.FloorSlices and rCfg.WallSlices == 24 and rCfg.FloorSlices == 8, "rift slices")
 local sides = {[-1] = 0, [1] = 0}
 for i = 1, rCfg.WallSlices do
  local s = slices:FindFirstChild("WallSlice" .. i) :: BasePart
  assert(s and s.Material == Enum.Material.Neon and math.abs(s.Size.X - 0.05) < 1e-4 and s:GetAttribute("SourceModelId") == rCfg.StreakSource, "wall slice " .. i)
  local lo, hi = bounded(s, 0)
  -- Within SliceGap of the inner skin, from SliceBottom to SliceTop: a jitter stays inside the same bounds.
  assert(math.min(math.abs(lo.X), math.abs(hi.X)) >= inner - rCfg.SliceGap[2] - 0.05 - 1e-3 and math.max(math.abs(lo.X), math.abs(hi.X)) <= inner - rCfg.SliceGap[1] + 1e-3, s.Name .. " stands just proud of the skin")
  assert(lo.Y >= rCfg.SliceBottom - 1e-3 and hi.Y <= rCfg.SliceTop + 1e-3, s.Name .. " height band")
  sides[math.sign(s.Position.X)] += 1
 end
 assert(sides[-1] == 12 and sides[1] == 12, "slices on both walls")
 for i = 1, rCfg.FloorSlices do
  local s = slices:FindFirstChild("FloorSlice" .. i) :: BasePart
  assert(s and s.Material == Enum.Material.Neon and s.Size.Y <= 0.02 + 1e-4, "floor slice " .. i)
  local lo, hi = bounded(s, 0)
  assert(lo.Y >= 1.075 - 1e-3 and hi.Y <= 1.1, s.Name .. " lies flat on the floor overlay")
 end
 local panels = riftV:FindFirstChild("GlitchPanels")
 assert(panels and #panels:GetChildren() == rCfg.PanelCount and rCfg.PanelCount == 6, "six colour-split panels")
 local split = rCfg.PanelSplit
 for i = 1, rCfg.PanelCount do
  local set = panels:FindFirstChild("GlitchPanel" .. i)
  local panel = set and set:FindFirstChild("Panel") :: BasePart
  assert(panel and #set:GetChildren() == 3, "panel set " .. i)
  assert(math.abs(panel.CFrame.ZVector.Z) > 0.99999 and panel.Size == rCfg.PanelSize, panel:GetFullName() .. " faces along the alley")
  for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do
   local n = 0
   for _, t in panel:GetChildren() do if t:IsA("Texture") and t.Face == face and t.Texture == rCfg.PixelTexture then n += 1 end end
   assert(n == 1, panel:GetFullName() .. " pixel faces")
  end
  for g, colour in rCfg.GhostColors do
   local ghost = set:FindFirstChild("Ghost" .. g) :: BasePart
   assert(ghost and ghost.Transparency == 1 and ghost.Size == panel.Size, "ghost " .. g)
   local tinted = 0
   for _, t in ghost:GetChildren() do if t:IsA("Texture") and t.Texture == rCfg.PixelTexture and close(t.Color3, colour) then tinted += 1 end end
   assert(tinted == 2, ghost:GetFullName() .. " is only its tinted pixel layer, front and back")
   assert(math.abs(math.abs(ghost.Position.X - panel.Position.X) - split) < 1e-3 and math.abs(ghost.Position.Y - panel.Position.Y) < 1e-3, ghost:GetFullName() .. " split")
  end
  -- The whole set stays high over the outer walkway: the client keeps each ghost within PanelSplit of the panel (same
  -- size, same plane), so the panel's box grown by PanelSplit holds both ghosts at any jitter.
  local lo, hi = bounded(panel, split)
  assert(lo.Y - split >= rCfg.PanelBottom - 1e-3 and hi.Y + split <= rCfg.PanelTop + 1e-3 and rCfg.PanelBottom >= 8.5, panel:GetFullName() .. " stays above head height")
  assert(math.min(math.abs(lo.X), math.abs(hi.X)) - split >= rCfg.PanelInner - 1e-3 and math.max(math.abs(lo.X), math.abs(hi.X)) + split <= rCfg.PanelReach + 1e-3, panel:GetFullName() .. " leaves the centre open")
  for g = 1, #rCfg.GhostColors do bounded(set:FindFirstChild("Ghost" .. g) :: BasePart, 0) end
 end
 -- Nothing else in the zone's visuals but the Glitch Effect figures outside the walls (checked with the full models).
 for _, item in riftV:GetChildren() do
  assert(item == skins or item == slices or item == panels or string.match(item.Name, "^Model_10947935377_%-?1$"), item:GetFullName() .. " is extra")
 end
 -- The players' space stays clear: the wall slices stand within SliceGap + 0.05 of the skins (outside |x| = HW - 0.9),
 -- floor slices are 0.02 thick strips on the overlay and every panel starts above head height (8.8).
 for _, p in air do
  local lo, hi = cornerExtent({p})
  local nearWall = math.min(math.abs(lo.X), math.abs(hi.X)) >= inner - rCfg.SliceGap[2] - 0.05 - 1e-3
  local onFloor = hi.Y <= 1.1
  local overhead = lo.Y >= 8.5
  assert(nearWall or onFloor or overhead, p:GetFullName() .. " stands in the players' space")
 end
 -- In the live world nothing here can be queried or collided with: an overlap query of the whole walkway from just over
 -- the floor to the wall top finds nothing; rays lengthwise along both slice bands, through the panels and at foot,
 -- waist and head height, and across at every panel, pass straight through; and the walking surface is still the flat
 -- alley floor (or a distance marker strip on it) everywhere.
 local overlap = OverlapParams.new()
 overlap.FilterDescendantsInstances = bodies
 assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, rMid), Vector3.new(2 * HW - 0.5, 12.5, rLen - 0.2), overlap) == 0, "rift walkway blocked")
 local rays = RaycastParams.new()
 rays.FilterDescendantsInstances = bodies
 for _, y in {1.15, 1.5, 2.1, 3, 5, 7, 9, 10, 11, 12, 13, 13.5} do
  for _, x in {-(HW - 0.25), -(HW - 0.5), -(HW - 0.8), -(HW - 3), -(HW - 5), 0, HW - 5, HW - 3, HW - 0.8, HW - 0.5, HW - 0.25} do
   local hit = workspace:Raycast(Vector3.new(x, y, rStart - 0.1), Vector3.new(0, 0, 0.2 - rLen), rays)
   assert(not hit, ("rift lengthwise ray at x=%.2f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
  end
  for i = 1, rCfg.PanelCount do
   local z = (panels:FindFirstChild("GlitchPanel" .. i) :: Model).Panel.Position.Z
   for _, dz in {-0.06, 0, 0.06, 4} do
    local hit = workspace:Raycast(Vector3.new(-(HW - 0.25), y, z + dz), Vector3.new(2 * HW - 0.5, 0, 0), rays)
    assert(not hit, ("rift crosswise ray at y=%.2f z=%.2f hits %s"):format(y, z + dz, hit and hit.Instance:GetFullName() or ""))
   end
  end
 end
 for z = rStart - 0.5, rEnd + 0.5, -3.5 do
  for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
   local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), solid)
   local flat = hit and (hit.Instance == workspace.Alley.Floor and math.abs(hit.Position.Y - 1) < 0.01 or string.match(hit.Instance.Name, "^Marker_") and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11)
   assert(flat, ("the rift walking surface at x=%.1f z=%.1f is %s"):format(x, z, hit and hit.Instance:GetFullName() or "missing"))
  end
 end
 -- Spits fly through unchanged: along the arcs of spits landing in the zone and beyond it, rays and ball-sized
 -- overlaps filtered to the zone's new parts find nothing.
 local spitRays, spitLane = RaycastParams.new(), OverlapParams.new()
 spitRays.FilterType, spitLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
 spitRays.FilterDescendantsInstances, spitLane.FilterDescendantsInstances = {skins, slices, panels}, {skins, slices, panels}
 local low = 0
 for _, z in {rStart - rLen / 6, rMid, rEnd + rLen / 6, rEnd - 100} do
  local target, previous = Vector3.new(2, 1, z), spitFrom
  for step = 1, 500 do
   local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
   assert(not workspace:Raycast(previous, point - previous, spitRays), "rift spit ray")
   assert(#workspace:GetPartBoundsInRadius(point, ballSize, spitLane) == 0, "rift spit overlap")
   if point.Z < rStart and point.Z > rEnd and point.Y < 14 then low += 1 end
   previous = point
  end
 end
 assert(low > 0, "a spit comes down inside the glitch walls")
 print(("Dimensional Rift: %d skins, %d slices, %d panel sets, %d air parts bounded, %d spit samples inside the walls"):format(#skins:GetChildren(), #slices:GetChildren(), #panels:GetChildren(), #air, low))
end
-- Infinity Realm (the twelfth zone, Transcendent, wall Dimensional Collapse): Black Fade Wall Big's seven slabs along both
-- faces of each side's chase walls, scaled evenly to the wall height (depth kept), opaque slab on the wall face, fade
-- away from it; its opaque slab over the whole walking floor; a Golden Of The Void copy floating over the walkway, its
-- drawn (FileMesh) bounds above the walls and the chase camera and inside the zone; the Neon Dimension skybox as a box
-- around the walkway (below). All anchored and invisible to every
-- query, so the collision walls and floor underneath are what players touch, the walkway stays clear and spits fly
-- through. The placeholder scenery blocks are gone; the Outer Space copies of Golden Of The Void stay where they were.
do
 local inf
 for _, zone in workspace.Alley.Zones:GetChildren() do
  if zone:GetAttribute("Theme") == "Infinity Realm" then inf = zone end
 end
 assert(inf and inf.Name == "Zone12_Transcendent" and inf:GetAttribute("Wall") == "Dimensional Collapse", "Infinity Realm is the Transcendent zone")
 local iCfg = gCfg.ZoneDressing["Infinity Realm"]
 local infV = inf.ImportedStaticVisuals
 local iLen, iMid = inf.Floor.Size.Z, inf.Floor.Position.Z
 local iStart, iEnd = iMid + iLen / 2, iMid - iLen / 2
 assert(iLen == 100 and math.abs(inf.Gate.Position.Z - iStart) < 0.01, "infinity zone and sign")
 local function near(a, b) return math.abs(a - b) < 1e-3 end
 local srcDepth, srcHeight = 4.0075, 48.7515 -- Black Fade Wall Big: slabs from x -78.032 to -74.025, 48.75 tall
 local k = 14 / srcHeight
 -- The collision walls keep WorldBuilder's shape: four blocks a side, 2 x 14 x 25, collidable and queryable.
 local iWalls = 0
 for _, wall in inf:GetChildren() do
  if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
   iWalls += 1
   assert(wall.CanCollide and wall.CanQuery and wall.Anchored and wall.Transparency == 0 and (wall.Size - Vector3.new(2, 14, 25)).Magnitude < 1e-3 and math.abs(wall.Position.X) == HW + 1 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  end
 end
 assert(iWalls == 8, "eight infinity walls")
 -- Each face: seven slabs of the fade, full wall height from the base on the ground (0) to the top (14), the whole zone
 -- length (all four walls of the side), each the recipe's look; the opaque one on the wall face, more see-through
 -- farther out, the whole stack srcDepth x k deep, clear of the centre lane.
 local faces = 0
 for _, side in {-1, 1} do
  for _, face in {"In", "Out"} do
   faces += 1
   local normal = if face == "In" then -side else side
   local wallFace = side * (HW + 1) + normal
   local reach = 0
   for i = 1, 7 do
    local p = infV.FadeWalls:FindFirstChild(("Fade%s%d_%d"):format(face, side, i))
    assert(p and p:GetAttribute("SourceModelId") == "105836608538550" and p.Material == Enum.Material.Plastic and math.abs(p.Color.R - 17 / 255) < 2e-3, ("Fade%s%d_%d"):format(face, side, i) .. " is a fade slab")
    assert(p.CFrame.Rotation == CFrame.identity and near(p.Size.Y, 14) and near(p.Position.Y, 7) and near(p.Size.Z, iLen) and near(p.Position.Z, iMid), p.Name .. " covers the side end to end, ground to top")
    assert(near(p.Size.X, k), p.Name .. " keeps the slab's 1-stud depth scaled evenly")
    local out = (p.Position.X - wallFace) * normal
    reach = math.max(reach, out + p.Size.X / 2)
    assert(out - p.Size.X / 2 >= -0.011, p.Name .. " stands on the wall face, outward")
    if p.Transparency == 0 then assert(near(out, k / 2 - 0.01), p.Name .. ": the opaque slab lies on the wall face") end
   end
   -- Ordered by distance from the face, transparency only rises.
   local list = {}
   for i = 1, 7 do table.insert(list, infV.FadeWalls[("Fade%s%d_%d"):format(face, side, i)]) end
   table.sort(list, function(a, b) return (a.Position.X - wallFace) * normal < (b.Position.X - wallFace) * normal end)
   for i = 2, 7 do assert(list[i].Transparency > list[i - 1].Transparency, face .. side .. ": the fade runs away from the wall") end
   assert(list[1].Transparency == 0 and list[7].Transparency > 0.85, face .. side .. ": opaque to nearly clear")
   assert(math.abs(reach - srcDepth * k) < 0.02, face .. side .. " depth " .. reach .. " vs " .. srcDepth * k)
   if face == "In" then assert(HW - reach >= iCfg.LaneHalfWidth, "the fade reaches into the centre lane") end
  end
 end
 assert(faces == 4, "both faces of both sides")
 -- The floor: the opaque slab's look over the whole walking floor, thin, just over the real floor.
 local fl = infV.FadeWalls.FadeFloor
 assert(fl:GetAttribute("SourceModelId") == "105836608538550" and fl.Transparency == 0 and near(fl.Reflectance, iCfg.FloorReflectance), "fade floor look")
 assert(near(fl.Size.X, 2 * HW) and near(fl.Size.Z, iLen) and near(fl.Position.Z, iMid) and fl.Position.Y - fl.Size.Y / 2 >= 1.02 and fl.Position.Y + fl.Size.Y / 2 <= 1.09, "fade floor covers the walking floor flat")
 assert(#infV.FadeWalls:GetChildren() == 29, "28 wall slabs and the floor")
 -- The centrepiece: Golden Of The Void (orb and halo; the invisible helpers and the separate sky dome excluded), its
 -- drawn bounds from the FileMesh native sizes: Size at its largest, the lowest drawn point Bottom, over the alley centre,
 -- inside the zone lengthwise; far above the wall top and a chase camera (12 over a runner).
 local voids = infV.VoidCentrepieces:GetChildren()
 assert(#voids == #iCfg.Voids, "one copy per Voids entry")
 for i, spec in iCfg.Voids do
  local m = infV.VoidCentrepieces:FindFirstChild("Void" .. i)
  assert(m and m:GetAttribute("SourceModelId") == "11399290832", "Void" .. i)
  local lo, hi = Vector3.new(math.huge, math.huge, math.huge), -Vector3.new(math.huge, math.huge, math.huge)
  local parts = 0
  for _, p in m:GetDescendants() do
   if p:IsA("BasePart") then
    parts += 1
    assert(p.Transparency < 1 and not p.CastShadow, p:GetFullName() .. " visible, no shadow")
    local mesh = p:FindFirstChildOfClass("SpecialMesh")
    local native = mesh and iCfg.MeshSizes[string.match(mesh.MeshId, "(%d+)$")]
    assert(native, p:GetFullName() .. " has a measured mesh size")
    local h = native * mesh.Scale / 2
    for _, c in {Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1)} do
     local w = (p.CFrame * CFrame.new(mesh.Offset)):PointToWorldSpace(h * c)
     lo, hi = lo:Min(w), hi:Max(w)
    end
   end
  end
  assert(parts == 2, "orb and halo only")
  local size = hi - lo
  assert(math.abs(math.max(size.X, size.Y, size.Z) - spec.Size) < 0.05, "Void" .. i .. " drawn size " .. tostring(size))
  assert(math.abs(lo.Y - spec.Bottom) < 0.05 and lo.Y >= 14 + 10 and lo.Y >= 4 + 12 + 8, "Void" .. i .. " drawn bottom " .. lo.Y)
  assert(math.abs((lo.X + hi.X) / 2) < 0.05 and lo.Z >= iEnd and hi.Z <= iStart, "Void" .. i .. " over the walkway, inside the zone")
  assert(((lo + hi) / 2 - m:GetAttribute("SpinCentre")).Magnitude < 0.05, "Void" .. i .. " spins about its drawn centre")
  -- The rays (Config.ZoneVoid, client) stay inside the halo and above Bottom.
  local ray = gCfg.ZoneVoid.RaySize / 2
  assert((lo.Y + hi.Y) / 2 - ray >= spec.Bottom and ray <= size.X / 2 and ray <= size.Z / 2, "Void" .. i .. " rays bounded")
 end
 -- Not moved: the Outer Space copies (checked with the full models above); the placeholder blocks are gone.
 assert(#inf.Scenery:GetChildren() == 0, "the placeholder scenery is cleared")
 -- In the live world nothing here can be queried or collided with: an overlap query of the whole walkway from just over
 -- the floor to above the walls finds nothing; rays lengthwise (through every slab band) and across, at foot, waist and
 -- head height, pass straight through; a ray up through the centrepiece meets nothing; and the walking surface is still
 -- the flat alley floor (or a distance marker strip on it) everywhere.
 local overlap = OverlapParams.new()
 overlap.FilterDescendantsInstances = bodies
 local blocked = {}
 for _, part in workspace:GetPartBoundsInBox(CFrame.new(0, 7.5, iMid), Vector3.new(2 * HW - 0.5, 12.5, iLen - 0.2), overlap) do table.insert(blocked, part:GetFullName()) end
 assert(#blocked == 0, "infinity walkway blocked: " .. table.concat(blocked, ", "))
 assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 65, iMid), Vector3.new(120, 100, iLen - 0.2), overlap) == 0, "the air over the zone holds queryable parts")
 local rays = RaycastParams.new()
 rays.FilterDescendantsInstances = bodies
 for _, y in {1.15, 1.5, 2.1, 3, 5, 7, 9, 11, 13, 13.5} do
  for _, x in {-(HW - 0.1), -(HW - 0.5), -(HW - 0.8), -(HW - 1.1), -(HW - 3), -(HW - 5), 0, HW - 5, HW - 3, HW - 1.1, HW - 0.8, HW - 0.5, HW - 0.1} do
   local hit = workspace:Raycast(Vector3.new(x, y, iStart - 0.1), Vector3.new(0, 0, 0.2 - iLen), rays)
   assert(not hit, ("infinity lengthwise ray at x=%.2f y=%.2f hits %s"):format(x, y, hit and hit.Instance:GetFullName() or ""))
  end
  for _, z in {iStart - 5, iMid + 25, iMid, iMid - 25, iEnd + 5} do
   local hit = workspace:Raycast(Vector3.new(-(HW - 0.05), y, z), Vector3.new(2 * HW - 0.1, 0, 0), rays)
   assert(not hit, ("infinity crosswise ray at y=%.2f z=%.1f hits %s"):format(y, z, hit and hit.Instance:GetFullName() or ""))
  end
 end
 assert(not workspace:Raycast(Vector3.new(0, 2, iMid), Vector3.new(0, 200, 0), rays), "a ray up through the centrepiece hits something")
 for z = iStart - 0.5, iEnd + 0.5, -3.5 do
  for _, x in {-(HW - 0.5), -6, 0, 6, HW - 0.5} do
   local hit = workspace:Raycast(Vector3.new(x, 10, z), Vector3.new(0, -20, 0), solid)
   local flat = hit and (hit.Instance == workspace.Alley.Floor and math.abs(hit.Position.Y - 1) < 0.01 or string.match(hit.Instance.Name, "^Marker_") and hit.Instance.Parent == workspace.Alley and hit.Position.Y <= 1.11)
   assert(flat, ("the infinity walking surface at x=%.1f z=%.1f is %s"):format(x, z, hit and hit.Instance:GetFullName() or "missing"))
  end
 end
 -- Spits fly through unchanged: along the arcs of spits landing in the zone and past its end, rays and ball-sized
 -- overlaps filtered to the zone's new parts (centrepiece included) find nothing.
 local spitRays, spitLane = RaycastParams.new(), OverlapParams.new()
 spitRays.FilterType, spitLane.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
 spitRays.FilterDescendantsInstances, spitLane.FilterDescendantsInstances = {infV}, {infV}
 local low = 0
 for _, z in {iStart - iLen / 6, iMid, iEnd + iLen / 6, iEnd - 50} do
  local target, previous = Vector3.new(2, 1, z), spitFrom
  for step = 1, 500 do
   local point = LaunchMath.arcPoint(spitFrom, target, LaunchMath.apexHeight(-z), step / 500)
   assert(not workspace:Raycast(previous, point - previous, spitRays), "infinity spit ray")
   assert(#workspace:GetPartBoundsInRadius(point, ballSize, spitLane) == 0, "infinity spit overlap")
   if point.Z < iStart and point.Z > iEnd and point.Y < 14 then low += 1 end
   previous = point
  end
 end
 assert(low > 0, "a spit comes down inside the fade walls")
 -- The Neon Dimension skybox as a box (Config.ZoneSkybox): six faces, each a thin opaque black part with one unlit
 -- SurfaceGui on its inward side showing its face of the skybox, tiled square. The sides stand just inside the fade
 -- stacks' inner ends, the whole zone length; the ceiling CeilingAbove over the wall top (14); the floor face over the
 -- fade floor and under the distance markers; the ends flush with the zone's start and end, open below DoorHeight.
 local sCfg = gCfg.ZoneSkybox
 local box = infV:FindFirstChild("SkyboxBox")
 assert(box and #box:GetChildren() == 6, "six skybox faces")
 local fadeInner = math.huge
 for _, p in infV.FadeWalls:GetChildren() do
  if string.match(p.Name, "^FadeIn") then fadeInner = math.min(fadeInner, math.abs(p.Position.X) - p.Size.X / 2) end
 end
 local hw, ceilY = fadeInner - sCfg.Inset, 14 + sCfg.CeilingAbove
 local floorY = inf.Floor.Position.Y + inf.Floor.Size.Y / 2 + sCfg.FloorLift
 local doorY = floorY + sCfg.DoorHeight
 local inward = {SkyLf = Enum.NormalId.Right, SkyRt = Enum.NormalId.Left, SkyUp = Enum.NormalId.Bottom, SkyDn = Enum.NormalId.Top, SkyBk = Enum.NormalId.Front, SkyFt = Enum.NormalId.Back}
 for name, face in inward do
  local p = box:FindFirstChild(name)
  assert(p and p:IsA("Part") and p:GetAttribute("SourceModelId") == "122988610792524", name .. " is a skybox face")
  assert(p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery and not p.CastShadow, name .. " is visual only")
  assert(p.Transparency == 0 and p.Color == Color3.new(0, 0, 0) and p.CFrame.Rotation == CFrame.identity and near(math.min(p.Size.X, p.Size.Y, p.Size.Z), sCfg.Thickness), name .. " is a thin black panel")
  local guis = p:GetChildren()
  local gui = p:FindFirstChildOfClass("SurfaceGui")
  assert(#guis == 1 and gui and gui.Face == face and near(gui.LightInfluence, 0) and gui.Brightness >= 1 and near(gui.PixelsPerStud, sCfg.PixelsPerStud), name .. ": one unlit SurfaceGui facing in")
  local img = gui:FindFirstChildOfClass("ImageLabel")
  assert(img and img.Image == sCfg[string.sub(name, 4)] and img.ImageTransparency == 0 and img.BackgroundTransparency == 1 and img.Size == UDim2.fromScale(1, 1), name .. " shows its skybox face")
  assert(img.ScaleType == Enum.ScaleType.Tile and img.TileSize.X.Offset == img.TileSize.Y.Offset and img.TileSize.X.Offset == sCfg.TileSize * gui.PixelsPerStud, name .. " tiles square")
 end
 local lf, rt, up, dn, bk, ft = box.SkyLf, box.SkyRt, box.SkyUp, box.SkyDn, box.SkyBk, box.SkyFt
 -- Sides: inner faces at the fade's inner end, ground of the box to the ceiling, the whole zone.
 for _, p in {lf, rt} do
  local innerX = math.abs(p.Position.X) - p.Size.X / 2
  assert(near(innerX, hw) and innerX <= fadeInner and innerX >= iCfg.LaneHalfWidth, p.Name .. " flush with the fade wall " .. innerX)
  assert(near(p.Position.Y - p.Size.Y / 2, floorY) and near(p.Position.Y + p.Size.Y / 2, ceilY) and near(p.Size.Z, iLen) and near(p.Position.Z, iMid), p.Name .. " covers the side")
 end
 assert(lf.Position.X < 0 and rt.Position.X > 0, "left is west, right is east")
 -- Ceiling and floor: the full width between the sides, the whole zone.
 assert(near(up.Position.Y - up.Size.Y / 2, ceilY) and ceilY >= 14 and ceilY <= 17 and near(up.Size.X, 2 * hw) and near(up.Size.Z, iLen) and near(up.Position.Z, iMid), "ceiling at about the wall top")
 local dnTop = dn.Position.Y + dn.Size.Y / 2
 assert(near(dnTop, floorY) and dnTop > infV.FadeWalls.FadeFloor.Position.Y + infV.FadeWalls.FadeFloor.Size.Y / 2 and dnTop < 1.1 and near(dn.Size.X, 2 * hw) and near(dn.Size.Z, iLen) and near(dn.Position.Z, iMid), "floor face just over the floor " .. dnTop)
 -- Ends: inward faces on the zone's start and end, only above the doorway, the full width.
 assert(near(bk.Position.Z - bk.Size.Z / 2, iStart) and near(ft.Position.Z + ft.Size.Z / 2, iEnd), "the ends sit on the zone's start and end")
 for _, p in {bk, ft} do
  assert(near(p.Position.Y - p.Size.Y / 2, doorY) and near(p.Position.Y + p.Size.Y / 2, ceilY) and near(p.Size.X, 2 * hw), p.Name .. " only above the doorway")
 end
 assert(doorY - floorY >= 10 and doorY >= 4 + 5, "the doorway clears a runner and a jump")
 -- Enclosing: the six faces meet at the box's edges (the ceiling sits on the sides, the sides on the floor, the end
 -- bands span side to side under the ceiling), so from inside the walkway every view meets a face or an open doorway.
 assert(near(up.Size.X / 2, math.abs(lf.Position.X) - lf.Size.X / 2) and near(dn.Size.X / 2, math.abs(rt.Position.X) - rt.Size.X / 2), "ceiling and floor meet the sides")
 -- The zone sign stays above the box and in front of it: the gate beam's bottom is over the ceiling.
 assert(inf.Gate.Position.Y - inf.Gate.Size.Y / 2 >= ceilY, "the sign stands above the box")
 -- Players, spits and the camera pass through: an overlap query and rays filtered to the box find nothing (no face can
 -- be queried), and the walkway itself, from just over the floor face to the ceiling, holds no part of the box in it.
 local onlyBox, boxRays = OverlapParams.new(), RaycastParams.new()
 onlyBox.FilterType, boxRays.FilterType = Enum.RaycastFilterType.Include, Enum.RaycastFilterType.Include
 onlyBox.FilterDescendantsInstances, boxRays.FilterDescendantsInstances = {box}, {box}
 assert(#workspace:GetPartBoundsInBox(CFrame.new(0, 8, iMid), Vector3.new(2 * HW + 16, 30, iLen + 10), onlyBox) == 0, "an overlap query finds a skybox face")
 for _, y in {1.5, 3, 5, 9, 13, 15.5} do
  for _, z in {iStart + 2, iStart - 5, iMid, iEnd + 5, iEnd - 2} do
   assert(not workspace:Raycast(Vector3.new(-(HW + 2), y, z), Vector3.new(2 * HW + 4, 0, 0), boxRays), "a crosswise ray meets the box")
  end
  for _, x in {-10, -5, 0, 5, 10} do
   assert(not workspace:Raycast(Vector3.new(x, y, iStart + 10), Vector3.new(0, 0, -iLen - 20), boxRays), "a lengthwise ray meets the box")
  end
 end
 for _, z in {iStart - 5, iMid, iEnd + 5} do
  assert(not workspace:Raycast(Vector3.new(0, 30, z), Vector3.new(0, -29.5, 0), boxRays), "a ray down through the ceiling and floor meets the box")
 end
 for _, p in box:GetChildren() do
  local lo, hi = p.Position - p.Size / 2, p.Position + p.Size / 2
  local inWalkway = hi.X > -hw + 1e-3 and lo.X < hw - 1e-3 and hi.Y > floorY + 1e-3 and lo.Y < doorY - 1e-3 and hi.Z > iEnd + 1e-3 and lo.Z < iStart - 1e-3
  assert(not inWalkway, p.Name .. " stands in the walkway or a doorway")
 end
 print(("Infinity Realm: %d fade parts, %d centrepiece, %d skybox faces, %d spit samples inside the walls"):format(#infV.FadeWalls:GetChildren(), #voids, #box:GetChildren(), low))
end
-- 3932 since ASK-52 widened the alley to 32: 28 more candy floor bricks, 3 fewer ice tunnel copies (-180 parts, each
-- copy scales with the walkway and so runs longer) and one fewer ice floor tile (a wider tile is longer too).
assert(partCount == 3932, "Unexpected visual part count " .. partCount)
print("ZoneAssetParts structural PASS: " .. partCount .. " anchored, noninteractive visual parts (" .. tunnelParts .. " in the ice tunnel)")
return partCount
