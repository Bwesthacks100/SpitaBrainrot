--!strict
-- Wires TrainingLogic to the game (ASK-47). The server alone decides who trains:
--  * every TrainPollSeconds it checks each player's root against the hitbox of THEIR OWN base's treadmill and spit
--    platform (a box test on the server's position; nothing from the client) and publishes the result as the
--    player attribute "Training" ("Treadmill" / "SpitPlatform" / nil), which the client uses for the run animation;
--  * standing on the treadmill adds one tick of speed every TrainTickSeconds;
--  * on the platform, "hitBegin" and "hitRelease" are only signals: the hold is timed on the server clock and graded
--    like a shot (TrainingLogic.hit), with a cooldown, a rate limit and the standing check at both ends;
--  * "buy" takes a track name only and is priced by the server, near your station or the matching lobby shop.
-- Nothing trains during a chase. Leaving, dying or respawning drops the charge and the station state.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local Util = require(Shared:WaitForChild("Util"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local TrainingLogic = require(script.Parent:WaitForChild("TrainingLogic"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local T = Config.Training
local TrainingService = {}

type State = { on: string?, tickAt: number, chargeAt: number?, readyAt: number }
type Hooks = { busy: (Player) -> boolean, stats: (Player) -> (), changed: (Player) -> () }

local states: { [Player]: State } = {}
local slotOf: { [Player]: number } = {}
local limiter = Util.newRateLimiter(T.TrainRateCount, T.TrainRateWindow)
local hooks: Hooks = { busy = function() return false end, stats = function() end, changed = function() end }
-- The lobby shop whose counter also sells a track's tiers.
local SHOP_OF = { Treadmill = "Speed", SpitPlatform = "Power" }

local function stateFor(player: Player): State
	local s = states[player]
	if not s then
		s = { on = nil, tickAt = 0, chargeAt = nil, readyAt = 0 }
		states[player] = s
	end
	return s
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- True when `point` lies inside the part's box (the pack's zone test, on the server).
local function inside(point: Vector3, part: BasePart): boolean
	local p = part.CFrame:PointToObjectSpace(point)
	local h = part.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local function hitboxOf(player: Player, track: string): BasePart?
	local slot = slotOf[player]
	local st = slot and WorldBuilder.trainingStation(slot, track)
	local hb = st and st:FindFirstChild("Hitbox")
	return if hb and hb:IsA("BasePart") then hb else nil
end

-- Which of the player's own stations they stand on right now (server position), or nil.
local function standingOn(player: Player): string?
	local root = rootOf(player)
	if not root or hooks.busy(player) then
		return nil
	end
	for _, track in TrainingMath.tracks do
		local hb = hitboxOf(player, track)
		if hb and inside(root.Position, hb) then
			return track
		end
	end
	return nil
end

local function near(player: Player, part: BasePart?, range: number): boolean
	local root = rootOf(player)
	return root ~= nil and part ~= nil and (root.Position - part.Position).Magnitude <= range
end

local function shopCounter(kind: string): BasePart?
	local shops = workspace:FindFirstChild("Shops")
	local m = shops and shops:FindFirstChild(kind .. "Shop")
	local c = m and m:FindFirstChild("Counter")
	return if c and c:IsA("BasePart") then c else nil
end

local function reply(player: Player, action: string, ok: boolean, reason: string?, data: any?)
	Remotes.get("TrainingReply"):FireClient(player, action, ok, reason, data)
end

function TrainingService.sync(player: Player)
	local profile = DataService.get(player)
	if profile then
		Remotes.get("TrainingSync"):FireClient(player, TrainingLogic.snapshot(profile))
	end
end

-- Shows the owner's tiers on their base's stations.
function TrainingService.refresh(player: Player)
	local slot, profile = slotOf[player], DataService.get(player)
	if slot and profile then
		for _, track in TrainingMath.tracks do
			WorldBuilder.setTrainingTier(slot, track, TrainingLogic.tier(profile, track))
		end
	end
	TrainingService.sync(player)
end

local function setOn(player: Player, s: State, track: string?)
	if s.on == track then
		return
	end
	s.on = track
	s.tickAt = os.clock() + T.TrainTickSeconds
	if track ~= "SpitPlatform" then
		s.chargeAt = nil -- stepping off the platform drops a hold
	end
	player:SetAttribute("Training", track)
end

local function poll()
	local clock = os.clock()
	for player in slotOf do
		local s = stateFor(player)
		setOn(player, s, standingOn(player))
		if s.on == "Treadmill" and clock >= s.tickAt then
			s.tickAt = clock + T.TrainTickSeconds
			local profile = DataService.get(player)
			if profile then
				local added = TrainingLogic.tick(profile)
				if added > 0 then
					DataService.markDirty(player)
					Remotes.get("TrainingGain"):FireClient(player, "Treadmill", added, profile.speedLevel, nil)
					hooks.stats(player)
					TrainingService.sync(player)
				end
			end
		end
	end
end

local function handle(player: Player, action: any, a: any)
	local profile = DataService.get(player)
	if not profile or not slotOf[player] then
		return reply(player, tostring(action), false, "no_profile")
	end
	local s = stateFor(player)
	local clock = os.clock()
	if action == "sync" then
		return TrainingService.sync(player)
	elseif action == "hitBegin" then
		s.chargeAt = nil
		if clock < s.readyAt then
			return reply(player, action, false, "cooldown")
		end
		if standingOn(player) ~= "SpitPlatform" then
			return reply(player, action, false, "not_on_platform")
		end
		s.chargeAt = clock
		return
	elseif action == "hitCancel" then
		s.chargeAt = nil
		return
	elseif action == "hitRelease" then
		local began = s.chargeAt
		s.chargeAt = nil
		if not began then
			return reply(player, action, false, "not_charging")
		end
		if standingOn(player) ~= "SpitPlatform" then
			return reply(player, action, false, "not_on_platform")
		end
		local r = TrainingLogic.hit(profile, clock - began, EconomyMath.assistBonus(profile.upgrades.Assist or 0))
		if not r.ok then
			return reply(player, action, false, r.reason)
		end
		s.readyAt = clock + T.HitCooldownSeconds
		if r.added > 0 then
			DataService.markDirty(player)
			hooks.stats(player)
			TrainingService.sync(player)
		end
		local root = rootOf(player)
		local station = WorldBuilder.trainingStation(slotOf[player], "SpitPlatform")
		local target = station and station:FindFirstChild("SpitTarget")
		if root and target and target:IsA("BasePart") then
			Remotes.get("TrainingShot"):FireAllClients({
				origin = root.Position + Vector3.new(0, Config.TrainingShot.ShotRiseY, 0), impact = target.Position,
				powerLevel = math.clamp((profile.spitPlatformTier or 1) * Config.TrainingShot.ShotPowerPerTier, 0, Config.TrainingShot.ShotPowerMax),
				duration = Config.TrainingShot.ShotSeconds,
			})
		end
		Remotes.get("TrainingGain"):FireClient(player, "SpitPlatform", r.added, r.total, r.tier)
		return reply(player, action, true, nil, r)
	elseif action == "buy" then
		if not TrainingMath.isTrack(a) then
			return reply(player, action, false, "bad_track")
		end
		local station = hitboxOf(player, a)
		if not (near(player, station, T.TrainRange) or near(player, shopCounter(SHOP_OF[a]), T.TrainRange)) then
			return reply(player, action, false, "too_far")
		end
		local r = TrainingLogic.buyTier(profile, a)
		if r.ok then
			DataService.markDirty(player)
			TrainingService.refresh(player)
			hooks.changed(player)
		end
		return reply(player, action, r.ok, r.reason, r)
	end
end

function TrainingService.attach(player: Player, slot: number)
	slotOf[player] = slot
	TrainingService.refresh(player)
end

local function detach(player: Player)
	local slot = slotOf[player]
	slotOf[player], states[player] = nil, nil
	limiter:forget(player)
	if slot then
		for _, track in TrainingMath.tracks do
			WorldBuilder.setTrainingTier(slot, track, 1) -- an empty base shows the basic stations
		end
	end
end

function TrainingService.start(h: Hooks)
	hooks = h
	Remotes.get("TrainingRequest").OnServerEvent:Connect(function(player, action: any, a: any)
		if type(action) ~= "string" or not limiter:allow(player, os.clock()) then
			return
		end
		handle(player, action, a)
	end)
	-- The station prompt opens the tier panel; the purchase itself goes through "buy" above.
	local bases = workspace:FindFirstChild("Bases")
	if bases then
		for _, d in bases:GetDescendants() do
			if d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "Train" then
				d.Triggered:Connect(function(p)
					if slotOf[p] == d:GetAttribute("Slot") and limiter:allow(p, os.clock()) then
						Remotes.get("ShopOpen"):FireClient(p, d:GetAttribute("Track"))
					end
				end)
			end
		end
	end
	local function track(p: Player)
		p.CharacterRemoving:Connect(function()
			local s = states[p]
			if s then
				s.chargeAt = nil
				setOn(p, s, nil)
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, p in Players:GetPlayers() do
		track(p)
	end
	Players.PlayerRemoving:Connect(detach)
	task.spawn(function()
		while true do
			task.wait(T.TrainPollSeconds)
			local ok, err = pcall(poll)
			if not ok then
				warn("[Spit] training poll failed: " .. tostring(err))
			end
		end
	end)
end

return TrainingService
