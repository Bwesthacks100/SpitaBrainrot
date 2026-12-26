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
local AUDIO = require(game.ReplicatedStorage.Shared.Config).SpitAudio
assert(math.abs(s.Volume - AUDIO.ReleaseVolume) < 0.001, "raised release gain") -- Volume is a float32 property
-- ASK-54: 20% quieter above spit level (Power) 400; 400 itself and a missing power keep the full gain.
assert(audio.volumeFor(400) == AUDIO.ReleaseVolume and audio.volumeFor(nil) == AUDIO.ReleaseVolume and audio.volumeFor(0/0) == AUDIO.ReleaseVolume, "full gain up to 400")
assert(math.abs(audio.volumeFor(401) - AUDIO.ReleaseVolume * 0.8) < 1e-9 and math.abs(audio.volumeFor(1e6) - AUDIO.ReleaseVolume * 0.8) < 1e-9, "-20% above 400")
local loud = audio.play(26, Vector3.new(0, 4, 0), 401)
assert(loud and math.abs(loud.Volume - AUDIO.ReleaseVolume * 0.8) < 0.001, "a strong shooter's release plays at 80%")
if loud.Parent then loud.Parent:Destroy() end
assert(s.TimePosition <= AUDIO.ReleaseOffsetSeconds, "offset never above Config")
assert(audio.offsetFor("x", 0) == 0, "unknown length plays from the start")
assert(audio.offsetFor("x", 0.5) == 0.5 * AUDIO.ReleaseOffsetMaxShare, "short clip keeps most of its sound")
assert(audio.offsetFor("x", 10) == AUDIO.ReleaseOffsetSeconds, "long clip uses the full offset")
assert(s.SoundGroup.Volume == 0)
changed.effects = 0.7
settings.apply(changed)
assert(math.abs(s.SoundGroup.Volume - 0.7) < 0.001)
settings.apply(old)
if s.Parent then s.Parent:Destroy() end
print("SpitAudio mapping and effects routing PASS; audibility and rights not tested")
