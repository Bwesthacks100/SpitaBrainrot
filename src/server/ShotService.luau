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

function ShotService.start()
	Players.PlayerRemoving:Connect(function(p)
		states[p] = nil
		limiter:forget(p)
	end)

	Remotes.get("ChargeBegin").OnServerEvent:Connect(function(player)
		if not limiter:allow(player, os.clock()) then
			return rejectTo(player, "rate_limited")
		end
		if not DataService.get(player) then
			return rejectTo(player, "no_profile")
		end
		local onPad = padOk(player)
		local r = ShotLogic.begin(stateFor(player), os.clock(), onPad)
		if not r.ok then
			rejectTo(player, r.reason :: Types.ShotRejection)
		end
	end)

	Remotes.get("ChargeCancel").OnServerEvent:Connect(function(player)
		if not limiter:allow(player, os.clock()) then
			return
		end
		ShotLogic.cancel(stateFor(player))
	end)

	Remotes.get("ChargeRelease").OnServerEvent:Connect(function(player, claimed: any)
		if not limiter:allow(player, os.clock()) then
			ShotLogic.cancel(stateFor(player))
			return rejectTo(player, "rate_limited")
		end
		local profile = DataService.get(player)
		if not profile then
			return rejectTo(player, "no_profile")
		end
		local onPad, origin = padOk(player)
		local r = ShotLogic.release(stateFor(player), os.clock(), claimed, onPad, profile.power, profile.speedLevel)
		if not r.ok or not origin then
			return rejectTo(player, r.reason or "no_character")
		end
		local distance = r.distance :: number
		local pad = WorldBuilder.padSpec().position
		local launchOrigin = Vector3.new(origin.X, pad.Y, origin.Z)
		local impact = launchOrigin + WorldBuilder.Forward * distance
		local newBest = distance > profile.bestDistance
		if newBest then
			profile.bestDistance = distance
			DataService.markDirty(player)
		end
		local spare = LaunchMath.spareSeconds(distance, profile.speedLevel)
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
			rarity = LaunchMath.rarityFor(distance),
		}
		Remotes.get("ShotResult"):FireAllClients(result)
	end)

	Remotes.get("SetSetting").OnServerEvent:Connect(function(player, key: any, value: any)
		if not limiter:allow(player, os.clock()) then
			return
		end
		local profile = DataService.get(player)
		if profile and key == "reducedCameraMotion" and type(value) == "boolean" then
			profile.settings.reducedCameraMotion = value
			DataService.markDirty(player)
		end
	end)
end

return ShotService
