--!strict
-- Live client: the Infinity Realm's sky (client/ZoneSky, Config.ZoneSky). In the zone (character or camera) the Neon
-- Dimension Sky is the only Sky in Lighting and the normal one waits aside; the cut happens at the bottom of the
-- brightness dip, which ends at zero; out of the zone, in every other zone, the normal Sky is back (the same instance,
-- faces unchanged); reduced motion swaps at once with no dip; the terrain clouds hide only while the zone's sky is up.
-- The server half (other players' skies) is checked on the server while this client is in the zone: its Lighting keeps
-- only the normal Sky.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local ZoneSky = require(client.ZoneSky)
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local Config = require(game.ReplicatedStorage.Shared.Config)
local S = Config.ZoneSky
local old = table.clone(state.settings)
local changed = table.clone(old)
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local prior = root.CFrame
local cam = workspace.CurrentCamera
local camType = cam.CameraType
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
local faces = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local function skies(): { Sky }
	local list = {}
	for _, c in Lighting:GetChildren() do
		if c:IsA("Sky") then table.insert(list, c) end
	end
	return list
end
local zones = {}
local inf
for _, z in workspace.Alley.Zones:GetChildren() do
	if z:IsA("Folder") then
		local lo, hi = z:GetAttribute("LocalLo"), z:GetAttribute("LocalHi")
		local entry = { theme = z:GetAttribute("Theme"), hi = Config.World.SafeLineZ - lo, lo = Config.World.SafeLineZ - hi }
		table.insert(zones, entry)
		if entry.theme == S.Theme then inf = entry end
	end
end
assert(#zones == 12 and inf, "twelve zones, one Infinity Realm")
local mid = (inf.hi + inf.lo) / 2
-- The rule itself: either point in the zone's length and within HalfWidth of the centre; Margin only once inside.
assert(ZoneSky.inside({ Vector3.new(0, 4, mid) }, false), "the middle is in the zone")
assert(not ZoneSky.inside({ Vector3.new(0, 4, inf.hi + 1) }, false) and ZoneSky.inside({ Vector3.new(0, 4, inf.hi + 1) }, true), "the margin holds only once inside")
assert(not ZoneSky.inside({ Vector3.new(0, 4, inf.hi + S.Margin + 0.5) }, true) and not ZoneSky.inside({ Vector3.new(0, 4, inf.lo - S.Margin - 0.5) }, true), "past the margin is out")
assert(ZoneSky.inside({ Vector3.new(0, 4, inf.hi + 30), Vector3.new(0, 12, inf.hi - 5) }, false), "the camera alone counts")
assert(not ZoneSky.inside({ Vector3.new(S.HalfWidth + 1, 4, mid) }, false), "far beside the zone is not in it")
cam.CameraType = Enum.CameraType.Scriptable
-- Character at z, camera behind it (toward home) unless told where.
local function at(z: number, camZ: number?)
	root.CFrame = CFrame.new(0, 4, z)
	local c = camZ or z + 10
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 12, c), Vector3.new(0, 4, c - 30))
end
local function normalShown(normal: Sky, faceIds: { string }, where: string)
	local list = skies()
	assert(#list == 1 and list[1] == normal, where .. ": the normal Sky is the only Sky")
	for i, f in faces do assert((normal :: any)[f] == faceIds[i], where .. ": " .. f .. " unchanged") end
	assert(not ZoneSky.state().shown and ZoneSky.state().saved == nil, where .. ": nothing held aside")
	assert(not clouds or clouds.Enabled, where .. ": clouds back")
end
local ok, err = pcall(function()
	changed.reducedCameraMotion = false
	settings.apply(changed)
	at(inf.hi + 60)
	task.wait(1.2)
	local start = skies()
	assert(#start == 1 and start[1].Name ~= "ZoneSky", "one normal Sky to begin with")
	local normal = start[1]
	local normalFaces = {}
	for _, f in faces do table.insert(normalFaces, (normal :: any)[f]) end
	-- Walking in: frame by frame, the dip, the cut at its bottom, back to zero.
	local frames = {}
	local conn = RunService.RenderStepped:Connect(function()
		local fade = Lighting:FindFirstChild("ZoneSkyFade") :: ColorCorrectionEffect
		local list = skies()
		table.insert(frames, { b = if fade.Enabled then fade.Brightness else 0, sky = list[1] and list[1].Name or "", n = #list })
	end)
	at(mid)
	task.wait(1.2)
	conn:Disconnect()
	local cut, lowest = nil, 0
	for i, f in frames do
		assert(f.n == 1, "never two skies at once")
		lowest = math.min(lowest, f.b)
		if not cut and f.sky == "ZoneSky" then cut = i end
	end
	assert(cut and frames[cut].b <= S.FadeBrightness * 0.85, "the cut happens deep in the dip (" .. tostring(cut and frames[cut].b) .. ")")
	assert(lowest >= S.FadeBrightness - 1e-3 and frames[#frames].b == 0, "the dip stays within FadeBrightness and ends at zero")
	local list = skies()
	assert(#list == 1 and list[1].Name == "ZoneSky" and list[1]:GetAttribute("SourceModelId") == S.Source, "in the zone the zone's Sky is up")
	for _, f in faces do assert((list[1] :: any)[f] == (S :: any)[f], f .. " is Neon Dimension's") end
	assert(ZoneSky.state().saved == normal and normal.Parent == nil, "the normal Sky waits aside")
	assert(not clouds or not clouds.Enabled, "the clouds hide under the zone's sky")
	assert(not (Lighting:FindFirstChild("ZoneSkyFade") :: ColorCorrectionEffect).Enabled, "no dip left over")
	-- Standing on the edge: just past it (inside the margin) the sky stays.
	at(inf.hi + S.Margin * 0.5, inf.hi + S.Margin * 0.5)
	task.wait(0.8)
	assert(ZoneSky.state().shown, "inside the margin the zone's sky stays")
	-- Every other zone: the normal Sky back, the same instance, unchanged.
	for _, z in zones do
		if z ~= inf then
			at((z.hi + z.lo) / 2)
			task.wait(1.1)
			normalShown(normal, normalFaces, z.theme)
		end
	end
	-- Past the alley's end (the INFINITY gate) and back home: normal.
	at(inf.lo - 30, inf.lo - 20)
	task.wait(1.1)
	normalShown(normal, normalFaces, "past the end")
	-- The camera alone in the zone (the character just outside it) brings the zone's sky.
	at(inf.hi + 25, mid)
	task.wait(1.1)
	assert(ZoneSky.state().shown, "the camera in the zone brings its sky")
	at(inf.hi + 60)
	task.wait(1.1)
	normalShown(normal, normalFaces, "camera out again")
	-- Reduced motion: the swap is immediate (within a check), with no dip at all.
	changed.reducedCameraMotion = true
	settings.apply(changed)
	local dipped = false
	local watch = RunService.RenderStepped:Connect(function()
		if (Lighting:FindFirstChild("ZoneSkyFade") :: ColorCorrectionEffect).Enabled then dipped = true end
	end)
	at(mid)
	task.wait(2 / S.CheckHz + 0.1)
	assert(ZoneSky.state().shown, "reduced motion swaps at once")
	at(inf.hi + 60)
	task.wait(2 / S.CheckHz + 0.1)
	watch:Disconnect()
	normalShown(normal, normalFaces, "reduced motion, out")
	assert(not dipped, "reduced motion never dips")
end)
settings.apply(old)
root.CFrame = prior
cam.CameraType = camType
assert(ok, err)
print("ZoneSky swap PASS")
return true
