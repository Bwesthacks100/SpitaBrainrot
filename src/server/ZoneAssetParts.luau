--!strict
-- Static, allowlisted visual properties captured from the owner-supplied Creator Store models.
-- Provenance and unverified rights/access: docs/ZONE-ASSET-AUDIT.md.
-- This contains no source scripts, constraints, remotes, lights, sound, or physics.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local data = HttpService:JSONDecode([==[{"1211457946":[{"color":[0.929411768913269,0.9176470637321472,0.9176470637321472],"class":"Part","cf":[100.45697784423828,2.7987558841705322,-1346.8258056640625,-0.7071073651313782,0.7071073651313782,0,-0.7071073651313782,-0.7071073651313782,0,0,0,1],"shape":1,"name":"Light","children":[],"trans":0,"material":288,"reflect":0,"size":[2.440000057220459,0.5899999737739563,3.0899994373321533]}],"3049278531":[{"color":[1,0.6901960968971252,0],"class":"Part","cf":[-214.2001495361328,0.5,157.76060485839844,1.0000005960464478,6.039613253960852e-14,-5.960464477539063e-08,4.973799150320701e-14,1,4.4941828036826337e-13,5.960464477539063e-08,4.3876013933186186e-13,1.0000005960464478],"shape":1,"name":"_Water2","children":[{"trans":0.4000000059604645,"color":[1,0,0],"class":"Texture","face":1,"texture":"rbxassetid://698120463"}],"trans":0,"material":288,"reflect":0.30000001192092896,"size":[385.4000549316406,1,154.47866821289062]}],"3108354047":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-126.30000305175781,6.960000991821289,207.61000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-114.56000518798828,8.360000610351562,207.4199981689453,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,17.560001373291016,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-95.76000213623047,8.330001831054688,207.72998046875,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.580001831054688,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-99.36731719970703,8.171008110046387,208.33187866210938,0.9978402853012085,-0.03263186290860176,0.05701090395450592,0.032578736543655396,0.9994674324989319,0.0018613633001223207,-0.05704129859805107,0,0.9983718395233154],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[3.939999580383301,16.21000099182129,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-102.9000015258789,7.380000591278076,207.61000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-122.76731872558594,7.751012802124023,208.33187866210938,0.9978402853012085,-0.03263186290860176,0.05701090395450592,0.032578736543655396,0.9994674324989319,0.0018613633001223207,-0.05704129859805107,0,0.9983718395233154],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[3.939999580383301,16.21000099182129,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-105.83501434326172,7.8550004959106445,209.16000366210938,0.9935520887374878,-0.11337662488222122,0,0.11337662488222122,0.9935520887374878,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.509999752044678,15.710000991821289,7.260000228881836]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-119.16000366210938,7.910003662109375,207.72998046875,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.580001831054688,6.600000381469727]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-129.23501586914062,7.435003280639648,209.16000366210938,0.9935520887374878,-0.11337662488222122,0,0.11337662488222122,0.9935520887374878,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.509999752044678,15.710000991821289,7.260000228881836]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-110.12001037597656,7.130001068115234,208.86000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-133.52000427246094,6.710000991821289,208.86000061035156,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,14.760001182556152,6.90000057220459]},{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-91.16000366210938,8.780000686645508,207.4199981689453,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":800,"reflect":0,"size":[5.899999618530273,17.560001373291016,6.600000381469727]}],"11687389472":[{"color":[0.38823530077934265,0.37254902720451355,0.3843137323856354],"class":"Part","cf":[1.7000007629394531,6.0000128746032715,129.1999969482422,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":788,"reflect":0,"size":[19,12,2]}],"12656184355":[{"color":[0.24313725531101227,0.250980406999588,0.27843138575553894],"class":"Part","cf":[1024.552490234375,17.197311401367188,-1246.779052734375,0,1,0,1,0,0,0,0,-1],"shape":1,"name":"Wall","children":[],"trans":0,"material":820,"reflect":0,"size":[7.024996757507324,8.44999885559082,1.6249980926513672]}],"11687402067":[{"color":[0.7686274647712708,0.1568627506494522,0.10980392247438431],"class":"Part","cf":[-55.29999923706055,6.0000128746032715,79.19999694824219,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":804,"reflect":0,"size":[19,12,2]}],"11687409605":[{"color":[0.501960813999176,0.7333333492279053,0.8588235378265381],"class":"Part","cf":[28.700000762939453,6.0000128746032715,39.20000076293945,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":1536,"reflect":0,"size":[19,12,2]}],"101651862787665":[{"color":[0.10588235408067703,0.16470588743686676,0.2078431397676468],"class":"Part","cf":[22.5,5,-9,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Part","children":[],"trans":0,"material":848,"reflect":0,"size":[1,10,10]}],"105836608538550":[{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-76.5650405883789,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.6000000238418579,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-75.17728424072266,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.20000000298023224,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-75.78390502929688,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.4000000059604645,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-76.97477722167969,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.699999988079071,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-77.53205108642578,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.8999999761581421,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-74.52458953857422,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]},{"color":[0.06666667014360428,0.06666667014360428,0.06666667014360428],"class":"Part","cf":[-77.34729766845703,26.35698127746582,-2375.689208984375,0,-1,0,0,0,-1,1,0,0],"shape":1,"name":"Part","children":[],"trans":0.8500000238418579,"material":256,"reflect":0,"size":[29.600494384765625,1,48.75149917602539]}],"8654579793":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"Part","cf":[-74.79011535644531,13.387561798095703,17.992141723632812,1,0,0,0,1,0,0,0,1],"shape":1,"name":"Gold Wall","children":[{"trans":0,"color":[1,1,1],"class":"Decal","face":5,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":1,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":2,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":4,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":3,"texture":"rbxassetid://2897170"},{"trans":0,"color":[1,1,1],"class":"Decal","face":0,"texture":"rbxassetid://2897170"}],"trans":0,"material":1056,"reflect":0,"size":[40.371803283691406,26.775123596191406,0.0010000000474974513]}],"137388531247424":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[0,0.5,0,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://105397320202882","name":"CelestialCircle","children":[],"trans":0,"material":256,"reflect":0,"size":[50.066925048828125,50.07966613769531,0.35647302865982056],"meshSize":[2.0026769638061523,2.0031867027282715,0.014258921146392822]}],"15508125361":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[-1588.9783935546875,21.34986114501953,2833.56884765625,-1,0,0,0,1,0,0,0,-1],"mesh":"https://assetdelivery.roblox.com/v1/asset/?id=8020307961","name":"Snow tree (Free)","children":[{"normal":"","color":"rbxassetid://8020312901","class":"SurfaceAppearance","metalness":"","roughness":""}],"trans":0,"material":256,"reflect":0,"size":[30.10731315612793,42.69972229003906,26.911800384521484],"meshSize":[33.933982849121094,51.20000076293945,30.18705177307129]}],"15353654638":[{"color":[0.9058823585510254,0.9058823585510254,0.9254902005195618],"class":"MeshPart","texture":"","cf":[2.2341837882995605,1.7473312616348267,-18.12821388244629,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://15353635174","name":"Mesh","children":[],"trans":0,"material":1552,"reflect":0,"size":[15.975482940673828,3.4946630001068115,16.19225311279297],"meshSize":[9.39228630065918,2.0545780658721924,9.519729614257812]}],"16069327423":[{"color":[0.9725490212440491,0.9725490212440491,0.9725490212440491],"class":"MeshPart","texture":"","cf":[-11.899703025817871,0.12529277801513672,-26.48775863647461,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://2668491300","name":"Snow","children":[],"trans":0,"material":1328,"reflect":0,"size":[5.661389350891113,0.25,7.815720558166504],"meshSize":[978.9409790039062,50,980.4375]},{"color":[0.9725490212440491,0.9725490212440491,0.9725490212440491],"class":"MeshPart","texture":"","cf":[-14.980876922607422,0.3899931311607361,-26.48775863647461,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://2668491300","name":"Snow","children":[],"trans":0,"material":1328,"reflect":0,"size":[8.356437683105469,0.779778003692627,7.815720558166504],"meshSize":[978.9409790039062,50,980.4375]}],"5533397292":[{"color":[0.01568627543747425,0.686274528503418,0.9254902005195618],"class":"MeshPart","texture":"","cf":[-61.6588134765625,3.5931951999664307,79.13201141357422,-1,0,0,0,0,-1,0,-1,0],"mesh":"rbxassetid://5533245667","name":"ice wall","children":[],"trans":0,"material":1536,"reflect":0,"size":[13.220000267028809,2.1640000343322754,7.2789998054504395],"meshSize":[50,6.084333419799805,23.918813705444336]}],"16164235601":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"","cf":[-15.050003051757812,1.0208733081817627,2.099975109100342,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://8886220386","name":"MeshPart","children":[{"normal":"rbxassetid://8885892507","color":"rbxassetid://8885870218","class":"SurfaceAppearance","metalness":"","roughness":"rbxassetid://8885891274"}],"trans":0,"material":256,"reflect":0,"size":[100,2,100],"meshSize":[50,2.0417466163635254,50]}],"132757970707421":[{"color":[0.6392157077789307,0.6352941393852234,0.6470588445663452],"class":"MeshPart","texture":"rbxassetid://123342689584210","cf":[0.002062559127807617,-0.002369999885559082,0.0018600672483444214,1,0,0,0,1,0,0,0,1],"mesh":"rbxassetid://118623500033302","name":"body_geom","children":[],"trans":0,"material":256,"reflect":0,"size":[1.0221519470214844,2,0.7648530006408691],"meshSize":[1.0221519470214844,2,0.7648530006408691]}]}]==])
local assetIds = {
 -- Lava Canyon's rock wall (3108354047) and Lava Wall floor (11687402067) come from cleaned models (Config.ZoneDressing).
 ["Lava Canyon"] = {"11687389472", "12656184355"},
 -- Crystal Caves' Realistic snow (16164235601) recipe is gone: its mesh has no InitialSize and drew a sheet
 -- hundreds of studs wide over the Ice Wall floor (docs/ZONE-ASSET-AUDIT.md T-058).
 ["Crystal Caves"] = {"11687409605", "5533397292", "16069327423"},
 ["Black Hole"] = {"101651862787665"},
 ["Outer Space"] = {"105836608538550"},
 ["Golden Kingdom"] = {"8654579793"},
 -- Celestial Realm's Light and Celestial Circle now come from cleaned models (Config.ZoneDressing).
}
local floors = {["Golden Kingdom"]="3049278531"}
-- Complete source models, cleaned by tools/rbxm_to_rbxmx.py into assets/zone-models and embedded as
-- ReplicatedStorage.Assets.ZoneModels.<id>. size is the target largest dimension; y = nil sits on the ground.
-- Celestial Body (10208390271) is not here: all of its parts are invisible carriers for particle emitters,
-- which the cleaner drops, so a static copy shows nothing (docs/ZONE-ASSET-AUDIT.md).
-- Ice Cave Entrance (108938727946471) is Crystal Caves' tunnel (Config.ZoneDressing TunnelModel).
local fullModels = {
 -- Its FileMesh halo renders about three times its part size, so the part-based size is kept small.
 ["Outer Space"] = {id = "11399290832", size = 28, y = 50},
 ["Dimensional Rift"] = {id = "10947935377", size = 18},
}
local modelClasses = {Model = true, Folder = true, Part = true, WedgePart = true, CornerWedgePart = true, MeshPart = true, UnionOperation = true, SpecialMesh = true, BlockMesh = true, CylinderMesh = true, Decal = true, Texture = true, SurfaceAppearance = true}
local materials = {}
for _, value in Enum.Material:GetEnumItems() do materials[value.Value] = value end
local shapes = {}
for _, value in Enum.PartType:GetEnumItems() do shapes[value.Value] = value end
local faces = {}
for _, value in Enum.NormalId:GetEnumItems() do faces[value.Value] = value end
local function createPart(parent, item, cf, size)
 local p = Instance.new(if item.class == "MeshPart" then "Part" else item.class)
 p.Name = item.name
 p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
 p.CFrame = cf
 p.Color = Color3.new(item.color[1], item.color[2], item.color[3])
 p.Material = materials[item.material] or Enum.Material.Plastic
 p.Transparency = math.clamp(item.trans, 0, 1)
 p.Reflectance = item.reflect
 if p:IsA("Part") and item.shape and shapes[item.shape] then p.Shape = shapes[item.shape] end
 p.Anchored = true
 p.CanCollide = false
 p.CanTouch = false
 p.CanQuery = false
 for _, child in item.children do
  if (child.class == "Decal" or child.class == "Texture") and faces[child.face] then
   local d = Instance.new(child.class)
   d.Texture = child.texture
   d.Face = faces[child.face]
   d.Transparency = child.trans
   d.Color3 = Color3.new(child.color[1], child.color[2], child.color[3])
   d.Parent = p
  elseif child.class == "SpecialMesh" then
   local m = Instance.new("SpecialMesh")
   local kinds = Enum.MeshType:GetEnumItems()
   for _, kind in kinds do if kind.Value == child.meshType then m.MeshType = kind break end end
   m.MeshId, m.TextureId = child.mesh, child.texture
   local factor = size.X / item.size[1]
   m.Scale = Vector3.new(child.scale[1], child.scale[2], child.scale[3]) * factor
   m.Offset = Vector3.new(child.offset[1], child.offset[2], child.offset[3]) * factor
   m.Parent = p
  end
 end
 if item.class == "MeshPart" then
  local mesh = Instance.new("SpecialMesh")
  mesh.MeshType = Enum.MeshType.FileMesh
  mesh.MeshId = item.mesh
  local texture = item.texture
  if texture == "" then
   for _, child in item.children do
    if child.class == "SurfaceAppearance" and child.color ~= "" then texture = child.color end
   end
  end
  mesh.TextureId = texture
  mesh.Scale = Vector3.new(size.X / item.meshSize[1], size.Y / item.meshSize[2], size.Z / item.meshSize[3])
  mesh.Parent = p
 end
 p.Parent = parent
 -- Serialized native MeshParts retain PBR maps, which runtime scripts cannot write.
 if item.class == "MeshPart" then
  local assets = ReplicatedStorage:FindFirstChild("Assets")
  local templates = assets and assets:FindFirstChild("ZonePbrModels")
  local id = string.match(item.mesh, "(%d+)$")
  local template = templates and id and templates:FindFirstChild(id)
  if template and template:IsA("MeshPart") then
   local native = template:Clone()
   native.Name, native.Size, native.CFrame = p.Name, p.Size, p.CFrame
   native.Color, native.Material, native.Transparency = p.Color, p.Material, p.Transparency
   native.Anchored, native.CanCollide, native.CanTouch, native.CanQuery = true, false, false, false
   native.Parent = p.Parent
   p:Destroy()
   return native
  end
 end
 return p
end
-- World-axis bounds of the parts a player can see (not fully transparent, or carrying a decal or texture).
-- Invisible helper parts in the source models (a 565-stud cylinder in Golden Of The Void) would otherwise set the scale.
local function visibleBounds(model)
 local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
 for _, p in model:GetDescendants() do
  if p:IsA("BasePart") and (p.Transparency < 1 or p:FindFirstChildWhichIsA("Decal")) then
   local h = p.Size / 2
   for _, c in {Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1)} do
    local w = p.CFrame:PointToWorldSpace(h * c)
    lo, hi = lo:Min(w), hi:Max(w)
   end
  end
 end
 if lo.X > hi.X then
  local box, size = model:GetBoundingBox()
  return box.Position, size
 end
 return (lo + hi) / 2, hi - lo
end
-- A cleaned copy of ReplicatedStorage.Assets.ZoneModels.<id>, or nil with a warning when it is missing.
local function cloneModel(id)
 local assets = ReplicatedStorage:FindFirstChild("Assets")
 local library = assets and assets:FindFirstChild("ZoneModels")
 local source = library and library:FindFirstChild(id)
 if not (source and source:IsA("Model")) then
  warn("ZoneAssetParts: missing zone model " .. id)
  return nil
 end
 local model = source:Clone()
 -- The file is already cleaned; repeat the allowlist and the static flags at runtime anyway.
 for _, item in model:GetDescendants() do
  if not modelClasses[item.ClassName] then
   item:Destroy()
  elseif item:IsA("BasePart") and item.Transparency >= 1 and not item:FindFirstChildWhichIsA("Decal") then
   -- Invisible helpers that the removed scripts used to show (Golden Of The Void's lasers) stay hidden forever.
   item:Destroy()
  elseif item:IsA("BasePart") then
   item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery = true, false, false, false
  end
 end
 model:SetAttribute("SourceModelId", id)
 return model
end
-- The first visible part of a single-part model.
local function onlyPart(model)
 for _, item in model:GetDescendants() do
  if item:IsA("BasePart") then return item end
 end
 return nil
end
local function placeModel(group, spec, halfWidth, zMid)
 for _, side in {-1, 1} do
  local model = cloneModel(spec.id)
  if not model then return end
  model.Name = "Model_" .. spec.id .. "_" .. tostring(side)
  model.Parent = group
  local _, raw = visibleBounds(model)
  model:ScaleTo(spec.size / math.max(raw.X, raw.Y, raw.Z))
  local center, size = visibleBounds(model)
  -- Outside the chase walls, turned to face the alley; the visible centre lands on the target.
  local target = Vector3.new(side * (halfWidth + 55), spec.y or 1 + size.Y / 2, zMid)
  model:PivotTo(CFrame.new(target) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(-center) * model:GetPivot())
 end
end
local ZoneAssetParts = {}
function ZoneAssetParts.build(zoneFolder, theme, halfWidth, zMid, span)
 local group = Instance.new("Folder")
 group.Name = "ImportedStaticVisuals"
 group.Parent = zoneFolder
 local floorId = floors[theme]
 if floorId then
  local floor = createPart(group, data[floorId][1], CFrame.new(0, 1.055, zMid), Vector3.new(halfWidth * 2, 0.04, span))
  if floorId == "3049278531" then floor.Transparency = 0.55 end
  floor:SetAttribute("SourceModelId", floorId)
  floor.Name = "SuppliedFloor"
 end
 -- Config.ZoneDressing: standing models, a chase-wall skin and a floor overlay, all from cleaned models.
 -- The ZonePbrModels templates have no InitialSize, so recipe copies of the Snow tree and Realistic snow
 -- rendered about 1000 and 600 studs across; the cleaned models keep their size.
 local dressing = Config.ZoneDressing[theme]
 local floorSource = dressing and dressing.FloorModel and cloneModel(dressing.FloorModel)
 local floorPart = floorSource and onlyPart(floorSource)
 if floorPart then
  floorPart.Name = "SuppliedFloor"
  floorPart.Size, floorPart.CFrame = Vector3.new(halfWidth * 2, 0.04, span), CFrame.new(0, 1.055, zMid)
  floorPart:SetAttribute("SourceModelId", dressing.FloorModel)
  floorPart.Parent = group
 end
 -- A low snow layer over the whole walking floor; players walk on the real floor beneath it.
 if dressing and dressing.FloorSnow then
  local layer = Instance.new("Folder")
  layer.Name = "FloorSnow"
  layer.Parent = group
  local tiles, depth = dressing.FloorSnowTiles, dressing.FloorSnowHeight
  for i = 1, tiles do
   local source = cloneModel(dressing.FloorSnow)
   local tile = source and onlyPart(source)
   if tile then
    tile.Name = "FloorSnow" .. i
    tile.Size = Vector3.new(halfWidth * 2, depth, span / tiles)
    tile.CFrame = CFrame.new(0, 1.08 + depth / 2, zMid + span / 2 - (i - 0.5) * span / tiles)
    tile:SetAttribute("SourceModelId", dressing.FloorSnow)
    tile.Parent = layer
   end
  end
 end
 -- Scary Wall has a tiled base and two weathering decals on local Front (-Z).
 -- Face that side out on both skins and retain the original 0.3-stud thickness.
 if dressing and dressing.PanelModel then
  local panels = Instance.new("Folder")
  panels.Name = "WallPanels"
  panels.Parent = group
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and wall.Name:match("^Wall%d+_%-?1$") then
    for _, normal in {-1, 1} do
     local source = cloneModel(dressing.PanelModel)
     local panel = source and onlyPart(source)
     if panel then
      local outward = Vector3.xAxis * normal
      local at = wall.Position + outward * ((wall.Size.X + panel.Size.Z) / 2 - 0.01)
      panel.Name = wall.Name .. (if normal == 1 then "Right" else "Left")
      panel.Size = Vector3.new(wall.Size.Z, wall.Size.Y, panel.Size.Z)
      panel.CFrame = CFrame.lookAlong(at, outward)
      panel:SetAttribute("SourceModelId", dressing.PanelModel)
      -- Cool the white brick and weathering together so the sunlit face retains contrast.
      for _, layer in panel:GetChildren() do
       if layer:IsA("Decal") then layer.Color3 = Color3.fromRGB(74, 108, 158) end
      end
      panel.Parent = panels
     end
    end
   end
  end
 end
 if dressing and dressing.WallModel then
  local walls = Instance.new("Folder")
  walls.Name = "WallSkins"
  walls.Parent = group
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
    -- Mesh X runs along the wall, Y through it and -Z up (its jagged edge). Only its -Y face is
    -- modelled, so one copy turns that face to the alley and a second to the outside. Each keeps the
    -- source part's depth-to-height ratio, so the ice relief stays 3D: full wall height from below the
    -- ground, its back plane on the far face of the collision wall, the relief standing proud of the
    -- near face. Collision stays with the unchanged wall.
    local side = math.sign(wall.Position.X)
    local height = wall.Size.Y + 0.4
    for _, facing in {{name = "Skin", out = -1}, {name = "SkinOut", out = 1}} do
     local source = cloneModel(dressing.WallModel)
     local skin = source and onlyPart(source)
     if skin then
      local depth = height * skin.Size.Y / skin.Size.Z
      -- Mesh +Y points away from the face being shown.
      local up = -side * facing.out
      local back = wall.Position.X + up * wall.Size.X / 2
      skin.Name = wall.Name .. facing.name
      skin.Size = Vector3.new(wall.Size.Z + 0.2, depth, height)
      skin.CFrame = CFrame.fromMatrix(Vector3.new(back - up * depth / 2, wall.Position.Y, wall.Position.Z), -up * Vector3.zAxis, up * Vector3.xAxis)
      skin:SetAttribute("SourceModelId", dressing.WallModel)
      skin.Parent = walls
     end
    end
   end
  end
 end
 -- Rows of a rock-wall model (X along the row, Y up, Z its depth) along each side's chase walls, turned so
 -- the row runs along the alley. Every copy scales evenly, so the rock keeps its own depth-to-height ratio:
 -- the lowest rock reaches RockSink below the ground and the lowest top stands RockAbove over the wall.
 -- Only the length stretches, so whole copies fill the side end to end. Centred on the collision wall, the
 -- staggered slabs enclose it and stand proud of both faces; collision stays with the unchanged wall.
 if dressing and dressing.RockWallModel then
  local rocks = Instance.new("Folder")
  rocks.Name = "RockWalls"
  rocks.Parent = group
  -- A copy whose slabs all reach down to the source's lowest bottom (they differ by up to 1.7 studs), tops
  -- unchanged, so none floats once placed. The slabs lean only a few degrees, so growing along their own Y
  -- is close to growing straight down; done before measuring, so the fit along the alley stays exact.
  local function groundedRock()
   local model = cloneModel(dressing.RockWallModel)
   if not model then return nil end
   local centre, size = visibleBounds(model)
   for _, p in model:GetDescendants() do
    if p:IsA("BasePart") then
     local r, h = p.CFrame, p.Size / 2
     local lift = r.Y - (math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z) - (centre.Y - size.Y / 2)
     if lift > 0 then
      p.Size += Vector3.new(0, lift, 0)
      p.CFrame -= r.UpVector * lift / 2
     end
    end
   end
   return model
  end
  for _, side in {-1, 1} do
   local zLo, zHi, wallX, wallTop = math.huge, -math.huge, nil, -math.huge
   for _, wall in zoneFolder:GetChildren() do
    if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") and math.sign(wall.Position.X) == side then
     zLo, zHi = math.min(zLo, wall.Position.Z - wall.Size.Z / 2), math.max(zHi, wall.Position.Z + wall.Size.Z / 2)
     wallX, wallTop = wall.Position.X, math.max(wallTop, wall.Position.Y + wall.Size.Y / 2)
    end
   end
   local probe = wallX and groundedRock()
   if probe then
    local centre, size = visibleBounds(probe)
    -- The lowest slab top over the source's bottom sets the even scale.
    local lowestTop = math.huge
    for _, p in probe:GetDescendants() do
     if p:IsA("BasePart") then
      local r, h = p.CFrame, p.Size / 2
      lowestTop = math.min(lowestTop, r.Y + math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z)
     end
    end
    local scale = (wallTop + dressing.RockAbove + dressing.RockSink) / (lowestTop - (centre.Y - size.Y / 2))
    local count = math.max(1, math.floor((zHi - zLo) / (size.X * scale) + 0.5))
    local length = (zHi - zLo) / count
    local stretch = length / (size.X * scale)
    for i = 1, count do
     local model = if i == 1 then probe else groundedRock()
     if model then
      -- Model X runs along the alley (world Z), model Y stays up.
      local frame = CFrame.fromMatrix(Vector3.new(wallX, -dressing.RockSink + size.Y * scale / 2, zLo + (i - 0.5) * length), Vector3.zAxis, Vector3.yAxis)
      for _, p in model:GetDescendants() do
       if p:IsA("BasePart") then
        local offset, turn = p.Position - centre, p.CFrame.Rotation
        p.Size = Vector3.new(p.Size.X * scale * stretch, p.Size.Y * scale, p.Size.Z * scale)
        p.CFrame = frame * CFrame.new(offset.X * scale * stretch, offset.Y * scale, offset.Z * scale) * turn
       end
      end
      model.Name = "RockWall_" .. side .. "_" .. i
      model.Parent = rocks
     end
    end
   end
  end
 end
 -- An ice cave tunnel along the whole zone: overlapping copies of the cave model, entrance toward the start
 -- sign (source -Z turned to +Z). The side walls' inner lofts are made flush and scaled evenly so that face
 -- stands TunnelInset in front of each collision wall's inner face; the walkway between is open up to the roof.
 if dressing and dressing.TunnelModel then
  local tunnel = Instance.new("Folder")
  tunnel.Name = "IceTunnel"
  tunnel.Parent = group
  local function topOf(p)
   local r, h = p.CFrame, p.Size / 2
   return r.Y + math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z
  end
  -- A copy without the skipped groups, its floor level (source Y), and the side walls' flush inner face.
  local function caveCopy()
   local model = cloneModel(dressing.TunnelModel)
   if not model then return nil end
   local floorY, skipped = -math.huge, {}
   for _, item in model:GetDescendants() do
    if item:IsA("BasePart") and item:FindFirstAncestor(dressing.TunnelFloor) then floorY = math.max(floorY, topOf(item)) end
    if table.find(dressing.TunnelSkip, item.Name) then table.insert(skipped, item) end
   end
   for _, item in skipped do item:Destroy() end
   -- The lofts facing the walkway (inner face within a quarter of the nearest) move out to the widest one.
   -- They differ by about 0.2 source studs; the snow caps, roof and outer lofts behind still overlap them.
   local face = 0
   local walls = {}
   for _, name in dressing.TunnelWalls do
    local wall = model:FindFirstChild(name, true)
    local lofts, nearest = {}, math.huge
    for _, p in wall and wall:GetChildren() or {} do
     if p:IsA("BasePart") then
      local inner = math.abs(p.Position.X) - p.Size.X / 2
      table.insert(lofts, {part = p, inner = inner})
      nearest = math.min(nearest, inner)
     end
    end
    for _, loft in lofts do
     if loft.inner <= nearest * 1.25 then
      table.insert(walls, loft)
      face = math.max(face, loft.inner)
     end
    end
   end
   for _, loft in walls do
    loft.part.CFrame += Vector3.new(math.sign(loft.part.Position.X) * (face - loft.inner), 0, 0)
   end
   return model, floorY, face
  end
  local floor = zoneFolder:FindFirstChild("Floor")
  local floorTop = if floor and floor:IsA("BasePart") then floor.Position.Y + floor.Size.Y / 2 else 1.04
  -- Source Z extent of parts from their corners (a wedge has no corners on its top front edge).
  local function zExtent(parts)
   local lo, hi = math.huge, -math.huge
   for _, p in parts do
    local h = p.Size / 2
    for _, c in {Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1)} do
     if not (p:IsA("WedgePart") and c.Y > 0 and c.Z < 0) then
      local z = p.CFrame:PointToWorldSpace(h * c).Z
      lo, hi = math.min(lo, z), math.max(hi, z)
     end
    end
   end
   return lo, hi
  end
  local function partsIn(root, names)
   local list = {}
   for _, p in root:GetDescendants() do
    if p:IsA("BasePart") then
     local keep = names == nil
     for _, name in names or {} do keep = keep or p:FindFirstAncestor(name) ~= nil end
     if keep then table.insert(list, p) end
    end
   end
   return list
  end
  local probe, floorY, face = caveCopy()
  if probe and face > 0 then
   local scale = (halfWidth - dressing.TunnelInset) / face
   local centre = visibleBounds(probe)
   -- Every copy's walls and roof share this stretch; consecutive copies overlap on it, so neither has a gap.
   local shellLo, shellHi = -math.huge, math.huge
   for _, name in {dressing.TunnelWalls[1], dressing.TunnelWalls[2], dressing.TunnelRoof} do
    local lo, hi = zExtent(partsIn(probe, {name}))
    shellLo, shellHi = math.max(shellLo, lo), math.min(shellHi, hi)
   end
   local shell = (shellHi - shellLo) * scale
   -- Whole copies whose shells run from the start sign to the zone end, each sharing at least TunnelOverlap
   -- of the shell with the next. The roof's edges taper, so both ends reach TunnelOverrun into the gates.
   local first, last = zMid + span / 2 + dressing.TunnelOverrun, zMid - span / 2 - dressing.TunnelOverrun
   local count = 1 + math.max(1, math.ceil((first - last - shell) / (shell * (1 - dressing.TunnelOverlap))))
   local step = (first - last - shell) / (count - 1)
   local origin = Vector3.new(centre.X, floorY, shellLo)
   -- Keeps a piece of an end copy inside [last, first]: a piece lined up with the alley is cut back so its face
   -- lands on the boundary (wall lofts, snow caps); a turned one (wedges, icicles, crystals) moves back instead.
   local function keepInside(p)
    local lo, hi = zExtent({p})
    local over, under = math.max(0, hi - first), math.max(0, last - lo)
    if over + under <= 1e-3 then return end
    local axis
    for _, a in {{p.CFrame.XVector, Vector3.xAxis}, {p.CFrame.YVector, Vector3.yAxis}, {p.CFrame.ZVector, Vector3.zAxis}} do
     if math.abs(a[1].Z) > 0.999 then axis = a[2] end
    end
    if axis and not p:IsA("WedgePart") then
     local length = p.Size:Dot(axis)
     if over + under >= length - 0.05 then
      p:Destroy()
      return
     end
     p.Size -= axis * (over + under)
     p.CFrame += Vector3.new(0, 0, (under - over) / 2)
    else
     p.CFrame += Vector3.new(0, 0, under - over)
    end
   end
   tunnel:SetAttribute("Copies", count)
   tunnel:SetAttribute("Scale", scale)
   tunnel:SetAttribute("ShellOverlap", (shell - step) / shell)
   for i = 1, count do
    local model = if i == 1 then probe else caveCopy()
    if model then
     -- Source -Z (the entrance) faces +Z, toward the start sign; the source floor lands on the zone floor.
     local frame = CFrame.new(0, floorTop, first - (i - 1) * step) * CFrame.Angles(0, math.pi, 0)
     local parts = partsIn(model)
     for _, p in parts do
      local at, turn = p.Position, p.CFrame.Rotation
      p.Size *= scale
      p.CFrame = frame * CFrame.new((at - origin) * scale) * turn
     end
     if i == 1 or i == count then
      for _, p in parts do keepInside(p) end
     end
     model.Name = "IceTunnel_" .. i
     model.Parent = tunnel
    end
   end
   -- The ice faces slope back up to 1.9 studs, so opaque walls would show between them. Only the walls' look
   -- changes; size, position, CanCollide and CanQuery stay, so players and the chase meet the same walls.
   if dressing.TunnelHidesWalls then
    for _, wall in zoneFolder:GetChildren() do
     if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then wall.Transparency = 1 end
    end
   end
  end
 end
 -- Ice wall tiles as the walking floor. Mesh X runs along the alley and Z across; only its -Y face is
 -- modelled, so it faces up, squashed to FloorTileRelief just above the zone floor. Non-colliding: players
 -- walk on the flat real floor beneath, and the relief is too low to hide their feet.
 local tileModel = dressing and dressing.FloorTileModel
 if tileModel then
  local tiles = Instance.new("Folder")
  tiles.Name = "FloorTiles"
  tiles.Parent = group
  local floor = zoneFolder:FindFirstChild("Floor")
  local floorTop = if floor and floor:IsA("BasePart") then floor.Position.Y + floor.Size.Y / 2 else 1.04
  local probe = cloneModel(tileModel)
  local sample = probe and onlyPart(probe)
  if sample and sample:IsA("MeshPart") then
   local width, relief = dressing.FloorTileWidth, dressing.FloorTileRelief
   local count = math.max(1, math.floor(span / (width * sample.MeshSize.X / sample.MeshSize.Z) + 0.5))
   local length = span / count
   for i = 1, count do
    local source = if i == 1 then probe else cloneModel(tileModel)
    local tile = source and onlyPart(source)
    if tile then
     tile.Name = "FloorTile" .. i
     tile.Size = Vector3.new(length, relief, width)
     -- Mesh X along the alley, mesh -Y (the modelled face) up; just above the zone floor so they never fight.
     local at = Vector3.new(0, floorTop + 0.005 + relief / 2, zMid + span / 2 - (i - 0.5) * length)
     tile.CFrame = CFrame.fromMatrix(at, Vector3.zAxis, -Vector3.yAxis)
     tile:SetAttribute("SourceModelId", tileModel)
     tile.Parent = tiles
    end
   end
  end
 end
 -- A translucent shell of the moving floor's source part over each chase wall, its texture on both long
 -- faces; slightly larger than the wall, from below the ground to above the top. Collision stays with
 -- the unchanged wall; client/WaterMotion scrolls the textures (MovingTexture).
 local movingRecipe = dressing and dressing.MovingWallRecipe
 if movingRecipe and data[movingRecipe] then
  local shells = Instance.new("Folder")
  shells.Name = "MovingWalls"
  shells.Parent = group
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
    local shell = createPart(shells, data[movingRecipe][1], CFrame.new(wall.Position), wall.Size + Vector3.new(0.2, 0.2, 0.1))
    shell.Name = wall.Name .. "Gold"
    shell.Transparency = 0.55
    local texture = shell:FindFirstChildOfClass("Texture")
    if texture then
     texture.Face = Enum.NormalId.Right
     local other = texture:Clone()
     other.Face = Enum.NormalId.Left
     other.Parent = shell
    end
    shell:SetAttribute("SourceModelId", movingRecipe)
    shell:SetAttribute("MovingTexture", true)
   end
  end
 end
 -- Candy floor bricks (source X across the alley, Z along it), scaled evenly and flattened onto the walking
 -- floor, repeated along the zone and cut to it, so the stripes run wall to wall and end to end. Players walk
 -- on the flat real floor beneath.
 local brickModel = dressing and dressing.BrickFloorModel
 if brickModel then
  local bricks = Instance.new("Folder")
  bricks.Name = "CandyFloor"
  bricks:SetAttribute("SourceModelId", brickModel)
  bricks.Parent = group
  local k, zHi, zLo = dressing.BrickFloorScale, zMid + span / 2, zMid - span / 2
  local probe = cloneModel(brickModel)
  if probe then
   local centre, size = visibleBounds(probe)
   local length = size.Z * k
   for i = 1, math.ceil(span / length) do
    local model = if i == 1 then probe else cloneModel(brickModel)
    if model then
     local tileZ = zHi - (i - 0.5) * length
     for _, p in model:GetDescendants() do
      if p:IsA("BasePart") then
       -- The bricks are only turned about Y in half turns, so their local X and Z stay world X and Z.
       local at, half = (p.Position - centre) * k, p.Size * k / 2
       local x0, x1 = math.max(at.X - half.X, -halfWidth), math.min(at.X + half.X, halfWidth)
       local z0, z1 = math.max(tileZ + at.Z - half.Z, zLo), math.min(tileZ + at.Z + half.Z, zHi)
       if x1 - x0 > 0.01 and z1 - z0 > 0.01 then
        p.Size = Vector3.new(x1 - x0, 0.04, z1 - z0)
        p.CFrame = CFrame.new((x0 + x1) / 2, 1.055, (z0 + z1) / 2)
        p.Parent = bricks
       end
      end
     end
     model:Destroy()
    end
   end
  end
 end
 -- The sprinkle plate on both faces of every chase wall: its decal (local Top) turned away from the wall and
 -- tiled, its thickness (local Y) kept, full wall height from below the ground. Collision stays with the wall.
 local skinModel = dressing and dressing.WallSkinModel
 if skinModel then
  local skins = Instance.new("Folder")
  skins.Name = "CandyWalls"
  skins.Parent = group
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
    for _, normal in {-1, 1} do
     local source = cloneModel(skinModel)
     local skin = source and onlyPart(source)
     if skin then
      local outward, depth = Vector3.xAxis * normal, skin.Size.Y
      skin.Name = wall.Name .. (if normal == 1 then "Right" else "Left")
      skin.Size = Vector3.new(wall.Size.Z, depth, wall.Size.Y)
      skin.CFrame = CFrame.fromMatrix(wall.Position + outward * ((wall.Size.X + depth) / 2 - 0.01), Vector3.zAxis, outward)
      for _, decal in skin:GetChildren() do
       if decal:IsA("Decal") then
        -- Stretched over a wall the 512-stud plate's image squashes; square tiles keep its sprinkles round.
        local tiled = Instance.new("Texture")
        tiled.Texture, tiled.Face, tiled.Color3, tiled.Transparency = decal.Texture, decal.Face, decal.Color3, decal.Transparency
        tiled.StudsPerTileU, tiled.StudsPerTileV = dressing.WallSkinTile, dressing.WallSkinTile
        tiled.Parent = skin
        decal:Destroy()
       end
      end
      skin:SetAttribute("SourceModelId", skinModel)
      skin.Parent = skins
     end
    end
   end
  end
 end
 -- Cotton candy pads (source X across, Z along) on both wall tops, end to end, in the source's colour order.
 -- Scaled evenly; each sits on the rim, its inner edge at most WallTopReach over the walkway.
 local padModel = dressing and dressing.WallTopModel
 if padModel then
  local pads = Instance.new("Folder")
  pads.Name = "WallTopPads"
  pads.Parent = group
  local probe = cloneModel(padModel)
  local source = {}
  for _, p in probe and probe:GetDescendants() or {} do
   if p:IsA("BasePart") then table.insert(source, p) end
  end
  table.sort(source, function(a, b) return a.Position.Z < b.Position.Z end)
  if #source > 1 then
   local k = dressing.WallTopScale
   local pitch = (source[#source].Position.Z - source[1].Position.Z) / (#source - 1) * k
   local count = math.max(1, math.floor(span / pitch + 0.5))
   local step = span / count
   for _, side in {-1, 1} do
    for i = 1, count do
     local pad = source[(i - 1) % #source + 1]:Clone()
     pad.Size *= k
     pad.CFrame = CFrame.new(side * (halfWidth - dressing.WallTopReach + pad.Size.X / 2), dressing.WallTopBase + pad.Size.Y / 2, zMid + span / 2 - (i - 0.5) * step)
     pad.Name = ("WallTop%d_%d"):format(i, side)
     pad:SetAttribute("SourceModelId", padModel)
     pad.Parent = pads
    end
   end
  end
 end
 -- Two Cotton Candy Stands just past the gate, outside the walls, the pads and the sign's ends.
 local standModel = dressing and dressing.StandModel
 if standModel then
  for _, side in {-1, 1} do
   local model = cloneModel(standModel)
   if model then
    model.Name = "CandyStand_" .. side
    model.Parent = group
    local _, raw = visibleBounds(model)
    model:ScaleTo(dressing.StandHeight / raw.Y)
    local centre, size = visibleBounds(model)
    local target = Vector3.new(side * (dressing.StandInner + size.X / 2), 1 + size.Y / 2, zMid + span / 2 - dressing.StandAt - size.Z / 2)
    model:PivotTo(CFrame.new(target - centre) * model:GetPivot())
   end
  end
 end
 -- Candy clouds over the walkway. A file mesh draws at its own size times Scale, whatever the part's size,
 -- so the part is sized to match what is drawn.
 local cloudModel = dressing and dressing.CloudModel
 if cloudModel then
  local clouds = Instance.new("Folder")
  clouds.Name = "CandyClouds"
  clouds.Parent = group
  local native = dressing.CloudMeshSize
  local k = dressing.CloudSize / math.max(native.X, native.Y, native.Z)
  for i, at in dressing.CloudAt do
   local source = cloneModel(cloudModel)
   local cloud = source and onlyPart(source)
   local mesh = cloud and cloud:FindFirstChildOfClass("SpecialMesh")
   if cloud and mesh then
    mesh.Scale = Vector3.one * k
    cloud.Size = native * k
    cloud.CFrame = CFrame.new(dressing.CloudX[i], dressing.CloudBottom + cloud.Size.Y / 2, zMid + span / 2 - at * span) * CFrame.Angles(0, math.rad(dressing.CloudYaw[i]), 0)
    cloud.Name = "CandyCloud" .. i
    cloud:SetAttribute("SourceModelId", cloudModel)
    cloud.Parent = clouds
   end
  end
 end
 -- The skybox's image as a canopy high over this zone only (a Sky would change every zone's sky). The part is
 -- invisible; its images face down to the hallway and up to a high camera.
 if dressing and dressing.SkyTexture then
  local sky = Instance.new("Part")
  sky.Name = "CandySky"
  sky.Size = Vector3.new(dressing.SkyWidth, 1, span)
  sky.CFrame = CFrame.new(0, dressing.SkyHeight, zMid)
  sky.Transparency = 1
  sky.CastShadow = false
  sky.Anchored, sky.CanCollide, sky.CanTouch, sky.CanQuery = true, false, false, false
  -- One image per face: the skybox image is not seamless, so tiling it shows hard seams.
  for _, face in {Enum.NormalId.Bottom, Enum.NormalId.Top} do
   local image = Instance.new("Decal")
   image.Texture, image.Face = dressing.SkyTexture, face
   image.Parent = sky
  end
  sky:SetAttribute("SourceModelId", dressing.SkySource)
  sky.Parent = group
 end
 -- Grassland: the Texture Pack's baseplate as the floor overlay, its Top image tiled; players walk on the flat
 -- real floor beneath.
 local grassModel = dressing and dressing.GrassFloorModel
 if grassModel then
  local source = cloneModel(grassModel)
  local plate = source and source:FindFirstChild(dressing.GrassFloorPart, true)
  if plate and plate:IsA("BasePart") then
   plate.Name = "SuppliedFloor"
   plate.Size, plate.CFrame = Vector3.new(halfWidth * 2, 0.04, span), CFrame.new(0, 1.055, zMid)
   for _, decal in plate:GetChildren() do
    if decal:IsA("Decal") then
     if decal.Face == Enum.NormalId.Top then
      local tiled = Instance.new("Texture")
      tiled.Texture, tiled.Face, tiled.Color3, tiled.Transparency = decal.Texture, decal.Face, decal.Color3, decal.Transparency
      tiled.StudsPerTileU, tiled.StudsPerTileV = dressing.GrassFloorTile, dressing.GrassFloorTile
      tiled.Parent = plate
     end
     decal:Destroy()
    end
   end
   plate:SetAttribute("SourceModelId", grassModel)
   plate.Parent = group
  end
 end
 -- Vine wall panels on both faces of every chase wall. The source trellis stands along Z with its back (the
 -- posts) at +X and the vines on -X; each copy turns its vines away from the wall it covers. Scaled evenly to
 -- VineHeight, whole panels along the wall, stretched only along it so they meet end to end.
 local vineModel = dressing and dressing.VineModel
 if vineModel then
  local vines = Instance.new("Folder")
  vines.Name = "VineWalls"
  vines.Parent = group
  local probe = cloneModel(vineModel)
  if probe then
   local centre, size = visibleBounds(probe)
   local k = dressing.VineHeight / size.Y
   for _, wall in zoneFolder:GetChildren() do
    if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
     local count = math.max(1, math.floor(wall.Size.Z / (size.Z * k) + 0.5))
     local stretch = wall.Size.Z / (count * size.Z * k)
     for _, normal in {-1, 1} do
      local face = wall.Position.X + normal * wall.Size.X / 2
      for i = 1, count do
       local model = if probe then probe else cloneModel(vineModel)
       probe = nil
       if model then
        -- Local +X (the posts) toward the wall, local Y up; the panel's back lands on the wall's face.
        local at = Vector3.new(face + normal * size.X * k / 2, dressing.VineBottom + size.Y * k / 2, wall.Position.Z + wall.Size.Z / 2 - (i - 0.5) * wall.Size.Z / count)
        local frame = CFrame.fromMatrix(at, -normal * Vector3.xAxis, Vector3.yAxis)
        for _, p in model:GetDescendants() do
         if p:IsA("BasePart") then
          local offset, turn = p.Position - centre, p.CFrame.Rotation
          -- Stretch the part along whichever of its axes runs along the wall (world Z in the source).
          local along = Vector3.zero
          for _, a in {{turn.XVector, Vector3.xAxis}, {turn.YVector, Vector3.yAxis}, {turn.ZVector, Vector3.zAxis}} do
           if math.abs(a[1].Z) > 0.999 then along = a[2] end
          end
          p.Size = p.Size * k + along * p.Size:Dot(along) * k * (stretch - 1)
          p.CFrame = frame * CFrame.new(offset.X * k, offset.Y * k, offset.Z * k * stretch) * turn
         end
        end
        model.Name = wall.Name .. (if normal == 1 then "Right" else "Left") .. i
        model.Parent = vines
       end
      end
     end
    end
   end
  end
 end
 -- Two Tiki Idols at the front against the walls, facing the walkway (the source faces -Z).
 local tikiModel = dressing and dressing.TikiModel
 if tikiModel then
  for _, side in {-1, 1} do
   local model = cloneModel(tikiModel)
   if model then
    model.Name = "TikiIdol_" .. side
    model.Parent = group
    local _, raw = visibleBounds(model)
    model:ScaleTo(dressing.TikiHeight / raw.Y)
    model:PivotTo(CFrame.Angles(0, side * math.pi / 2, 0) * model:GetPivot())
    local centre, size = visibleBounds(model)
    local target = Vector3.new(side * (dressing.TikiInner + size.X / 2), 1.08 + size.Y / 2, zMid + span / 2 - dressing.TikiAt)
    model:PivotTo(CFrame.new(target - centre) * model:GetPivot())
   end
  end
 end
 -- Tiki Torches along both walls behind the idols. FlameAt (the bowl's top) and FlameScale tell the client's
 -- ZoneEffects where to light them; the source's invisible flame carrier is gone with the other helpers.
 local torchModel = dressing and dressing.TorchModel
 if torchModel then
  local torches = Instance.new("Folder")
  torches.Name = "TikiTorches"
  torches.Parent = group
  for _, side in {-1, 1} do
   for i = 1, dressing.TorchCount do
    local model = cloneModel(torchModel)
    if model then
     model.Name = ("TikiTorch%d_%d"):format(i, side)
     model.Parent = torches
     local _, raw = visibleBounds(model)
     local k = dressing.TorchHeight / raw.Y
     model:ScaleTo(k)
     local centre, size = visibleBounds(model)
     local along = dressing.TorchFrom + (i - 1) * (dressing.TorchTo - dressing.TorchFrom) / math.max(1, dressing.TorchCount - 1)
     local target = Vector3.new(side * (dressing.TorchInner + size.X / 2), 1.08 + size.Y / 2, zMid + span / 2 - along)
     model:PivotTo(CFrame.new(target - centre) * model:GetPivot())
     model:SetAttribute("FlameAt", target + Vector3.new(0, size.Y / 2, 0))
     model:SetAttribute("FlameScale", k)
     model:SetAttribute("TorchIndex", i)
    end
   end
  end
 end
 -- Black Hole zone: the swirl disc lies flat in the middle of the walkway (alley centre, zone middle), its
 -- underside BlackHoleBottom studs up, just over the floor; a grey see-through cylinder of the same diameter
 -- stands on it and runs straight up PillarHeight studs. The client spins the disc and adds a faint rising
 -- stream (Config.ZoneBlackHole). Both are anchored with collision, touch and query off: players walk through.
 local holeModel = dressing and dressing.BlackHoleModel
 if holeModel then
  local source = cloneModel(holeModel)
  local disc = source and onlyPart(source)
  if disc then
   -- The published part is 9 x 0.2 x 9; the disc keeps that thickness and takes the configured diameter.
   local thickness, diameter = disc.Size.Y, dressing.BlackHoleDiameter
   disc.Name = "BlackHole"
   disc.Size = Vector3.new(diameter, thickness, diameter)
   disc.CFrame = CFrame.new(0, dressing.BlackHoleBottom + thickness / 2, zMid)
   disc.CastShadow = false
   disc:SetAttribute("SourceModelId", holeModel)
   disc.Parent = group
   local top = dressing.BlackHoleBottom + thickness
   local pillar = Instance.new("Part")
   pillar.Name = "BlackHolePillar"
   pillar.Shape = Enum.PartType.Cylinder
   -- A Cylinder part's axis runs along its X size; turned a quarter about Z it stands upright.
   pillar.Size = Vector3.new(dressing.PillarHeight, diameter, diameter)
   pillar.CFrame = CFrame.new(0, top + dressing.PillarHeight / 2, zMid) * CFrame.Angles(0, 0, math.pi / 2)
   pillar.Color = dressing.PillarColor
   pillar.Material = dressing.PillarMaterial
   pillar.Transparency = dressing.PillarTransparency
   pillar.CastShadow = false
   pillar.Anchored, pillar.CanCollide, pillar.CanTouch, pillar.CanQuery = true, false, false, false
   pillar:SetAttribute("SourceModelId", "built-in")
   pillar.Parent = group
  end
 end
 -- Celestial Realm: the white Light block over the whole walking floor and on both faces and the top of every
 -- chase wall (unrotated boxes: X across, Y up, Z along), each face full wall height from the wall's base on the
 -- ground. Collision stays with the unchanged walls and floor underneath.
 local lightModel = dressing and dressing.LightModel
 if lightModel then
  local light = Instance.new("Folder")
  light.Name = "CelestialLight"
  light.Parent = group
  local function lightPart(name, size, at, colour)
   local source = cloneModel(lightModel)
   local p = source and onlyPart(source)
   if p then
    p.Name, p.Size, p.CFrame, p.Color = name, size, CFrame.new(at), colour
    p.CastShadow = false
    p:SetAttribute("SourceModelId", lightModel)
    p.Parent = light
   end
  end
  lightPart("LightFloor", Vector3.new(halfWidth * 2, 0.04, span), Vector3.new(0, 1.055, zMid), dressing.LightFloorColor)
  local depth = dressing.LightDepth
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
    for _, normal in {-1, 1} do
     lightPart(wall.Name .. (if normal == 1 then "Right" else "Left"), Vector3.new(depth, wall.Size.Y, wall.Size.Z), wall.Position + Vector3.xAxis * normal * ((wall.Size.X + depth) / 2 - 0.01), dressing.LightWallColor)
    end
    lightPart(wall.Name .. "Top", Vector3.new(wall.Size.X + 2 * depth, depth, wall.Size.Z), wall.Position + Vector3.yAxis * ((wall.Size.Y + depth) / 2 - 0.01), dressing.LightWallColor)
   end
  end
 end
 -- Celestial Circles flat on the walkway, evenly spread along the zone, the drawing (local X-Y) turned to face
 -- up. Sized from the published part size, so a template without a saved size cannot change the scale.
 local circleModel = dressing and dressing.CircleModel
 if circleModel then
  local circles = Instance.new("Folder")
  circles.Name = "CelestialCircles"
  circles.Parent = group
  local size = dressing.CircleSize * (dressing.CircleDiameter / math.max(dressing.CircleSize.X, dressing.CircleSize.Y))
  for i = 1, dressing.CircleCount do
   local source = cloneModel(circleModel)
   local disc = source and onlyPart(source)
   if disc then
    disc.Name = "CelestialCircle" .. i
    disc.Size = size
    disc.CFrame = CFrame.new(0, 1.075 + dressing.CircleLift + size.Z / 2, zMid + span / 2 - (i - 0.5) * span / dressing.CircleCount) * CFrame.Angles(-math.pi / 2, 0, 0)
    disc.CastShadow = false
    disc:SetAttribute("SourceModelId", circleModel)
    disc.Parent = circles
   end
  end
 end
 -- Dimensional Rift: glitch skins on both faces and the top of every chase wall and over the walking floor (unrotated
 -- boxes: X across, Y up, Z along), each carrying the pixel and streak layers on its visible face; then Neon slices along
 -- the inner skins and on the floor, and colour-split panels high over the outer walkway, all placed from the seed.
 -- client/GlitchMotion scrolls and jitters them. Collision stays with the unchanged walls and floor underneath.
 if dressing and dressing.PixelTexture then
  local glitch = Instance.new("Folder")
  glitch.Name = "GlitchSkins"
  glitch.Parent = group
  local function box(parent, name, size, at, colour, source)
   local p = Instance.new("Part")
   p.Name, p.Size, p.CFrame, p.Color = name, size, CFrame.new(at), colour
   p.Material = Enum.Material.SmoothPlastic
   p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
   p.CastShadow = false
   p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
   p:SetAttribute("SourceModelId", source)
   p.Parent = parent
   return p
  end
  local function layer(p, face, texture, tile, tint, transparency, name)
   local t = Instance.new("Texture")
   t.Name, t.Texture, t.Face, t.Color3, t.Transparency = name, texture, face, tint, transparency
   t.StudsPerTileU, t.StudsPerTileV = tile, tile
   t.Parent = p
  end
  local function skin(p, face)
   layer(p, face, dressing.PixelTexture, dressing.PixelTile, dressing.PixelTint, dressing.PixelTransparency, "Pixels")
   layer(p, face, dressing.StreakTexture, dressing.StreakTile, dressing.StreakTint, dressing.StreakTransparency, "Streaks")
  end
  local floorPart = box(glitch, "GlitchFloor", Vector3.new(halfWidth * 2, 0.04, span), Vector3.new(0, 1.055, zMid), dressing.FloorColor, dressing.SkinSource)
  layer(floorPart, Enum.NormalId.Top, dressing.PixelTexture, dressing.FloorTile, dressing.FloorTint, dressing.FloorTransparency, "Pixels")
  layer(floorPart, Enum.NormalId.Top, dressing.StreakTexture, dressing.StreakTile, dressing.StreakTint, dressing.FloorStreakTransparency, "Streaks")
  local depth = dressing.SkinDepth
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then
    for _, normal in {-1, 1} do
     local face = box(glitch, wall.Name .. (if normal == 1 then "Right" else "Left"), Vector3.new(depth, wall.Size.Y, wall.Size.Z), wall.Position + Vector3.xAxis * normal * ((wall.Size.X + depth) / 2 - 0.01), dressing.SkinColor, dressing.SkinSource)
     skin(face, if normal == 1 then Enum.NormalId.Right else Enum.NormalId.Left)
    end
    local cap = box(glitch, wall.Name .. "Top", Vector3.new(wall.Size.X + 2 * depth, depth, wall.Size.Z), wall.Position + Vector3.yAxis * ((wall.Size.Y + depth) / 2 - 0.01), dressing.SkinColor, dressing.SkinSource)
    skin(cap, Enum.NormalId.Top)
   end
  end
  local rng = Random.new(dressing.Seed)
  local function between(range) return rng:NextNumber(range[1], range[2]) end
  local inner = halfWidth - depth
  local zHi = zMid + span / 2
  local slices = Instance.new("Folder")
  slices.Name = "GlitchSlices"
  slices.Parent = group
  -- Wall slices: thin Neon bars standing just proud of the inner skins, one per slot along the zone, alternating sides.
  for i = 1, dressing.WallSlices do
   local side = if i % 2 == 0 then 1 else -1
   local length, height = between(dressing.SliceLength), between(dressing.SliceHeight)
   local gap = between(dressing.SliceGap)
   local y = rng:NextNumber(dressing.SliceBottom + height / 2, dressing.SliceTop - height / 2)
   local slot = span / dressing.WallSlices
   -- Kept 0.05 inside the zone's ends, so no slice touches the next zone.
   local z = math.clamp(zHi - (i - rng:NextNumber(0.2, 0.8)) * slot, zHi - span + length / 2 + 0.05, zHi - length / 2 - 0.05)
   local p = box(slices, "WallSlice" .. i, Vector3.new(0.05, height, length), Vector3.new(side * (inner - gap - 0.025), y, z), dressing.SliceColors[(i - 1) % #dressing.SliceColors + 1], dressing.StreakSource)
   p.Material, p.Transparency = Enum.Material.Neon, dressing.SliceTransparency
  end
  -- Floor slices: flat Neon strips across the walkway just over the floor overlay, like tears in the floor.
  for i = 1, dressing.FloorSlices do
   local width, length = between(dressing.FloorSliceWidth), between(dressing.FloorSliceLength)
   local x = rng:NextNumber(-inner + width / 2, inner - width / 2)
   local z = zHi - (i - rng:NextNumber(0.2, 0.8)) * span / dressing.FloorSlices
   local p = box(slices, "FloorSlice" .. i, Vector3.new(width, 0.02, length), Vector3.new(x, 1.085, z), dressing.SliceColors[(i + 1) % #dressing.SliceColors + 1], dressing.StreakSource)
   p.Material, p.Transparency = Enum.Material.Neon, dressing.SliceTransparency
  end
  -- Colour-split panels: a pixel panel facing along the alley with a red and a cyan ghost to either side, alternating
  -- sides, the whole set (ghost offsets included) between PanelInner and PanelReach across and PanelBottom and PanelTop.
  local panels = Instance.new("Folder")
  panels.Name = "GlitchPanels"
  panels.Parent = group
  local size, split = dressing.PanelSize, dressing.PanelSplit
  for i = 1, dressing.PanelCount do
   local side = if i % 2 == 0 then 1 else -1
   local set = Instance.new("Model")
   set.Name = "GlitchPanel" .. i
   set.Parent = panels
   local x = rng:NextNumber(dressing.PanelInner + size.X / 2 + split, dressing.PanelReach - size.X / 2 - split)
   local y = rng:NextNumber(dressing.PanelBottom + size.Y / 2 + split, dressing.PanelTop - size.Y / 2 - split)
   local z = zHi - (i - 0.5) * span / dressing.PanelCount
   local base = box(set, "Panel", size, Vector3.new(side * x, y, z), dressing.SkinColor, dressing.SkinSource)
   base.Transparency = dressing.PanelTransparency
   for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do
    layer(base, face, dressing.PixelTexture, size.Y, dressing.PanelTint, 0, "Pixels")
   end
   -- The ghosts are invisible parts carrying only the pixel layer tinted red or cyan, so just the pixels split apart
   -- (no solid coloured sheet that could swing a large area from dark to bright as it shifts).
   for g, colour in dressing.GhostColors do
    local ghost = box(set, "Ghost" .. g, size, Vector3.new(side * x + (if g == 1 then -split else split), y, z + (if g == 1 then -0.06 else 0.06)), colour, dressing.StreakSource)
    ghost.Transparency = 1
    for _, face in {Enum.NormalId.Front, Enum.NormalId.Back} do
     layer(ghost, face, dressing.PixelTexture, size.Y, colour, dressing.GhostTransparency, "Pixels")
    end
   end
  end
 end
 -- Infinity Realm: Black Fade Wall Big's stacked slabs along both faces of each side's chase walls and its opaque slab
 -- as the floor overlay (unrotated boxes: X across, Y up, Z along), then Golden Of The Void copies high over the walkway.
 -- Collision stays with the unchanged walls and floor underneath.
 local fadeRecipe = dressing and dressing.FadeRecipe
 local slabs = fadeRecipe and data[fadeRecipe]
 if slabs then
  local fade = Instance.new("Folder")
  fade.Name = "FadeWalls"
  fade.Parent = group
  -- The source slabs' world-axis sizes (they are all turned alike), the stack's X extent and height, and its opaque end.
  local sizes, loX, hiX, tall, opaque = {}, math.huge, -math.huge, 0, slabs[1]
  for i, item in slabs do
   local c, s = item.cf, item.size
   sizes[i] = Vector3.new(
    math.abs(c[4]) * s[1] + math.abs(c[5]) * s[2] + math.abs(c[6]) * s[3],
    math.abs(c[7]) * s[1] + math.abs(c[8]) * s[2] + math.abs(c[9]) * s[3],
    math.abs(c[10]) * s[1] + math.abs(c[11]) * s[2] + math.abs(c[12]) * s[3])
   loX, hiX, tall = math.min(loX, c[1] - sizes[i].X / 2), math.max(hiX, c[1] + sizes[i].X / 2), math.max(tall, sizes[i].Y)
   if item.trans < opaque.trans then opaque = item end
  end
  local toward = if opaque.cf[1] > (loX + hiX) / 2 then 1 else -1
  local edge = if toward == 1 then hiX else loX
  for _, side in {-1, 1} do
   local zLo, zHi, wallX, thick, bottom, top = math.huge, -math.huge, nil, 0, math.huge, -math.huge
   for _, wall in zoneFolder:GetChildren() do
    if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") and math.sign(wall.Position.X) == side then
     zLo, zHi = math.min(zLo, wall.Position.Z - wall.Size.Z / 2), math.max(zHi, wall.Position.Z + wall.Size.Z / 2)
     wallX, thick = wall.Position.X, wall.Size.X
     bottom, top = math.min(bottom, wall.Position.Y - wall.Size.Y / 2), math.max(top, wall.Position.Y + wall.Size.Y / 2)
    end
   end
   if wallX then
    -- Scaled evenly: the stack's height becomes the walls', its depth shrinks by the same factor.
    local k = (top - bottom) / tall
    for _, normal in {-1, 1} do
     local face = wallX + normal * thick / 2
     for i, item in slabs do
      -- Distance from the stack's opaque end, so the opaque slab lies on the wall face and the fade runs away from it.
      local out = (edge - item.cf[1]) * toward * k
      local p = createPart(fade, item, CFrame.new(face + normal * (out - 0.01), (bottom + top) / 2, (zLo + zHi) / 2), Vector3.new(sizes[i].X * k, top - bottom, zHi - zLo))
      p.Name = ("Fade%s%d_%d"):format(if normal == -side then "In" else "Out", side, i)
      p.CastShadow = false
      p:SetAttribute("SourceModelId", fadeRecipe)
     end
    end
   end
  end
  local floorPart = createPart(fade, opaque, CFrame.new(0, 1.055, zMid), Vector3.new(halfWidth * 2, 0.04, span))
  floorPart.Name = "FadeFloor"
  floorPart.Reflectance = dressing.FloorReflectance or 0
  floorPart.CastShadow = false
  floorPart:SetAttribute("SourceModelId", fadeRecipe)
 end
 -- Golden Of The Void copies over the walkway. Its FileMesh parts draw at the mesh's own size x Scale, so the drawn
 -- bounds come from MeshSizes, not the part sizes; a part without a known mesh size counts at its own size.
 local voidModel = dressing and dressing.VoidModel
 if voidModel then
  local voids = Instance.new("Folder")
  voids.Name = "VoidCentrepieces"
  voids.Parent = group
  local function drawnBounds(model)
   local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
   for _, p in model:GetDescendants() do
    if p:IsA("BasePart") then
     local mesh = p:FindFirstChildOfClass("SpecialMesh")
     local native = mesh and mesh.MeshType == Enum.MeshType.FileMesh and dressing.MeshSizes[string.match(mesh.MeshId, "(%d+)$") or ""]
     local size = if native then native * mesh.Scale else p.Size
     local at = if mesh then p.CFrame * CFrame.new(mesh.Offset) else p.CFrame
     local h = size / 2
     for _, c in {Vector3.new(1, 1, 1), Vector3.new(1, 1, -1), Vector3.new(1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, -1, -1)} do
      local w = at:PointToWorldSpace(h * c)
      lo, hi = lo:Min(w), hi:Max(w)
     end
    end
   end
   return (lo + hi) / 2, hi - lo
  end
  for i, spec in dressing.Voids do
   local model = cloneModel(voidModel)
   if model then
    model.Name = "Void" .. i
    model.Parent = voids
    local _, raw = drawnBounds(model)
    model:ScaleTo(spec.Size / math.max(raw.X, raw.Y, raw.Z))
    local centre, size = drawnBounds(model)
    local target = Vector3.new(0, spec.Bottom + size.Y / 2, zMid + span / 2 - spec.At * span)
    model:PivotTo(CFrame.new(target - centre) * model:GetPivot())
    for _, p in model:GetDescendants() do
     if p:IsA("BasePart") then p.CastShadow = false end
    end
    -- The client turns each copy about the vertical through this point (Config.ZoneVoid).
    model:SetAttribute("SpinCentre", target)
    model:SetAttribute("DrawnSize", size)
   end
  end
 end
 -- Infinity Realm: Neon Dimension Skybox's six faces as a box around the walkway (Config.ZoneSkybox). The sides stand
 -- just inside the fade stacks' inner ends (so the faces, not the fade, are what a runner sees), the ceiling CeilingAbove
 -- over the wall top, the floor FloorLift over the zone floor (above the fade floor), the ends flush with the zone's
 -- start and end and open below DoorHeight. Each face is a thin black part with an unlit SurfaceGui on its inward
 -- side; the client sets the glow and fades the ceiling while the camera is above it (client/ZoneSkybox).
 local sky = Config.ZoneSkybox
 if sky and theme == sky.Theme then
  local box = Instance.new("Folder")
  box.Name = "SkyboxBox"
  box.Parent = group
  local inner, top = halfWidth, 0
  local fade = group:FindFirstChild("FadeWalls")
  for _, p in fade and fade:GetChildren() or {} do
   if string.match(p.Name, "^FadeIn") then inner = math.min(inner, math.abs(p.Position.X) - p.Size.X / 2) end
  end
  for _, wall in zoneFolder:GetChildren() do
   if wall:IsA("BasePart") and string.match(wall.Name, "^Wall%d+_%-?1$") then top = math.max(top, wall.Position.Y + wall.Size.Y / 2) end
  end
  local floor = zoneFolder:FindFirstChild("Floor") :: BasePart
  local hw = inner - sky.Inset
  local bottomY = floor.Position.Y + floor.Size.Y / 2 + sky.FloorLift
  local ceilY = top + sky.CeilingAbove
  local doorY = bottomY + sky.DoorHeight
  local zStart, zEnd, t = zMid + span / 2, zMid - span / 2, sky.Thickness
  local function face(name, image, size, at, inward)
   local p = Instance.new("Part")
   p.Name = name
   p.Size, p.CFrame = size, CFrame.new(at)
   p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
   -- Opaque black, so depth hides the see-through fade slabs and the gold rays behind a face (an invisible part
   -- leaves its SurfaceGui to the transparent pass, where they drew over it from some angles).
   p.Color, p.Material = Color3.new(0, 0, 0), Enum.Material.SmoothPlastic
   p:SetAttribute("SourceModelId", sky.Source)
   local gui = Instance.new("SurfaceGui")
   gui.Name = "SkyFace"
   gui.Face = inward
   gui.LightInfluence = 0
   gui.Brightness = sky.Glow[#sky.Glow]
   gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
   gui.PixelsPerStud = sky.PixelsPerStud
   gui.ClipsDescendants = true
   local img = Instance.new("ImageLabel")
   img.Name = "Image"
   img.BackgroundTransparency = 1
   img.Size = UDim2.fromScale(1, 1)
   img.Image = image
   img.ScaleType = Enum.ScaleType.Tile
   img.TileSize = UDim2.fromOffset(sky.TileSize * gui.PixelsPerStud, sky.TileSize * gui.PixelsPerStud)
   img.Parent = gui
   gui.Parent = p
   p.Parent = box
   return p
  end
  local h = ceilY - bottomY
  face("SkyLf", sky.Lf, Vector3.new(t, h, span), Vector3.new(-hw - t / 2, bottomY + h / 2, zMid), Enum.NormalId.Right)
  face("SkyRt", sky.Rt, Vector3.new(t, h, span), Vector3.new(hw + t / 2, bottomY + h / 2, zMid), Enum.NormalId.Left)
  face("SkyUp", sky.Up, Vector3.new(hw * 2, t, span), Vector3.new(0, ceilY + t / 2, zMid), Enum.NormalId.Bottom)
  face("SkyDn", sky.Dn, Vector3.new(hw * 2, t, span), Vector3.new(0, bottomY - t / 2, zMid), Enum.NormalId.Top)
  -- The ends: only the band above the doorway, outside the zone by their thickness so their faces lie on its ends.
  face("SkyBk", sky.Bk, Vector3.new(hw * 2, ceilY - doorY, t), Vector3.new(0, (doorY + ceilY) / 2, zStart + t / 2), Enum.NormalId.Front)
  face("SkyFt", sky.Ft, Vector3.new(hw * 2, ceilY - doorY, t), Vector3.new(0, (doorY + ceilY) / 2, zEnd - t / 2), Enum.NormalId.Back)
  box:SetAttribute("CeilingY", ceilY)
  box:SetAttribute("HalfWidth", hw)
 end
 -- Palms outside the walls and in front of the gate, their nearest point Inner studs from the centre, standing
 -- on the ground. A Variant keeps one tree of a multi-tree pack. A palm beside the zone stays within its length
 -- (clear of the gate and the next zone); one in front of the gate stays PalmFrontClear studs past it, off the
 -- safe line.
 local zHi, zLo = zMid + span / 2, zMid - span / 2
 for index, spec in dressing and dressing.Palms or {} do
  local model = cloneModel(spec.Id)
  local keep = model and spec.Variant and model:FindFirstChild(spec.Variant, true)
  if keep then
   for _, tree in keep.Parent:GetChildren() do
    if tree ~= keep then tree:Destroy() end
   end
  end
  if model and (keep or not spec.Variant) then
   model.Name = "Palm_" .. spec.Id .. "_" .. index
   model.Parent = group
   local _, raw = visibleBounds(model)
   model:ScaleTo(spec.Height / raw.Y)
   model:PivotTo(CFrame.Angles(0, math.rad(spec.Yaw), 0) * model:GetPivot())
   local centre, size = visibleBounds(model)
   local z = zHi - spec.At
   if spec.At >= 0 then
    z = math.clamp(z, zLo + size.Z / 2, math.max(zLo + size.Z / 2, zHi - size.Z / 2))
   else
    z = math.max(z, zHi + dressing.PalmFrontClear + size.Z / 2)
   end
   -- A tree with splayed roots sinks part of its height so the roots are under the ground.
   local sink = (spec.Variant and dressing.PalmRootSink and dressing.PalmRootSink[spec.Variant] or 0) * size.Y
   local target = Vector3.new(spec.Side * (spec.Inner + size.X / 2), 0.8 - sink + size.Y / 2, z)
   model:PivotTo(CFrame.new(target - centre) * model:GetPivot())
  elseif model then
   warn("ZoneAssetParts: missing palm " .. spec.Id .. " " .. tostring(spec.Variant))
  end
 end
 -- The palms replace the zone's placeholder blob trees.
 if dressing and dressing.ReplacesScenery then
  local scenery = zoneFolder:FindFirstChild("Scenery")
  if scenery then scenery:ClearAllChildren() end
 end
 local placements = table.clone(dressing and dressing.Standing or {})
 for _, scatter in dressing and dressing.Scatter or {} do
  -- Seeded, so every server builds the same layout: one copy per slice along the zone, anywhere across it.
  -- Copies stay half their size clear of the zone's ends and the walls.
  local rng = Random.new(scatter.Seed)
  local margin = scatter.Size / 2 / span
  for i = 1, scatter.Count do
   local x = rng:NextNumber(-halfWidth + scatter.Size / 2, halfWidth - scatter.Size / 2)
   local at = margin + (1 - 2 * margin) * (i - rng:NextNumber(0.2, 0.8)) / scatter.Count
   table.insert(placements, {Id = scatter.Id, Size = scatter.Size, Side = 1, Gap = x - halfWidth, At = at, Yaw = rng:NextNumber(0, 360), WalkThrough = true})
  end
 end
 for index, spec in placements do
  local model = cloneModel(spec.Id)
  if model then
   model.Name = "Standing_" .. spec.Id .. "_" .. tostring(index)
   if spec.WalkThrough then model:SetAttribute("WalkThrough", true) end
   if spec.Overhang then model:SetAttribute("Overhang", true) end
   model.Parent = group
   local _, raw = visibleBounds(model)
   model:ScaleTo(spec.Size / math.max(raw.X, raw.Y, raw.Z))
   model:PivotTo(CFrame.Angles(0, math.rad(spec.Yaw), 0) * model:GetPivot())
   local center, size = visibleBounds(model)
   if spec.Height and size.Y > spec.Height then
    -- Squash toward the bottom; these parts are only turned about Y, so their local Y is world Y.
    local k, bottom = spec.Height / size.Y, center.Y - size.Y / 2
    for _, p in model:GetDescendants() do
     if p:IsA("BasePart") then
      local at = p.Position
      p.Size = Vector3.new(p.Size.X, p.Size.Y * k, p.Size.Z)
      p.Position = Vector3.new(at.X, bottom + (at.Y - bottom) * k, at.Z)
     end
    end
    center, size = visibleBounds(model)
   end
   -- Just above the 1.055-stud floor overlay, so patches on the chase floor never sink into it.
   local target = Vector3.new(spec.Side * (halfWidth + spec.Gap), 1.08 + size.Y / 2, zMid + span / 2 - spec.At * span)
   model:PivotTo(CFrame.new(target - center) * model:GetPivot())
  end
 end
 local full = fullModels[theme]
 if full then placeModel(group, full, halfWidth, zMid) end
 local ids = assetIds[theme] or {}
 for index, id in ids do
  local items = data[id]
  local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
  for _, item in items do
   local pos = Vector3.new(item.cf[1], item.cf[2], item.cf[3])
   local sz = Vector3.new(item.size[1], item.size[2], item.size[3])
   lo = lo:Min(pos - sz / 2)
   hi = hi:Max(pos + sz / 2)
  end
  local center = (lo + hi) / 2
  local ext = hi - lo
  local scale = math.min(1, 12 / math.max(ext.X, ext.Y, ext.Z))
  local grounded = id == "16069327423" or id == "16164235601" or id == "15353654638"
  for _, side in {-1, 1} do
   local model = Instance.new("Model")
   model.Name = "Asset_" .. id .. "_" .. tostring(side)
   model:SetAttribute("SourceModelId", id)
   model.Parent = group
   local target = Vector3.new(side * (halfWidth + 18), if grounded then 1 + ext.Y * scale / 2 else 23, zMid + (index - (#ids + 1) / 2) * math.min(15, span / (#ids + 1)))
   for _, item in items do
    local original = CFrame.new(table.unpack(item.cf))
    local offset = (original.Position - center) * scale
    local size = Vector3.new(item.size[1], item.size[2], item.size[3]) * scale
    createPart(model, item, CFrame.new(target + offset) * original.Rotation, size)
   end
  end
 end
end
return ZoneAssetParts
