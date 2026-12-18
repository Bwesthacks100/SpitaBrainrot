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

local ChaseService = {}

type Saved = { walkSpeed: number, jumpPower: number, jumpHeight: number }

type Rec = {
	player: Player,
	logic: RunLogic.State,
	landing: number,
	impact: Vector3,
	speedLevel: number,
	wallStart: number,
	wallSpeed: number,
	runnerSpeed: number,
	escapeStart: number,
	prevS: number,
	prevT: number,
	lastSync: number,
	saved: Saved?,
	carry: Part?,
	conns: { RBXScriptConnection },
	recoverAt: number?, -- set after a capture: when to return the runner to the pad
}

local recs: { [Player]: Rec } = {}
local claimLimiter = Util.newRateLimiter(Config.Chase.ClaimRateCount, Config.Chase.ClaimRateWindow)
local rng = Random.new()
local hooks: { clearCooldown: (Player) -> () } = { clearCooldown = function() end }

local function now(): number
	return workspace:GetServerTimeNow()
end

local function home(): Vector3
	return Config.World.PadPosition
end

local function recFor(player: Player): Rec
	local r = recs[player]
	if not r then
		r = {
			player = player, logic = RunLogic.new(), landing = 0, impact = Vector3.zero, speedLevel = 0,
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
	local pending = rec.logic.pending
	local rarity = pending and pending.rarity
	local style = rarity and (Config.RarityStyle :: any)[rarity]
	return {
		userId = rec.player.UserId,
		runId = rec.logic.runId,
		phase = phase,
		creature = pending and pending.creature,
		rarity = rarity,
		income = rarity and (Config.Income :: any)[rarity],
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
		hum.WalkSpeed = speed or (s and s.walkSpeed) or Config.Chase.DefaultWalkSpeed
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
	local pending = rec.logic.pending
	if not head or not pending then
		return
	end
	local style = (Config.RarityStyle :: any)[pending.rarity]
	local p = Instance.new("Part")
	p.Name = "CarriedCreature"
	p.Size = Vector3.new(3, 3, 3)
	p.Color = style.Color
	p.Material = Enum.Material.Neon
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = head.CFrame * CFrame.new(0, 3.2, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = head, p
	w.Parent = p
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(180, 30)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = true
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = style.Color
	t.TextStrokeTransparency = 0
	t.Text = pending.creature
	t.Parent = gui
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
		state.creature = result.awarded.creature
		state.rarity = result.awarded.rarity
		state.income = (Config.Income :: any)[result.awarded.rarity]
	elseif outcome == "captured" then
		state.suggestion = ChaseMath.suggestion(rec.landing, if profile then profile.speedLevel else rec.speedLevel)
		state.spare = LaunchMath.spareSeconds(rec.landing, rec.speedLevel)
	end
	destroyCarry(rec)
	toAll(state)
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
		local pad = home()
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
		local wallTime = ChaseMath.wallCrossTime(rec.wallStart, rec.wallSpeed, Config.Chase.FinishTolerance)
		result = RunLogic.finish(logic, profile, logic.runId, runnerTime, wallTime)
	else
		result = RunLogic.settle(logic, profile, logic.runId, outcome)
	end
	if not result.ok then
		return -- repeated or late event: the first resolution already won
	end
	resolveOutcome(rec, result.outcome :: Types.RunOutcome, result)
end

local function enterPhase(rec: Rec, phase: Types.RunPhase)
	if phase == "Reveal" then
		local char, root, hum = parts(rec.player)
		if not char or not root or not hum or hum.Health <= 0 then
			return cleanup(rec, "no_character")
		end
		freeze(rec)
		local at = rec.impact + Vector3.new(0, 3, 0)
		root.CFrame = CFrame.lookAt(at, at - Config.World.Forward) -- face home
		makeCarry(rec)
		toRunner(rec, describe(rec, "Reveal"))
	elseif phase == "Countdown" then
		toRunner(rec, describe(rec, "Countdown"))
	elseif phase == "Escape" then
		rec.escapeStart = rec.logic.escapeAt
		rec.prevS, rec.prevT, rec.lastSync = rec.landing, 0, 0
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
	local s = ChaseMath.alongAlley(root.Position, home(), Config.World.Forward)
	if not Util.isFiniteNumber(s) then
		return cleanup(rec, "bad_position")
	end
	-- Movement validation: the server set WalkSpeed, so progress beyond speed*time+slack is a teleport.
	local minS = ChaseMath.minAllowedS(rec.landing, t, rec.runnerSpeed, C.ProgressSlack)
	if s < minS then
		local pos = root.Position
		local fixed = pos + Config.World.Forward * (minS - s) -- back to the farthest legal point
		root.CFrame = CFrame.new(fixed.X, pos.Y, fixed.Z) * root.CFrame.Rotation
		s = minS
	end
	local crossed = ChaseMath.crossingTime(rec.prevS, rec.prevT, s, t, C.FinishTolerance)
	rec.prevS, rec.prevT = s, t
	if crossed then
		return settle(rec, "success", crossed)
	end
	local wallS = ChaseMath.wallPos(rec.wallStart, rec.wallSpeed, t)
	local wallTime = ChaseMath.wallCrossTime(rec.wallStart, rec.wallSpeed, C.FinishTolerance)
	if ChaseMath.isCaught(ChaseMath.gap(wallS, s), rec.wallSpeed, C.TieEpsilon) or t > wallTime + C.TieEpsilon then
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
		if rec.logic.phase == "Escape" then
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
	landing: number, -- actual landing distance from home along the alley
	impact: Vector3,
	flightTime: number,
}

-- Called by ShotService after a validated release. Rolls the creature, fixes the wall for this
-- run from the landing distance and queues the timeline (Flight -> Reveal -> Countdown -> Escape).
function ChaseService.onLaunch(player: Player, shot: Shot, profile: Types.Profile): string?
	local rec = recs[player]
	if not rec or rec.logic.phase ~= "Charging" then
		return nil
	end
	local rarity = LaunchMath.rarityFor(shot.landing)
	local item: Types.InventoryItem = {
		id = HttpService:GenerateGUID(false),
		creature = ChaseMath.pickCreature(rarity, rng:NextNumber()),
		rarity = rarity,
		distance = shot.landing,
		acquired = os.time(),
	}
	rec.landing, rec.impact, rec.speedLevel = shot.landing, shot.impact, profile.speedLevel
	rec.wallSpeed = ChaseMath.wallSpeed(shot.landing)
	rec.wallStart = ChaseMath.wallStart(shot.landing)
	rec.runnerSpeed = LaunchMath.runnerSpeed(profile.speedLevel)
	rec.saved, rec.recoverAt = nil, nil
	RunLogic.launch(rec.logic, item, now(), shot.flightTime)
	disconnectAll(rec)
	watchCharacter(rec) -- death at any point from launch on aborts the run
	return rarity
end

function ChaseService.start(h: { clearCooldown: (Player) -> () })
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
	RunService.Heartbeat:Connect(step)
end

return ChaseService
