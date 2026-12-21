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
assert(partCount == 254, "Unexpected visual part count " .. partCount)
print("ZoneAssetParts structural PASS: " .. partCount .. " anchored, noninteractive visual parts")
return partCount
