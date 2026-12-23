--!strict
-- The Infinity Realm's skybox box (Config.ZoneSkybox; built on the server by ZoneAssetParts), on this client only:
-- the faces glow at Glow[graphics], and while this player's camera is higher than the ceiling (where the ceiling is a
-- black lid, its SurfaceGui drawn only underneath) the ceiling fades out, at once under reduced motion or graphics 1,
-- and comes back when the camera drops below it again. Nothing here replicates, and the real sky is never touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local S = Config.ZoneSkybox
local ZoneSkybox = {}
-- The ceiling's height (set by ZoneSkybox.start).
local ceilY = math.huge
-- True while the camera is higher than the ceiling. Once above, it stays above down to Margin under the ceiling, so a
-- camera at the ceiling's height never flickers. Anywhere: from beside the zone a camera that high also looks down on it.
function ZoneSkybox.above(at: Vector3, already: boolean): boolean
	return at.Y > ceilY - (if already then S.Margin else 0)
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
	ceilY = found:GetAttribute("CeilingY")
	local guis = {}
	for _, p in found:GetChildren() do
		local gui = p:WaitForChild("SkyFace") :: SurfaceGui
		guis[p.Name] = gui
	end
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
		ceiling.LocalTransparencyModifier = fade
	end)
end
return ZoneSkybox
