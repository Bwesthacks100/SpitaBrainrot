--!strict
-- Server entry point. Runs exactly once per server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Util = require(Shared:WaitForChild("Util"))

if not Util.runOnce("ServerBootstrap") then
	warn("[Spit] server bootstrap attempted twice; ignoring")
	return
end

local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local ShotService = require(script.Parent:WaitForChild("ShotService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local UiService = require(script.Parent:WaitForChild("UiService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local ChaseService = require(script.Parent:WaitForChild("ChaseService"))
local SocialService = require(script.Parent:WaitForChild("SocialService"))
local EventsService = require(script.Parent:WaitForChild("EventsService"))
local StoreService = require(script.Parent:WaitForChild("StoreService"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local TrainingService = require(script.Parent:WaitForChild("TrainingService"))

print("[Spit] server bootstrap")

Remotes.init()
WorldBuilder.build()
DataService.start()

local slots: { [number]: Player } = {}

local function assignSlot(player: Player)
	for i = 1, Config.World.SpawnSlots do
		if slots[i] == nil then
			slots[i] = player
			local spawn = WorldBuilder.spawnFor(i)
			if spawn then
				player.RespawnLocation = spawn
			end
			return
		end
	end
end

local function sync(player: Player)
	local profile = DataService.get(player)
	if profile then
		Remotes.get("ProfileSync"):FireClient(player, profile.bestDistance, profile.settings, profile.power * StoreLogic.power(profile), profile.speedLevel * StoreLogic.speed(profile))
		SocialService.leaderstats(player) -- the player list's Longest Spit and Rebirths (ASK-54)
	end
end

local function onJoin(player: Player)
	DataService.load(player)
	sync(player)
	UiService.sync(player)
	ProgressionService.sync(player)
	SocialService.onJoin(player)
	EventsService.onJoin(player)
	StoreService.onJoin(player)
	for slot, owner in slots do
		if owner == player then
			EconomyService.attach(player, slot)
			TrainingService.attach(player, slot)
		end
	end
end

-- Placement and upgrades change profile fields the other systems read (power, speed level).
ShotService.start(EconomyService.refresh)
EconomyService.start(sync)
UiService.start()
-- Training (ASK-47) raises power and speed (ShotService reads them) and spends cash on tiers.
TrainingService.start({
	busy = function(player)
		return not ChaseService.canStart(player)
	end,
	stats = sync,
	changed = function(player)
		EconomyService.refresh(player)
		sync(player)
	end,
})
-- A rebirth changes power, speed, the training tiers and the base display; it never runs mid-chase.
ProgressionService.start({
	changed = function(player)
		EconomyService.refresh(player)
		TrainingService.refresh(player)
		sync(player)
	end,
	busy = function(player)
		return not ChaseService.canStart(player)
	end,
	hasTradeOffer = SocialService.hasTradeOffer,
})

SocialService.start({
	busy = function(player)
		return not ChaseService.canStart(player)
	end,
	changed = function(player)
		EconomyService.refresh(player)
		ProgressionService.sync(player)
		sync(player)
	end,
	baseSpawn = function(player)
		for slot, owner in slots do
			if owner == player then
				return WorldBuilder.spawnFor(slot)
			end
		end
		return nil
	end,
}, ChaseService)

EventsService.start({
	changed = function(player)
		EconomyService.refresh(player)
		ProgressionService.sync(player)
		sync(player)
	end,
	announce = SocialService.announce,
})

StoreService.start({
	changed = function(player)
		TrainingService.refresh(player)
		EconomyService.refresh(player)
		sync(player)
	end,
})

-- A client that connects after the push above asks again.
local syncLimiter = Util.newRateLimiter(3, 10)
Remotes.get("ProfileSync").OnServerEvent:Connect(function(player)
	if syncLimiter:allow(player, os.clock()) then
		sync(player)
	end
end)

-- Normal walking speed, 35% above Roblox's 16 (ASK-54). New characters take it from StarterPlayer; the hook also covers
-- a character that spawned before this ran. The chase sets its own WalkSpeed while it runs and restores this after.
game:GetService("StarterPlayer").CharacterWalkSpeed = Config.WalkCap.BaseWalkSpeed
local function baseWalk(char: Model)
	local hum = char:WaitForChild("Humanoid", 10)
	local owner = Players:GetPlayerFromCharacter(char)
	if hum and hum:IsA("Humanoid") and owner and hum.WalkSpeed > 0 and ChaseService.canStart(owner) then
		hum.WalkSpeed = Config.WalkCap.BaseWalkSpeed
	end
end
local function watchCharacter(p: Player)
	p.CharacterAdded:Connect(baseWalk)
	if p.Character then
		task.spawn(baseWalk, p.Character)
	end
end

-- Slot assignment is synchronous so RespawnLocation is set before the first character spawns.
Players.PlayerAdded:Connect(function(p)
	assignSlot(p)
	watchCharacter(p)
	task.spawn(onJoin, p)
end)
for _, p in Players:GetPlayers() do
	assignSlot(p)
	watchCharacter(p)
	task.spawn(onJoin, p)
end
Players.PlayerRemoving:Connect(function(p)
	syncLimiter:forget(p)
	for i, owner in slots do
		if owner == p then
			slots[i] = nil
		end
	end
end)
