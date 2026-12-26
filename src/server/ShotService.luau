--!strict
-- Server-authoritative shots. The client only says "I started / released / cancelled".
-- The server times the hold itself, checks the claimed timestamp, checks the pad position,
-- rate-limits, then computes tier, distance and impact.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))

local ShotLogic = require(script.Parent:WaitForChild("ShotLogic"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local ChaseService = require(script.Parent:WaitForChild("ChaseService"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local EconomyLogic = require(script.Parent:WaitForChild("EconomyLogic"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local TunnelBreach = require(script.Parent:WaitForChild("TunnelBreach"))

local ShotService = {}

local states: { [Player]: ShotLogic.State } = {}
local limiter = Util.newRateLimiter(Config.Shot.RateLimitCount, Config.Shot.RateLimitWindow)

local function rejectTo(player: Player, reason: Types.ShotRejection)
	Remotes.get("ShotRejected"):FireClient(player, reason)
end

local function padOk(player: Player): (boolean, Vector3?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return false, nil
	end
	return LaunchMath.isOnPad(root.Position, WorldBuilder.padSpec(), Config.Shot.PadSlack), root.Position
end

local function stateFor(player: Player): ShotLogic.State
	local s = states[player]
	if not s then
		s = ShotLogic.newState()
		states[player] = s
	end
	return s
end

function ShotService.start(onPlaced: ((Player) -> ())?)
	ChaseService.start({
		clearCooldown = function(player)
			ShotLogic.clearCooldown(stateFor(player))
		end,
		onPlaced = onPlaced,
	})
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
		limiter:forget(p)
	end)

	Remotes.get("ChargeBegin").OnServerEvent:Connect(function(player)
		if not limiter:allow(player, os.clock()) then
			return rejectTo(player, "rate_limited")
		end
		local profileNow = DataService.get(player)
		if not profileNow then
			return rejectTo(player, "no_profile")
		end
		if not EconomyLogic.hasRoom(profileNow) then
			return rejectTo(player, "storage_full") -- sell or favourite-manage creatures, or buy Storage
		end
		if not ChaseService.canStart(player) then
			return rejectTo(player, "run_active") -- one run at a time per player
		end
		local onPad = padOk(player)
		local r = ShotLogic.begin(stateFor(player), os.clock(), onPad)
		if not r.ok then
			rejectTo(player, r.reason :: Types.ShotRejection)
			return
		end
		ChaseService.onCharge(player)
	end)

	Remotes.get("ChargeCancel").OnServerEvent:Connect(function(player)
		if not limiter:allow(player, os.clock()) then
			return
		end
		ShotLogic.cancel(stateFor(player))
		ChaseService.onCancel(player)
	end)

	Remotes.get("ChargeRelease").OnServerEvent:Connect(function(player, claimed: any)
		if not limiter:allow(player, os.clock()) then
			ShotLogic.cancel(stateFor(player))
			ChaseService.onCancel(player)
			return rejectTo(player, "rate_limited")
		end
		local profile = DataService.get(player)
		if not profile then
			ChaseService.onCancel(player)
			return rejectTo(player, "no_profile")
		end
		local onPad, origin = padOk(player)
		local r = ShotLogic.release(stateFor(player), os.clock(), claimed, onPad, profile.power * StoreLogic.power(profile), profile.speedLevel * StoreLogic.speed(profile), EconomyMath.assistBonus(profile.upgrades.Assist or 0))
		if not r.ok or not origin then
			ChaseService.onCancel(player)
			return rejectTo(player, r.reason or "no_character")
		end
		-- An equipped Fire-type style may add distance (ASK-54; zero while Config.SpitStyleBonus is off).
		local bonus = EconomyLogic.styleBonus(profile).distance
		local distance = math.min(Config.Shot.MaxDistance, (r.distance :: number) * (1 + bonus))
		if bonus > 0 then
			r.flightTime = LaunchMath.flightTime(distance)
		end
		local launchOrigin = LaunchMath.launchOrigin(origin, WorldBuilder.padSpec())
		local logicalImpact = launchOrigin + WorldBuilder.Forward * distance
		local newBest = distance > profile.bestDistance
		if newBest then
			profile.bestDistance = distance
			DataService.markDirty(player)
		end
		-- Wall speed and rarity use the actual landing distance from home, not the nominal shot.
		local logical = ChaseMath.alongAlley(logicalImpact, ChaseMath.home(), WorldBuilder.Forward)
		-- Compressed travel: the avatar lands and runs on the physical alley (WorldData.localDistance);
		-- rarity, wall speed and spare seconds stay on the logical distance.
		local landing = WorldData.localDistance(logical)
		local impact = logicalImpact + WorldBuilder.Forward * (landing - logical)
		local spare = LaunchMath.physicalSpare(logical, landing, profile.speedLevel * StoreLogic.speed(profile)) -- the seconds the runner will live
		local result: Types.ShotResult = {
			userId = player.UserId,
			ok = true,
			tier = r.tier,
			meter = r.meter,
			distance = distance,
			origin = launchOrigin,
			impact = impact,
			flightTime = r.flightTime,
			personalBest = profile.bestDistance,
			newBest = newBest,
			risk = LaunchMath.riskLabel(spare),
			rarity = LaunchMath.rarityFor(logical),
			style = profile.spit,
			powerLevel = profile.spitPlatformTier * 10, -- the spit platform tier on SpitAudio's 0-200 level scale (ASK-47)
			power = profile.power, -- the shooter's spit level, for the release volume (ASK-54)
		}
		ChaseService.onLaunch(player, { landing = landing, logical = logical, impact = impact, origin = launchOrigin, flightTime = r.flightTime :: number }, profile)
		Remotes.get("ShotResult"):FireAllClients(result)
		-- Visual only, after the shot is decided and sent, in its own thread: a spit crossing the Crystal Caves
		-- roof blows a hole there. It reads copies of the values and changes nothing about the shot.
		task.spawn(TunnelBreach.onShot, launchOrigin, impact, distance, r.flightTime :: number)
	end)
end

return ShotService
