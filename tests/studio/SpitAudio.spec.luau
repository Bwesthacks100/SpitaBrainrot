--!strict
-- Live client: boundary mapping, effects routing and cleanup, without claiming audible playback.
local client = game.Players.LocalPlayer.PlayerScripts.Client
local audio = require(client.SpitAudio)
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local cases = {
	{0, "1370363170"}, {25, "1370363170"}, {26, "80823876684258"},
	{50, "80823876684258"}, {51, "83972998563394"}, {85, "83972998563394"}, {86, "83972998563394"},
	{115, "83972998563394"}, {116, "118643744751181"}, {149, "118643744751181"},
	{150, "127286425610385"}, {200, "127286425610385"},
}
for _, case in cases do assert(audio.assetFor(case[1]) == "rbxassetid://" .. case[2], tostring(case[1])) end
for _, invalid in { -1, 201, 1.5, math.huge, 0/0, "26" } do assert(audio.assetFor(invalid) == nil) end
local old = table.clone(state.settings)
local changed = table.clone(old)
changed.effects = 0
settings.apply(changed)
local s = audio.play(26, Vector3.new(0, 4, 0))
assert(s and s.SoundId == "rbxassetid://80823876684258" and s.SoundGroup == settings.effectsGroup())
assert(s.Volume == 0.7, "raised release gain")
assert(s.SoundGroup.Volume == 0)
changed.effects = 0.7
settings.apply(changed)
assert(math.abs(s.SoundGroup.Volume - 0.7) < 0.001)
settings.apply(old)
if s.Parent then s.Parent:Destroy() end
print("SpitAudio mapping and effects routing PASS; audibility and rights not tested")
