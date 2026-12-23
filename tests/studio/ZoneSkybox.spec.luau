--!strict
-- Live client: the Infinity Realm's skybox box (client/ZoneSkybox, Config.ZoneSkybox). The real sky never changes,
-- in this zone or any other: Lighting keeps the same Sky with the same faces and nothing is added, and the clouds stay.
-- The faces glow at Glow[graphics]. While the camera is higher than the ceiling the ceiling fades out locally (over
-- FadeTime, at once under reduced motion or graphics 1) and comes back below it; a side or an end the camera is behind
-- hides at once; the margin keeps them from flickering.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local ZoneSkybox = require(client.ZoneSkybox)
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local Config = require(game.ReplicatedStorage.Shared.Config)
local S = Config.ZoneSkybox
local old = table.clone(state.settings)
local cam = workspace.CurrentCamera
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local prior, priorType = root.CFrame, cam.CameraType
local box = ZoneSkybox.state().box
assert(box and box.Parent and box.Parent.Parent:GetAttribute("Theme") == "Infinity Realm", "the client found the box")
local ceiling = box:FindFirstChild("SkyUp") :: BasePart
local ceilY = box:GetAttribute("CeilingY") :: number
local hw = box:GetAttribute("HalfWidth") :: number
local floor = box.Parent.Parent:FindFirstChild("Floor") :: BasePart
local mid = floor.Position.Z
local function frames(n: number)
	for _ = 1, n do RunService.RenderStepped:Wait() end
end
-- The real sky: one Sky in Lighting, its faces, the Lighting children and the clouds, recorded before any move.
local function snapshot(): string
	local parts = {}
	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") then
			table.insert(parts, ("Sky %s %s %s %s %s %s %s %d %s"):format(c.Name, c.SkyboxBk, c.SkyboxDn, c.SkyboxFt, c.SkyboxLf, c.SkyboxRt, c.SkyboxUp, c.StarCount, tostring(c.CelestialBodiesShown)))
		elseif not c:IsA("ColorCorrectionEffect") or c.Name ~= "SpitWorldEvent" then
			-- A world event's colour correction comes and goes on its own schedule; everything else must stay.
			table.insert(parts, c.ClassName .. " " .. c.Name)
		end
	end
	table.sort(parts)
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	table.insert(parts, "Clouds " .. tostring(clouds and clouds.Enabled))
	return table.concat(parts, "\n")
end
local skies = {}
for _, c in Lighting:GetChildren() do
	if c:IsA("Sky") then table.insert(skies, c) end
