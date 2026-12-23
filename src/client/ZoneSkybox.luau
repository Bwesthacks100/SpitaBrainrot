--!strict
-- The Infinity Realm's skybox box (Config.ZoneSkybox; built on the server by ZoneAssetParts), on this client only.
-- The faces glow at Glow[graphics]. Each face is an opaque black part whose SurfaceGui draws only on its inward side, so
-- seen from behind it is a black panel: whenever this player's camera is behind a face (above the ceiling, in the gap
-- between a side and its chase wall or beyond it, outside an end) that face is hidden locally. The ceiling fades out
-- over FadeTime (at once under reduced motion or graphics 1) and back in when the camera comes down; the sides and ends,
-- which the camera only gets behind when it is right at them, switch at once. Nothing here replicates, and the real
-- sky is never touched.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local S = Config.ZoneSkybox
local ZoneSkybox = {}
-- The box's inner planes (set by ZoneSkybox.start): ceiling height, half width, start and end along Z.
local ceilY, halfWidth, zHi, zLo = math.huge, math.huge, math.huge, -math.huge
-- How far a point is behind a face's plane (positive outside the box), by face name; the floor is never behind.
local function outside(name: string, at: Vector3): number
	if name == "SkyUp" then return at.Y - ceilY end
	if name == "SkyLf" then return -at.X - halfWidth end
	if name == "SkyRt" then return at.X - halfWidth end
	if name == "SkyBk" then return at.Z - zHi end
	if name == "SkyFt" then return zLo - at.Z end
	return -math.huge
end
-- True while the camera is behind the face. Once behind, it stays behind until Margin back inside, so a camera on the
-- plane never flickers.
function ZoneSkybox.behind(name: string, at: Vector3, already: boolean): boolean
	return outside(name, at) > (if already then -S.Margin else 0)
end
local box: Folder? = nil
local fade = 0 -- the ceiling: 0 shown, 1 faded out
local hidden: { [string]: boolean } = {}
-- For the spec: the ceiling's fade, which faces are hidden, and the box.
function ZoneSkybox.state(): { fade: number, hidden: { [string]: boolean }, box: Folder? }
	return { fade = fade, hidden = table.clone(hidden), box = box }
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
	ceilY, halfWidth = found:GetAttribute("CeilingY"), found:GetAttribute("HalfWidth")
	local floor = zone:WaitForChild("Floor") :: BasePart
	zHi, zLo = floor.Position.Z + floor.Size.Z / 2, floor.Position.Z - floor.Size.Z / 2
	local parts: { [string]: BasePart } = {}
	local guis = {}
	for _, name in { "SkyUp", "SkyDn", "SkyLf", "SkyRt", "SkyFt", "SkyBk" } do
		local p = found:WaitForChild(name) :: BasePart
		parts[name] = p
		hidden[name] = false
		table.insert(guis, p:WaitForChild("SkyFace") :: SurfaceGui)
	end
	local glow = -1
	RunService.RenderStepped:Connect(function(dt)
		local g = S.Glow[ClientState.graphics] or S.Glow[#S.Glow]
		if g ~= glow then
			glow = g
			for _, gui in guis do gui.Brightness = g end
		end
		local at = workspace.CurrentCamera.CFrame.Position
		for name, p in parts do
			local now = ZoneSkybox.behind(name, at, hidden[name])
			hidden[name] = now
			if name ~= "SkyUp" then
				p.LocalTransparencyModifier = if now then 1 else 0
			end
		end
		local want = if hidden.SkyUp then 1 else 0
		if fade == want then return end
		if ClientState.reducedMotion or ClientState.graphics < 2 then
			fade = want
		else
			local step = dt / S.FadeTime
			fade = if want > fade then math.min(fade + step, 1) else math.max(fade - step, 0)
		end
		parts.SkyUp.LocalTransparencyModifier = fade
	end)
end
return ZoneSkybox
