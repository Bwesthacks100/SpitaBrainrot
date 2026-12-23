--!strict
-- The Infinity Realm's skybox box (Config.ZoneSkybox; built on the server by ZoneAssetParts), on this client only:
-- the faces glow at Glow[graphics], and while this player's camera is above the ceiling over the zone the ceiling fades
-- out (at once under reduced motion or graphics 1) and comes back when the camera drops below it again. Nothing here
-- replicates, and the real sky is never touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local S = Config.ZoneSkybox
local ZoneSkybox = {}
-- The ceiling's height, the box's half width and its ends along Z (set by ZoneSkybox.start).
local ceilY, halfWidth, zHi, zLo = math.huge, 0, -math.huge, math.huge
-- True while the camera is above the ceiling over the box. Once above, it stays above down to Margin under the ceiling.
function ZoneSkybox.above(at: Vector3, already: boolean): boolean
	local m = if already then S.Margin else 0
	return at.Y > ceilY - m and math.abs(at.X) <= halfWidth + m and at.Z <= zHi + m and at.Z >= zLo - m
end
local box: Folder? = nil
local fade = 0 -- 0 the ceiling shown, 1 faded out
local up = false
-- For the spec: whether the camera counts as above, how far the ceiling has faded and the box.
function ZoneSkybox.state(): { above: boolean, fade: number, box: Folder? }
	return { above = up, fade = fade, box = box }
end
local started = false
function ZoneSkybox.start()
	if started then return end
	started = true
	local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
	local zone
	for _, z in zones:GetChildren() do
		if z:GetAttribute("Theme") == S.Theme then zone = z end
	end
	local found = zone and zone:WaitForChild("ImportedStaticVisuals"):WaitForChild("SkyboxBox", 30)
	if not found then
		warn("ZoneSkybox: missing box in " .. S.Theme)
		return
	end
	box = found
	local ceiling = found:WaitForChild("SkyUp") :: BasePart
	ceilY, halfWidth = found:GetAttribute("CeilingY"), found:GetAttribute("HalfWidth")
	local floor = zone:WaitForChild("Floor") :: BasePart
	zHi, zLo = floor.Position.Z + floor.Size.Z / 2, floor.Position.Z - floor.Size.Z / 2
	local guis = {}
	for _, p in found:GetChildren() do
		local gui = p:WaitForChild("SkyFace") :: SurfaceGui
		guis[p.Name] = gui
	end
	local image = (ceiling:WaitForChild("SkyFace") :: SurfaceGui):WaitForChild("Image") :: ImageLabel
	local glow = -1
	RunService.RenderStepped:Connect(function(dt)
		local g = S.Glow[ClientState.graphics] or S.Glow[#S.Glow]
		if g ~= glow then
			glow = g
			for _, gui in guis do gui.Brightness = g end
		end
		up = ZoneSkybox.above(workspace.CurrentCamera.CFrame.Position, up)
		local want = if up then 1 else 0
		if fade == want then return end
		if ClientState.reducedMotion or ClientState.graphics < 2 then
			fade = want
		else
			local step = dt / S.FadeTime
			fade = if want > fade then math.min(fade + step, 1) else math.max(fade - step, 0)
		end
		image.ImageTransparency = fade
		guis.SkyUp.Enabled = fade < 1
	end)
end
return ZoneSkybox
