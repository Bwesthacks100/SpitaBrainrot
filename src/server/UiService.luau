--!strict
-- Settings and first-run guide persistence. The client asks, the server validates and stores:
--  * "setting" (key, value): SettingsLogic.validate decides what is acceptable
--  * "tutorial" ("advance" | "skip" | "restart", stage): TutorialLogic keeps it in order
-- Nothing here touches money, creatures or run outcomes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))
local SettingsLogic = require(Shared:WaitForChild("SettingsLogic"))
local TutorialLogic = require(Shared:WaitForChild("TutorialLogic"))

local DataService = require(script.Parent:WaitForChild("DataService"))

local UiService = {}

local limiter = Util.newRateLimiter(Config.Settings.WriteRateCount, Config.Settings.WriteRateWindow)
local stepLimiter = Util.newRateLimiter(Config.Tutorial.StepRateCount, Config.Tutorial.StepRateWindow)

function UiService.sync(player: Player)
	local profile = DataService.get(player)
	if profile then
		Remotes.get("UiSync"):FireClient(player, { settings = profile.settings, tutorial = profile.tutorial })
	end
end

-- Returns ok, reason. Pure with respect to the profile argument so specs can drive it directly.
function UiService.apply(profile: any, action: any, a: any, b: any): (boolean, string?)
	if action == "setting" then
		if not SettingsLogic.apply(profile.settings, a, b) then
			return false, "bad_setting"
		end
		return true, nil
	elseif action == "tutorial" then
		local t = profile.tutorial
		if a == "advance" then
			return TutorialLogic.advance(t, b)
		elseif a == "skip" then
			TutorialLogic.skip(t)
			return true, nil
		elseif a == "restart" then
			TutorialLogic.restart(t)
			return true, nil
		end
		return false, "bad_action"
	end
	return false, "bad_action"
end

local function onRequest(player: Player, action: any, a: any, b: any)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	if action == "sync" then
		if limiter:allow(player, os.clock()) then
			UiService.sync(player)
		end
		return
	end
	local lim = if action == "tutorial" then stepLimiter else limiter
	if not lim:allow(player, os.clock()) then
		return
	end
	local ok = UiService.apply(profile, action, a, b)
	if ok then
		DataService.markDirty(player)
	end
	UiService.sync(player) -- always answer with the truth, accepted or not
end

function UiService.start()
	Remotes.get("UiRequest").OnServerEvent:Connect(onRequest)
	-- The older single-purpose remote keeps working for the same validated keys.
	Remotes.get("SetSetting").OnServerEvent:Connect(function(player, key: any, value: any)
		local profile = DataService.get(player)
		if profile and limiter:allow(player, os.clock()) and SettingsLogic.apply(profile.settings, key, value) then
			DataService.markDirty(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		limiter:forget(p)
		stepLimiter:forget(p)
	end)
end

return UiService
