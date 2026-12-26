--!strict
-- Server-authoritative chase. One independent run per player: its own wall, clock and state, no
-- shared state between runners. The wall is a record (start, speed, RUN time) that clients draw;
-- the server never trusts a client for position, speed, finish or reward.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))

local RunLogic = require(script.Parent:WaitForChild("RunLogic"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local CreatureModel = require(Shared:WaitForChild("CreatureModel"))
local CreatureLabelView = require(Shared:WaitForChild("CreatureLabelView"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local EconomyLogic = require(script.Parent:WaitForChild("EconomyLogic"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local ProgressionLogic = require(script.Parent:WaitForChild("ProgressionLogic"))

local ChaseService = {}

type Saved = { walkSpeed: number, jumpPower: number, jumpHeight: number }

type Rec = {
	player: Player,
	logic: RunLogic.State,
	landing: number, -- physical distance from the safe line (compressed past the early zones)
	zoneRarity: string, -- rarity of the landing zone: the wall belongs to it, Luck may lift the find above it
	luckLevel: number,
	mutationLevel: number,
	logical: number, -- logical distance: rarity, wall and runner speeds are balanced on this
	impact: Vector3,
	origin: Vector3,
	item: Types.InventoryItem?, -- survives resolution so the result can still describe it
	walker: ChaseMath.Walker,
	speedLevel: number,
	wallStart: number,
	wallSpeed: number,
	runnerSpeed: number,
	escapeStart: number,
	prevS: number,
	prevT: number,
	wallTime: number, -- seconds after RUN at which the wall reaches the safe line
	lastSync: number,
	saved: Saved?,
	carry: Part?,
	conns: { RBXScriptConnection },
	recoverAt: number?, -- set after a capture: when to return the runner to the pad
}

export type Hooks = { clearCooldown: (Player) -> (), onPlaced: ((Player) -> ())? }

local recs: { [Player]: Rec } = {}
local placeLimiter = Util.newRateLimiter(Config.Chase.PlaceRateCount, Config.Chase.PlaceRateWindow)
local claimLimiter = Util.newRateLimiter(Config.Chase.ClaimRateCount, Config.Chase.ClaimRateWindow)
local rng = Random.new()
local hooks: Hooks = { clearCooldown = function() end }
-- Other services (social alerts, event missions) hear about every resolved run: (player, outcome, awarded item).
local listeners: { (Player, Types.RunOutcome, Types.InventoryItem?) -> () } = {}

-- Temporary extra chances (friends in the server, a luck or mutation world event) are server-set player
-- attributes holding a chance (0..1); the roll takes them as extra levels of the matching upgrade.
local function bonusLevels(player: Player, names: { string }, step: number): number
	local chance = 0
	for _, n in names do
		local v = player:GetAttribute(n)
		if type(v) == "number" and v > 0 then
			chance += v
		end
	end
	return chance / step
end

local function bonusLuckLevels(player: Player): number
	return bonusLevels(player, { "FriendsLuck", "EventLuck" }, Config.Upgrades.Luck.Step)
end

function ChaseService.listen(fn: (Player, Types.RunOutcome, Types.InventoryItem?) -> ())
	table.insert(listeners, fn)
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function home(): Vector3
	return ChaseMath.home() -- the visible safe line
end

local function recFor(player: Player): Rec
	local r = recs[player]
	if not r then
		r = {
			player = player, logic = RunLogic.new(), landing = 0, logical = 0, zoneRarity = "Common", luckLevel = 0, mutationLevel = 0, impact = Vector3.zero, origin = Vector3.zero, item = nil,
			walker = { x = 0, y = 0, z = 0, bucket = 0, t = 0 }, wallTime = 0, speedLevel = 0,
			wallStart = 0, wallSpeed = 0, runnerSpeed = 0, escapeStart = 0, prevS = 0, prevT = 0,
			lastSync = 0, saved = nil, carry = nil, conns = {}, recoverAt = nil,
		}
		recs[player] = r
	end
	return r
end

local function parts(player: Player): (Model?, BasePart?, Humanoid?)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return char, root, hum
end

local function describe(rec: Rec, phase: Types.RunPhase): Types.RunState
	local pending = rec.item
	local rarity = pending and pending.rarity
	local style = (Config.RarityStyle :: any)[rec.zoneRarity]
	return {
		userId = rec.player.UserId,
		runId = rec.logic.runId,
		phase = phase,
		creature = pending and pending.creature,
		rarity = rarity,
		mutation = pending and pending.mutation,
		jackpot = pending ~= nil and rarity ~= rec.zoneRarity,
		wallRarity = rec.zoneRarity,
		income = rarity and EconomyMath.itemIncome(rarity, pending and pending.mutation),
		wallName = style and style.Wall,
		landing = rec.landing,
		impact = rec.impact,
		wallStart = rec.wallStart,
		wallSpeed = rec.wallSpeed,
		runnerSpeed = rec.runnerSpeed,
		startedAt = rec.logic.escapeAt,
		outcome = rec.logic.outcome,
	}
end

local function toRunner(rec: Rec, state: Types.RunState)
	Remotes.get("RunState"):FireClient(rec.player, state)
end

local function toAll(state: Types.RunState)
	Remotes.get("RunState"):FireAllClients(state)
end

-- Freeze: no walking, no jumping, anchored. Saved values are restored exactly once.
local function freeze(rec: Rec)
	local _, root, hum = parts(rec.player)
	if not root or not hum then
		return
	end
	if not rec.saved then
		rec.saved = { walkSpeed = hum.WalkSpeed, jumpPower = hum.JumpPower, jumpHeight = hum.JumpHeight }
	end
	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
end

local function unfreeze(rec: Rec, speed: number?)
	local _, root, hum = parts(rec.player)
	if root then
		root.Anchored = false
	end
	if hum then
		local s = rec.saved
		hum.WalkSpeed = speed or (s and s.walkSpeed) or Config.WalkCap.BaseWalkSpeed
		hum.JumpPower = if s then s.jumpPower else 50
		hum.JumpHeight = if s then s.jumpHeight else 7.2
	end
	if speed == nil then
		rec.saved = nil
	end
end

local function destroyCarry(rec: Rec)
	if rec.carry then
		rec.carry:Destroy()
		rec.carry = nil
	end
end

-- Placeholder carried creature so everyone sees what is being carried (art swap is task #3+).
local function makeCarry(rec: Rec)
	destroyCarry(rec)
	local char = rec.player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	local pending = rec.item
	if not head or not pending then
		return
	end
	local style = (Config.RarityStyle :: any)[pending.rarity]
	local p = Instance.new("Part")
	p.Name = "CarriedCreature"
	-- The carried creature is its real part model, welded above the head; the Part is only the holder
	-- for the name tag and the weld (falls back to a glowing cube when the roster has no entry).
	local entry = WorldData.entry(pending.creature)
	p.Size = if entry then Vector3.new(1, 1, 1) else Vector3.new(3, 3, 3)
	p.Color = style.Color
	p.Material = Enum.Material.Neon
	p.Transparency = if entry then 1 else 0
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = head.CFrame * CFrame.new(0, 3.2, 0)
	if entry then
		local model = CreatureModel.build(entry, pending.mutation)
		model:ScaleTo((WorldData.carryScales :: any)[entry.carry] or 0.6) -- the catalog carry size
		model:PivotTo(head.CFrame * CFrame.new(0, head.Size.Y / 2 + 0.2, 0))
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.Massless = true
				local wc = Instance.new("WeldConstraint")
				wc.Part0, wc.Part1 = head, d
				wc.Parent = d
			end
		end
		model.Parent = p
	end
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = head, p
	w.Parent = p
	-- Name tag in the creature label pill: sized in studs and not AlwaysOnTop, like the pad labels.
	local gui = CreatureLabelView.build()
	CreatureLabelView.applyName(gui, pending.creature, pending.rarity, Config.CreatureLabel.CarryMaxWidth)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.Parent = p
	p.Parent = char
	rec.carry = p
end

local function disconnectAll(rec: Rec)
	for _, c in rec.conns do
		c:Disconnect()
	end
	table.clear(rec.conns)
end

-- Everything a run touched, undone. Safe to call repeatedly and with no character.
local function cleanup(rec: Rec, reason: string)
	local logic = rec.logic
	if RunLogic.isLive(logic) then
		local r = RunLogic.resolve(logic, logic.runId, "aborted")
		if r.ok then
			logic.pending = nil
			toAll(describe(rec, "Resolved"))
		end
	elseif logic.phase == "Charging" then
		RunLogic.cancel(logic)
	end
	destroyCarry(rec)
	disconnectAll(rec)
	rec.recoverAt = nil
	local _, root, hum = parts(rec.player)
	if root and hum and (rec.saved or root.Anchored) then
		unfreeze(rec)
	end
	rec.saved = nil
	if reason ~= "" and RunService:IsStudio() then
		print(("[Spit] run %d cleaned up (%s)"):format(logic.runId, reason))
	end
end

local function watchCharacter(rec: Rec)
	local _, _, hum = parts(rec.player)
	if hum then
		table.insert(rec.conns, hum.Died:Connect(function()
			cleanup(rec, "died")
		end))
	end
end

local function resolveOutcome(rec: Rec, outcome: Types.RunOutcome, result: RunLogic.Settled)
	local state = describe(rec, "Resolved")
	state.outcome = outcome
	local profile = DataService.get(rec.player)
	if outcome == "success" and result.awarded then
		DataService.markDirty(rec.player) -- only a real award dirties the profile
		state.itemId = result.awarded.id
		state.creature = result.awarded.creature
		state.rarity = result.awarded.rarity
		state.income = EconomyMath.itemIncome(result.awarded.rarity, result.awarded.mutation)
	elseif outcome == "captured" then
		state.suggestion = ChaseMath.suggestion(rec.logical, if profile then profile.speedLevel * StoreLogic.speed(profile) else rec.speedLevel)
		state.spare = LaunchMath.physicalSpare(rec.logical, rec.landing, rec.speedLevel)
	end
	destroyCarry(rec)
	toAll(state)
	for _, fn in listeners do
		task.spawn(fn, rec.player, outcome, result.awarded)
	end
	if outcome == "success" then
		unfreeze(rec)
		disconnectAll(rec)
	else
		freeze(rec) -- stay put while the client plays the squash
		rec.recoverAt = now() + Config.Chase.CaptureSeconds
	end
end

-- Returns the runner to the pad and frees them. The shot cooldown is dropped so retry is instant.
local function recoverFromCapture(rec: Rec)
	rec.recoverAt = nil
	disconnectAll(rec)
	local _, root = parts(rec.player)
	if root then
		root.Anchored = false
		local pad = Config.World.PadPosition
		root.CFrame = CFrame.lookAt(pad + Vector3.new(0, 3, 0), pad + Vector3.new(0, 3, 0) + Config.World.Forward)
	end
	unfreeze(rec)
	hooks.clearCooldown(rec.player)
end

local function settle(rec: Rec, outcome: Types.RunOutcome, runnerTime: number?)
	local profile = DataService.get(rec.player)
	if not profile then
		cleanup(rec, "no_profile")
		return
	end
	local logic = rec.logic
	local result: RunLogic.Settled
	if runnerTime then
		result = RunLogic.finish(logic, profile, logic.runId, runnerTime, rec.wallTime)
	else
		result = RunLogic.settle(logic, profile, logic.runId, outcome)
	end
	if not result.ok then
		return -- repeated or late event: the first resolution already won
	end
	resolveOutcome(rec, result.outcome :: Types.RunOutcome, result)
end

-- Authoritative resting place of the frozen runner: on the impact point, facing home. Called on
-- Countdown and Escape entry too, so a server hitch that skips the Reveal glide cannot leave the
-- avatar at the pad.
local function placeAtImpact(rec: Rec)
	local _, root = parts(rec.player)
	if root then
		local at = rec.impact + Vector3.new(0, 3, 0)
		root.CFrame = CFrame.lookAt(at, at - Config.World.Forward)
	end
end

local function enterPhase(rec: Rec, phase: Types.RunPhase)
	if phase == "Reveal" then
		local char, root, hum = parts(rec.player)
		if not char or not root or not hum or hum.Health <= 0 then
			return cleanup(rec, "no_character")
		end
		freeze(rec)
		-- The creature is rolled on impact from the landing-zone rarity (server only).
		local item = rec.item
		if item then
			-- Luck and the Mutation chance (profile upgrades read at launch) act here, on the server.
			local outcome = EconomyMath.rollOutcome(rec.zoneRarity, rec.luckLevel, rec.mutationLevel, rng:NextNumber(), rng:NextNumber(), rng:NextNumber())
			item.rarity = outcome.rarity
			item.mutation = outcome.mutation
			item.creature = ChaseMath.pickCreature(item.rarity, rng:NextNumber())
		end
		makeCarry(rec)
		root.CFrame = CFrame.lookAt(rec.origin + Vector3.new(0, 3, 0), rec.origin + Vector3.new(0, 3, 0) - Config.World.Forward)
		-- Everyone sees the reveal and the wall waiting behind the landing point; it holds until RUN.
		toAll(describe(rec, "Reveal"))
	elseif phase == "Countdown" then
		placeAtImpact(rec)
		toRunner(rec, describe(rec, "Countdown"))
	elseif phase == "Escape" then
		rec.escapeStart = rec.logic.escapeAt
		placeAtImpact(rec)
		rec.prevS, rec.prevT, rec.lastSync = rec.landing, 0, 0
		local _, r0 = parts(rec.player)
		if r0 then
			local p0 = r0.Position
			rec.walker = { x = p0.X, y = p0.Y, z = p0.Z, bucket = ChaseMath.bankCap(rec.runnerSpeed), t = 0 } -- start allowance = the bank cap
			rec.prevS = ChaseMath.alongAlley(p0, home(), Config.World.Forward)
		end
		unfreeze(rec, rec.runnerSpeed) -- WalkSpeed is set by the server; `saved` kept for the final restore
		toAll(describe(rec, "Escape"))
	end
end

local function stepEscape(rec: Rec, t: number)
	local char, root, hum = parts(rec.player)
	if not char or not root or not hum or hum.Health <= 0 then
		return cleanup(rec, "no_character")
	end
	local C = Config.Chase
	local pos = root.Position
	local w = rec.walker
	if not ChaseMath.acceptStep(w, pos.X, pos.Y, pos.Z, t, rec.runnerSpeed) then
		-- Teleport, off-region or faster than WalkSpeed allows: put the avatar back where it was.
		root.CFrame = CFrame.new(w.x, w.y, w.z) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local s = ChaseMath.alongAlley(Vector3.new(w.x, w.y, w.z), home(), Config.World.Forward)
	local crossed = ChaseMath.crossingTime(rec.prevS, rec.prevT, s, t, 0)
	rec.prevS, rec.prevT = s, t
	if crossed then
		return settle(rec, "success", crossed)
	end
	local wallS = ChaseMath.wallPos(rec.wallStart, rec.wallSpeed, t)
	if ChaseMath.isCaught(ChaseMath.gap(wallS, s), rec.wallSpeed, C.TieEpsilon) or t > rec.wallTime + C.TieEpsilon then
		return settle(rec, "captured", nil)
	end
	local clock = now()
	if clock - rec.lastSync >= C.SyncInterval then
		rec.lastSync = clock
		local sync: Types.RunSync = { runId = rec.logic.runId, serverTime = clock, wallS = wallS, runnerS = s }
		Remotes.get("RunSync"):FireClient(rec.player, sync)
	end
end

local function step()
	local clock = now()
	for _, rec in recs do
		if rec.recoverAt and clock >= rec.recoverAt then
			recoverFromCapture(rec)
		end
		for _, phase in RunLogic.advance(rec.logic, clock) do
			enterPhase(rec, phase)
		end
		if rec.logic.phase == "Reveal" then
			-- Cinematic move: the frozen avatar glides from the pad to the impact point.
			local _, root = parts(rec.player)
			if root then
				local a = math.clamp((clock - rec.logic.landAt) / Config.Chase.CinematicSeconds, 0, 1)
				local apex = LaunchMath.apexHeight(rec.landing) * 0.1
				local at = LaunchMath.arcPoint(rec.origin, rec.impact, apex, a * a * (3 - 2 * a)) + Vector3.new(0, 3, 0)
				root.CFrame = CFrame.lookAt(at, at - Config.World.Forward)
			end
		elseif rec.logic.phase == "Escape" then
			stepEscape(rec, clock - rec.escapeStart)
		end
	end
end

function ChaseService.canStart(player: Player): boolean
	local rec = recs[player]
	if not rec then
		return true
	end
	return RunLogic.canBegin(rec.logic) and rec.recoverAt == nil
end

function ChaseService.onCharge(player: Player)
	RunLogic.begin(recFor(player).logic)
end

function ChaseService.onCancel(player: Player)
	local rec = recs[player]
	if rec then
		RunLogic.cancel(rec.logic)
	end
end

export type Shot = {
	landing: number, -- physical landing distance from the safe line along the alley
	logical: number, -- logical landing distance (WorldData maps it to `landing`)
	impact: Vector3,
	origin: Vector3,
	flightTime: number,
}

-- Called by ShotService after a validated release. Rolls the creature, fixes the wall for this
-- run from the landing distance and queues the timeline (Flight -> Reveal -> Countdown -> Escape).
function ChaseService.onLaunch(player: Player, shot: Shot, profile: Types.Profile): string?
	local rec = recs[player]
	if not rec or rec.logic.phase ~= "Charging" then
		return nil
	end
	local rarity = LaunchMath.rarityFor(shot.logical)
	local item: Types.InventoryItem = {
		id = HttpService:GenerateGUID(false),
		creature = "", -- rolled on impact (Reveal)
		rarity = rarity,
		distance = shot.logical,
		acquired = os.time(),
	}
	rec.landing, rec.logical, rec.impact, rec.origin, rec.speedLevel =
		shot.landing, shot.logical, shot.impact, shot.origin, profile.speedLevel * StoreLogic.speed(profile)
	rec.item = item
	rec.zoneRarity, rec.luckLevel, rec.mutationLevel = rarity, (profile.upgrades.Luck or 0) + ProgressionLogic.luckLevels(profile) + bonusLuckLevels(player), (profile.upgrades.Mutation or 0) + bonusLevels(player, { "EventMutation" }, Config.Upgrades.Mutation.Step)
	-- Spit style bonuses (ASK-54; all zero while Config.SpitStyleBonus is off): luck and mutation chance as levels.
	local style = EconomyLogic.styleBonus(profile)
	rec.luckLevel += style.luck / Config.Upgrades.Luck.Step
	rec.mutationLevel += style.mutation / Config.Upgrades.Mutation.Step
	-- Compressed travel with the WalkSpeed soft cap (ChaseMath.runPlan): the run is balanced in logical studs and
	-- played in physical studs; the runner's WalkSpeed and the wall share one cap factor, so the outcome never changes
	-- and the movement budget below (acceptStep) refills at the capped WalkSpeed.
	local plan = ChaseMath.runPlan(shot.logical, shot.landing, rec.speedLevel)
	rec.wallSpeed = plan.wallSpeed
	rec.wallStart = plan.wallStart
	rec.runnerSpeed = plan.runnerSpeed
	rec.wallTime = plan.wallTime
	if style.wallSlow > 0 then -- an Ice-type style slows the wall (ASK-54); its arrival time follows
		rec.wallSpeed = plan.wallSpeed * (1 - style.wallSlow)
		rec.wallTime = ChaseMath.wallCrossTime(plan.wallStart, rec.wallSpeed, 0)
	end
	rec.saved, rec.recoverAt = nil, nil
	RunLogic.launch(rec.logic, item, now(), shot.flightTime)
	disconnectAll(rec)
	watchCharacter(rec) -- death at any point from launch on aborts the run
	return rarity
end

function ChaseService.start(h: Hooks)
	hooks = h
	local function track(p: Player)
		p.CharacterRemoving:Connect(function()
			local rec = recs[p]
			if rec then
				cleanup(rec, "reset")
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, p in Players:GetPlayers() do
		track(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		local rec = recs[p]
		if rec then
			cleanup(rec, "disconnect")
		end
		recs[p] = nil
		claimLimiter:forget(p)
		placeLimiter:forget(p)
	end)
	-- The client's claim proves nothing: it only asks for an immediate re-sample.
	Remotes.get("RunFinishClaim").OnServerEvent:Connect(function(player, runId: any)
		if not claimLimiter:allow(player, os.clock()) or not Util.isFiniteNumber(runId) then
			return
		end
		local rec = recs[player]
		if rec and rec.logic.runId == runId and rec.logic.phase == "Escape" then
			stepEscape(rec, now() - rec.escapeStart)
		end
	end)
	Remotes.get("PlaceCreature").OnServerEvent:Connect(function(player, itemId: any)
		if not placeLimiter:allow(player, os.clock()) then
			return
		end
		local profile = DataService.get(player)
		-- Placement assigns the first free pad on the player's base (Economy owns the pads).
		local r = if profile then EconomyLogic.place(profile, itemId, nil) else { ok = false, reason = "no_profile" }
		local ok = r.ok
		if ok then
			DataService.markDirty(player)
			if hooks.onPlaced then
				hooks.onPlaced(player)
			end
		end
		Remotes.get("PlaceResult"):FireClient(player, itemId, ok, r.reason) -- "base_full" offers Equip best (ASK-54)
	end)
	RunService.Heartbeat:Connect(step)
end

return ChaseService
