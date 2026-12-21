--!strict
-- Run after the world is built (live server, or WorldBuilder.build() in edit):
-- require(game.ServerScriptService.ZoneAssetPartsSpec) -> part count, or an error naming the first failure.
local required = {
 ["Lava Canyon"] = {"11687389472", "12656184355", "3108354047", "11687402067"},
 ["Crystal Caves"] = {"11687409605", "5533397292", "16069327423", "16164235601"},
 ["Frozen Wasteland"] = {"11687409605", "5533397292", "16069327423", "16164235601", "132757970707421", "15508125361", "15353654638"},
 ["Black Hole"] = {"101651862787665"},
 ["Outer Space"] = {"105836608538550", "11399290832"},
 ["Golden Kingdom"] = {"8654579793", "3049278531"},
 ["Celestial Realm"] = {"1211457946", "137388531247424"},
 ["Dimensional Rift"] = {"10947935377"},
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
local fullModels = {["Crystal Caves"] = "108938727946471", ["Outer Space"] = "11399290832", ["Dimensional Rift"] = "10947935377"}
local wallX = workspace.Alley.Zones:GetAttribute("WallX") or 14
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
-- Frozen Wasteland restyle: three 30-stud Snow trees, four Ice Crystals, snow mounds, patches and drifts,
-- Ice Wall (11687409605) as the floor, and an ice wall (5533397292) skin on each collision wall, which
-- keeps its size, position and collision. Anything reaching into the chase path is flat.
local frozen
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Frozen Wasteland" then frozen = z end end
local visuals = frozen.ImportedStaticVisuals
assert(visuals.SuppliedFloor:GetAttribute("SourceModelId") == "11687409605" and visuals.SuppliedFloor.Material == Enum.Material.Ice, "frozen floor")
for _, id in {"15508125361", "132757970707421", "16069327423", "16164235601", "15353654638"} do
 assert(not visuals:FindFirstChild("Asset_" .. id .. "_1") and not visuals:FindFirstChild("Asset_" .. id .. "_-1"), "the old " .. id .. " recipe copies are gone")
end
local inPath = 0
local counts = {}
for _, model in visuals:GetChildren() do
 local id = model:IsA("Model") and string.match(model.Name, "^Standing_(%d+)_")
 if id then
  counts[id] = (counts[id] or 0) + 1
  local _, size = model:GetBoundingBox()
  if id == "15508125361" then assert(math.abs(size.Y - 30) < 0.5, model.Name .. " height " .. size.Y) end
  for _, p in model:GetDescendants() do
   if p:IsA("BasePart") then
    local r, h = p.CFrame, p.Size / 2
    local reachX = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
    if math.abs(r.X) - reachX <= wallX then
     -- In the chase path: a flat patch lying on the floor (noninteractive like every part here).
     inPath += 1
     assert(p.Position.Y + p.Size.Y / 2 <= 1.5, p:GetFullName() .. " is not flat in the chase path")
    end
    assert(p.Position.Y - p.Size.Y / 2 < 1.5, p:GetFullName() .. " stands on the ground")
    assert(math.abs(p.Position.Z - (frozen.Floor.Position.Z)) < frozen.Floor.Size.Z / 2, p:GetFullName() .. " stays in the zone")
   end
  end
 end
end
assert(counts["15508125361"] == 3 and counts["132757970707421"] == 4, "three trees and four crystals")
assert(counts["15353654638"] == 5 and counts["16164235601"] == 6 and counts["16069327423"] == 5, "snow mounds, patches and drifts")
assert(inPath >= 6, "flat snow patches and drifts on the chase floor edges")
local walls = 0
for _, wall in frozen:GetChildren() do
 if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
  walls += 1
  assert(wall.CanCollide and wall.CanQuery and wall.Size.X == 2 and wall.Size.Y == 14 and math.abs(wall.Position.X) == 13 and wall.Position.Y == 7, wall.Name .. " is unchanged")
  local skin = visuals.WallSkins:FindFirstChild(wall.Name .. "Skin")
  assert(skin and skin:IsA("MeshPart") and skin:GetAttribute("SourceModelId") == "5533397292" and skin.Position == wall.Position, wall.Name .. " skin")
  -- The modelled face (mesh -Y) looks into the alley.
  assert(skin.CFrame.UpVector.X * wall.Position.X > 0.99 * math.abs(wall.Position.X), wall.Name .. " skin faces the alley")
 end
end
assert(walls == 6 and #visuals.WallSkins:GetChildren() == 6, "six skinned walls")
assert(partCount == 277, "Unexpected visual part count " .. partCount)
print("ZoneAssetParts structural PASS: " .. partCount .. " anchored, noninteractive visual parts")
return partCount
