--!strict
-- Client entry point. Runs exactly once per client.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))

if not Util.runOnce("ClientBootstrap") then
	warn("[Spit] client bootstrap attempted twice; ignoring")
	return
end

print("[Spit] client bootstrap")

local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local InputController = require(script.Parent:WaitForChild("InputController"))
local ChargeMeter = require(script.Parent:WaitForChild("ChargeMeter"))
local SpitAnimator = require(script.Parent:WaitForChild("SpitAnimator"))
local CameraRig = require(script.Parent:WaitForChild("CameraRig"))
local FlightController = require(script.Parent:WaitForChild("FlightController"))
local ChaseHud = require(script.Parent:WaitForChild("ChaseHud"))
local ChaseClient = require(script.Parent:WaitForChild("ChaseClient"))
local ShopClient = require(script.Parent:WaitForChild("ShopClient"))
local CreatureAnimator = require(script.Parent:WaitForChild("CreatureAnimator"))
local CreatureLabels = require(script.Parent:WaitForChild("CreatureLabels"))
local RarityAuras = require(script.Parent:WaitForChild("RarityAuras"))
local RankingsBoard = require(script.Parent:WaitForChild("RankingsBoard"))
local SpitStyleNotice = require(script.Parent:WaitForChild("SpitStyleNotice"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local BackgroundMusic = require(script.Parent:WaitForChild("BackgroundMusic"))
local ZoneEffects = require(script.Parent:WaitForChild("ZoneEffects"))
local WaterMotion = require(script.Parent:WaitForChild("WaterMotion"))
local GlitchMotion = require(script.Parent:WaitForChild("GlitchMotion"))
local ZoneSkybox = require(script.Parent:WaitForChild("ZoneSkybox"))
local MaterialQuality = require(script.Parent:WaitForChild("MaterialQuality"))
local ShopWorkerIdle = require(script.Parent:WaitForChild("ShopWorkerIdle"))
local StationChests = require(script.Parent:WaitForChild("StationChests"))
local TunnelBreachFx = require(script.Parent:WaitForChild("TunnelBreachFx"))
local SettingsMenu = require(script.Parent:WaitForChild("SettingsMenu"))
local TutorialClient = require(script.Parent:WaitForChild("TutorialClient"))
local ProgressionClient = require(script.Parent:WaitForChild("ProgressionClient"))
local RebirthEffects = require(script.Parent:WaitForChild("RebirthEffects"))
local SocialClient = require(script.Parent:WaitForChild("SocialClient"))
local EventsClient = require(script.Parent:WaitForChild("EventsClient"))
local StoreClient = require(script.Parent:WaitForChild("StoreClient"))
local TrainingFx = require(script.Parent:WaitForChild("TrainingFx"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local chargeBegin = Remotes.get("ChargeBegin")
local chargeRelease = Remotes.get("ChargeRelease")
local chargeCancel = Remotes.get("ChargeCancel")

UiKit.build()
SettingsApply.apply({}) -- defaults until the server's saved settings arrive
BackgroundMusic.start(Config.BackgroundMusic.AssetId)
ChargeMeter.build()
ChargeMeter.refreshMotionButton()
ChaseHud.build()
ChaseClient.start()
Hud.build()
SettingsMenu.build(TutorialClient.replay)
ShopClient.start()
TutorialClient.start()
ProgressionClient.start()
SocialClient.start()
EventsClient.start()
StoreClient.start()
RebirthEffects.start()
Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
	if kind == "Tutorial" then
		TutorialClient.replay()
	end
end)
task.spawn(CreatureAnimator.start)
task.spawn(CreatureLabels.start)
task.spawn(RarityAuras.start)
task.spawn(RankingsBoard.start)
SpitStyleNotice.start()
task.spawn(ZoneEffects.start)
task.spawn(WaterMotion.start)
task.spawn(GlitchMotion.start)
task.spawn(ZoneSkybox.start)
task.spawn(MaterialQuality.start)
task.spawn(ShopWorkerIdle.start)
task.spawn(StationChests.start)
task.spawn(TrainingFx.start)
TunnelBreachFx.start()

local function setReduced(on: boolean)
	SettingsMenu.set("reducedCameraMotion", on) -- one path: applies, saves and keeps the Settings screen truthful
	ChargeMeter.refreshMotionButton()
end
ChargeMeter.onMotionButton(function()
	setReduced(not ClientState.reducedMotion)
end)

-- Camera and animation state must recover on every new character (death / reset / respawn).
local function onCharacter(char: Model)
	InputController.reset()
	SpitAnimator.attach(char)
	ChargeMeter.show(false)
	ChaseClient.reset()
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.Died:Connect(function()
			InputController.reset()
			SpitAnimator.cancel()
			ChargeMeter.show(false)
			ChaseClient.reset() -- also recovers camera and controls
		end)
	end
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- On your own spit platform (the server sets the "Training" attribute) a hold is a platform hit, not a shot. The
-- server times it; these requests only say "started", "released" and "cancelled".
local trainingRequest = Remotes.get("TrainingRequest")
local hitting = false
local function onPlatform(): boolean
	return player:GetAttribute("Training") == "SpitPlatform"
end

InputController.start({
	begin = function()
		hitting = onPlatform()
		if hitting then
			trainingRequest:FireServer("hitBegin")
		else
			chargeBegin:FireServer()
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root and LaunchMath.isOnPad(root.Position, LaunchMath.padSpec(), 0) then
				CameraRig.faceAlley() -- a launch pad charge always looks straight down the hallway (ASK-54)
			end
		end
		SpitAnimator.beginCharge()
		ChargeMeter.show(true)
		ChargeMeter.showBest(nil)
	end,
	release = function(elapsed)
		if hitting then
			trainingRequest:FireServer("hitRelease")
		else
			chargeRelease:FireServer(elapsed)
		end
		hitting = false
		SpitAnimator.release()
		ChargeMeter.show(false)
	end,
	cancel = function()
		if hitting then
			trainingRequest:FireServer("hitCancel")
		else
			chargeCancel:FireServer()
		end
		hitting = false
		SpitAnimator.cancel()
		ChargeMeter.show(false)
	end,
	toggleMotion = function()
		setReduced(not ClientState.reducedMotion)
	end,
})

RunService.RenderStepped:Connect(function()
	if InputController.isHolding() and hitting then
		local plat = TrainingFx.snapshot.SpitPlatform
		local m, chargeTier = ChargeMeter.updateTraining(InputController.elapsed(), plat and plat.tier or 1, TrainingFx.rebirths())
		SpitAnimator.setCharge(m, (Config.Tiers :: any)[chargeTier].Color)
	elseif InputController.isHolding() then
		local m = ChargeMeter.update(InputController.elapsed())
		SpitAnimator.setCharge(m, Config.Tiers[LaunchMath.tierForMeter(math.min(1, m + ClientState.assist))].Color)
	end
end)

Remotes.get("ShotResult").OnClientEvent:Connect(FlightController.play)
Remotes.get("ShotRejected").OnClientEvent:Connect(function(reason: string)
	-- Server refused: drop any local charge visuals so the UI never lies.
	InputController.reset()
	SpitAnimator.cancel()
	ChargeMeter.show(false)
	if reason == "storage_full" then
		ShopClient.notice("Storage full! Sell a creature or buy Storage at your base.")
	end
	print("[Spit] shot rejected: " .. tostring(reason))
end)
Remotes.get("TrainingReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?)
	if not ok and (action == "hitBegin" or action == "hitRelease") then
		-- Refused hit (cooldown, stepped off): drop the local charge visuals so the meter never lies.
		InputController.reset()
		SpitAnimator.cancel()
		ChargeMeter.show(false)
		hitting = false
	end
end)
Remotes.get("ProfileSync").OnClientEvent:Connect(function(best: number, settings: any, power: number, level: number)
	ClientState.bestDistance = best
	ClientState.power = power
	ClientState.speedLevel = level
	SettingsApply.apply(settings)
	ChargeMeter.refreshMotionButton()
end)

-- Saved settings and first-run progress (UiService); the pursuit collapses the HUD to the chase HUD.
Remotes.get("UiSync").OnClientEvent:Connect(function(s: any)
	if type(s) ~= "table" then
		return
	end
	if s.settings then
		SettingsApply.apply(s.settings)
		ChargeMeter.refreshMotionButton()
		SettingsMenu.refresh()
	end
end)
Remotes.get("RunState").OnClientEvent:Connect(function(st: any)
	if st and st.userId == player.UserId then
		local p = st.phase
		Hud.setPursuit(p == "Flight" or p == "Reveal" or p == "Countdown" or p == "Escape")
	end
end)

Remotes.get("UiRequest"):FireServer("sync")
Remotes.get("ProfileSync"):FireServer() -- request the initial profile once handlers are connected