end
assert(#skies == 1, "one normal Sky")
local normal, before = skies[1], snapshot()
local graded = table.clone(old)
graded.reducedCameraMotion, graded.graphics = false, 3
settings.apply(graded)
-- Character and camera in every zone (the Infinity Realm included, also with the camera above the ceiling) and past
-- the alley's end: the real sky stays exactly as it was.
cam.CameraType = Enum.CameraType.Scriptable
for _, zone in workspace.Alley.Zones:GetChildren() do
	local f = zone:FindFirstChild("Floor") :: BasePart?
	if f then
		root.CFrame = CFrame.new(0, 4, f.Position.Z)
		for _, y in { 8, ceilY + 20 } do
			cam.CFrame = CFrame.lookAt(Vector3.new(0, y, f.Position.Z + 12), Vector3.new(0, 3, f.Position.Z))
			frames(4)
			assert(snapshot() == before and normal.Parent == Lighting, zone.Name .. ": the real sky changed")
		end
	end
end
assert(not Lighting:FindFirstChild("ZoneSky") and not Lighting:FindFirstChild("ZoneSkyFade"), "no leftover sky swap")
-- Glow follows graphics.
for level = 1, 3 do
	graded.graphics = level
	settings.apply(graded)
	frames(2)
	for _, face in box:GetChildren() do
		local gui = face:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
		assert(math.abs(gui.Brightness - S.Glow[level]) < 1e-4, face.Name .. " glow at graphics " .. level)
	end
end
-- The behind rule: higher than the ceiling counts; once above, the margin holds it. Sides and ends by their planes.
local up = function(at: Vector3, already: boolean) return ZoneSkybox.behind("SkyUp", at, already) end
assert(not up(Vector3.new(0, ceilY - 0.5, mid), false) and up(Vector3.new(0, ceilY + 0.5, mid), false), "above means higher than the ceiling")
assert(up(Vector3.new(0, ceilY - S.Margin + 0.2, mid), true) and not up(Vector3.new(0, ceilY - S.Margin + 0.2, mid), false), "the margin holds only once above")
assert(up(Vector3.new(40, ceilY + 5, mid + 30), false), "a camera that high beside the zone looks down on it too")
local gap = Vector3.new(hw + 0.5, 6, mid)
assert(ZoneSkybox.behind("SkyRt", gap, false) and not ZoneSkybox.behind("SkyLf", gap, false) and not ZoneSkybox.behind("SkyUp", gap, false), "in the east gap only the east side is behind")
assert(ZoneSkybox.behind("SkyLf", Vector3.new(-hw - 0.5, 6, mid), false) and not ZoneSkybox.behind("SkyLf", Vector3.new(-hw + 0.5, 6, mid), false), "the west side by its plane")
local zHi, zLo = mid + floor.Size.Z / 2, mid - floor.Size.Z / 2
assert(ZoneSkybox.behind("SkyBk", Vector3.new(0, 6, zHi + 3), false) and not ZoneSkybox.behind("SkyFt", Vector3.new(0, 6, zHi + 3), false), "outside the start only the start band is behind")
assert(ZoneSkybox.behind("SkyFt", Vector3.new(0, 6, zLo - 3), false) and not ZoneSkybox.behind("SkyBk", Vector3.new(0, 6, mid), false), "the far end by its plane")
assert(not ZoneSkybox.behind("SkyDn", Vector3.new(0, 300, mid), false), "the floor is never behind")
-- Live: the camera in the east gap hides the east side at once, and only it; back in the walkway it is back.
graded.graphics = 3
settings.apply(graded)
cam.CFrame = CFrame.lookAt(gap, gap + Vector3.new(0, 0, -10))
frames(2)
local faces = ZoneSkybox.state().hidden
assert(faces.SkyRt and not faces.SkyLf and not faces.SkyFt and not faces.SkyBk, "the camera in the gap hides the side behind it")
assert((box:FindFirstChild("SkyRt") :: BasePart).LocalTransparencyModifier == 1 and (box:FindFirstChild("SkyLf") :: BasePart).LocalTransparencyModifier == 0, "at once, locally")
cam.CFrame = CFrame.lookAt(Vector3.new(0, 6, mid), Vector3.new(0, 6, mid - 10))
frames(2)
assert(not ZoneSkybox.state().hidden.SkyRt and (box:FindFirstChild("SkyRt") :: BasePart).LocalTransparencyModifier == 0, "back in the walkway the side shows")
-- Graphics 3, motion on: a smooth fade out over about FadeTime, then back in below the ceiling.
graded.graphics = 3
settings.apply(graded)
root.CFrame = CFrame.new(0, 4, mid)
cam.CFrame = CFrame.lookAt(Vector3.new(0, 8, mid + 12), Vector3.new(0, 3, mid))
task.wait(S.FadeTime + 0.15) -- the zone tour above ended with the camera over the ceiling
assert(ZoneSkybox.state().fade == 0 and ceiling.LocalTransparencyModifier == 0, "below the ceiling it shows")
cam.CFrame = CFrame.lookAt(Vector3.new(0, ceilY + 25, mid + 20), Vector3.new(0, 3, mid))
frames(2)
local partway = ZoneSkybox.state().fade
assert(ZoneSkybox.state().hidden.SkyUp and partway > 0 and partway < 1, "the ceiling fades, not cuts: " .. partway)
task.wait(S.FadeTime + 0.15)
assert(ZoneSkybox.state().fade == 1 and ceiling.LocalTransparencyModifier == 1, "above the ceiling it is gone")
assert(ceiling.Transparency == 0, "the fade is local (the server's part is unchanged)")
cam.CFrame = CFrame.lookAt(Vector3.new(0, ceilY - S.Margin + 0.3, mid + 12), Vector3.new(0, 3, mid))
frames(3)
assert(ZoneSkybox.state().fade == 1, "inside the margin it stays faded")
cam.CFrame = CFrame.lookAt(Vector3.new(0, 9, mid + 12), Vector3.new(0, 3, mid))
task.wait(S.FadeTime + 0.15)
assert(ZoneSkybox.state().fade == 0 and ceiling.LocalTransparencyModifier == 0, "below again it is back")
-- Reduced motion, then graphics 1: the change is instant both ways.
for _, mode in { "reduced", "graphics1" } do
	graded.reducedCameraMotion, graded.graphics = mode == "reduced", if mode == "graphics1" then 1 else 3
	settings.apply(graded)
	-- Two frames: the spec may resume before ZoneSkybox's handler in the first; a smooth fade would be near 0.1 by then.
	cam.CFrame = CFrame.lookAt(Vector3.new(0, ceilY + 25, mid + 20), Vector3.new(0, 3, mid))
	frames(2)
	assert(ZoneSkybox.state().fade == 1 and ceiling.LocalTransparencyModifier == 1, mode .. ": instant fade out")
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 9, mid + 12), Vector3.new(0, 3, mid))
	frames(2)
	assert(ZoneSkybox.state().fade == 0 and ceiling.LocalTransparencyModifier == 0, mode .. ": instant fade in")
end
settings.apply(old)
root.CFrame = prior
cam.CameraType = priorType
frames(2)
assert(snapshot() == before, "the real sky is as it was")
print("ZoneSkybox box PASS")
