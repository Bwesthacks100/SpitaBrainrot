--!strict
-- The Infinity Realm's own sky (Config.ZoneSky): while this player's character or camera is in the zone, the Neon
-- Dimension Sky replaces the normal Sky in Lighting, and the normal one comes back on leaving. Roblox draws one Sky
-- per client, so the swap is local: other players and other zones keep the normal sky. A Sky cannot fade, so the cut
-- happens at the bottom of a short brightness dip (an own ColorCorrectionEffect); reduced motion cuts instantly. The
-- terrain's clouds hide while the zone's sky is up.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local S = Config.ZoneSky
local ZoneSky = {}
-- The zone's walkway along Z, from the zone's attributes (set by ZoneSky.start).
local zHi, zLo = math.huge, -math.huge
-- True while one of the points is in the zone. Already inside, a point keeps it inside up to Margin studs past the edge.
function ZoneSky.inside(points: { Vector3 }, already: boolean): boolean
	local m = if already then S.Margin else 0
	for _, p in points do
		if p.Z <= zHi + m and p.Z >= zLo - m and math.abs(p.X) <= S.HalfWidth + m then return true end
	end
	return false
end
local neon: Sky? = nil
local saved: Sky? = nil
local fade: ColorCorrectionEffect? = nil
local shown = false
-- Puts the zone's Sky in Lighting (the normal one aside), or the normal one back.
local function swap(on: boolean)
	local sky = neon :: Sky
	if on == shown then return end
	shown = on
	if on then
		saved = nil
		for _, other in Lighting:GetChildren() do
			if other:IsA("Sky") and other ~= sky then
				saved = other
				other.Parent = nil
			end
		end
		sky.Parent = Lighting
	else
		sky.Parent = nil
		if saved then saved.Parent = Lighting end
		saved = nil
	end
	-- The clouds draw in front of any sky; hidden only while the zone's sky is up.
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then clouds.Enabled = not on end
end
-- For the spec: whether the zone's sky is up, the Sky the client holds aside, and the fade's state.
function ZoneSky.state(): { shown: boolean, saved: Sky?, sky: Sky?, fading: boolean }
	return { shown = shown, saved = saved, sky = neon, fading = fade ~= nil and fade.Enabled }
end
local started = false
function ZoneSky.start()
	if started then return end
	started = true
	local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
	local zone
	for _, z in zones:GetChildren() do
		if z:GetAttribute("Theme") == S.Theme then zone = z end
	end
	if not zone then
		warn("ZoneSky: missing zone " .. S.Theme)
		return
	end
	zHi, zLo = Config.World.SafeLineZ - zone:GetAttribute("LocalLo"), Config.World.SafeLineZ - zone:GetAttribute("LocalHi")
	local sky = Instance.new("Sky")
	sky.Name = "ZoneSky"
	for _, face in { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" } do
		(sky :: any)[face] = S[face]
	end
	sky.StarCount = S.StarCount
	sky.CelestialBodiesShown = S.CelestialBodiesShown
	sky:SetAttribute("SourceModelId", S.Source)
	neon = sky
	-- Loaded ahead, so the first swap shows the faces at once.
	task.spawn(function() ContentProvider:PreloadAsync({ sky }) end)
	local dip = Instance.new("ColorCorrectionEffect")
	dip.Name = "ZoneSkyFade"
	dip.Enabled = false
	dip.Parent = Lighting
	fade = dip
	local want, pending = false, 0
	-- 0 idle, 1 dimming toward the cut, 2 brightening after it.
	local phase, t = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		pending += dt
		if pending >= 1 / S.CheckHz then
			pending = 0
			local points = { workspace.CurrentCamera.CFrame.Position }
			local char = Players.LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then table.insert(points, root.Position) end
			want = ZoneSky.inside(points, shown)
		end
		if ClientState.reducedMotion then
			phase, dip.Enabled, dip.Brightness = 0, false, 0
			swap(want)
			return
		end
		if phase == 0 then
			if want == shown then return end
			phase, t, dip.Enabled = 1, 0, true
		end
		t += dt
		if phase == 1 then
			dip.Brightness = S.FadeBrightness * math.min(t / S.FadeOut, 1)
			if t >= S.FadeOut then
				swap(want)
				phase, t = 2, 0
			end
		else
			dip.Brightness = S.FadeBrightness * math.max(1 - t / S.FadeIn, 0)
			if t >= S.FadeIn then
				phase, dip.Enabled, dip.Brightness = 0, false, 0
			end
		end
	end)
end
return ZoneSky
