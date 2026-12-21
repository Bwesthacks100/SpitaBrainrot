--!strict
-- Live client only; tests configuration and routing, not rights or audibility.
local player = game:GetService("Players").LocalPlayer
local client = player.PlayerScripts.Client
local controller = require(client.BackgroundMusic)
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local config = require(game:GetService("ReplicatedStorage").Shared.Config)
local old = table.clone(state.settings)
assert(config.BackgroundMusic.AssetId == "rbxassetid://1837465295", "supplied track must be configured")
assert(controller.start("") == nil, "empty ID must create no sound")
local sound = game:GetService("SoundService"):WaitForChild("SpitBackgroundMusic") :: Sound
assert(sound.SoundId == config.BackgroundMusic.AssetId and sound.Looped and sound.SoundGroup == settings.musicGroup(), "music ID/loop/group")
assert(controller.start(config.BackgroundMusic.AssetId) == sound, "duplicate music loop")
local changed = table.clone(old)
changed.music = 0
settings.apply(changed)
assert(sound.SoundGroup.Volume == 0, "music mute not applied")
changed.music = 0.7
settings.apply(changed)
assert(math.abs(sound.SoundGroup.Volume - 0.7) < 0.001, "music volume not applied")
settings.apply(old)
print("BackgroundMusic configuration and routing PASS; audibility and rights not tested")
