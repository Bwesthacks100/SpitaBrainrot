--!strict
-- Pure per-player run state machine and the one place an inventory award can happen.
-- Idle -> Charging -> Flight -> Reveal -> Countdown -> Escape -> Resolved. The first resolution of
-- a run wins; every later finish / capture / abort event for it does nothing.
-- ChaseService wires this to the game; tests/node/mirror.js mirrors it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local Types = require(Shared:WaitForChild("Types"))
local ProgressionLogic = require(script.Parent:WaitForChild("ProgressionLogic"))
local SocialLogic = require(script.Parent:WaitForChild("SocialLogic"))

export type State = {
	phase: Types.RunPhase,
	runId: number,
	nextRunId: number,
	pending: Types.InventoryItem?,
	outcome: Types.RunOutcome?,
	landAt: number,
	revealEnd: number,
	escapeAt: number,
}

local RunLogic = {}

function RunLogic.new(): State
	return { phase = "Idle", runId = 0, nextRunId = 1, pending = nil, outcome = nil, landAt = 0, revealEnd = 0, escapeAt = 0 }
end

-- Legal edges. "aborted" resolution is handled separately (any live phase -> Resolved).
local NEXT: { [string]: { [string]: boolean } } = {
	Idle = { Charging = true },
	Charging = { Idle = true, Flight = true },
	Flight = { Reveal = true },
	Reveal = { Countdown = true },
	Countdown = { Escape = true },
	Escape = { Resolved = true },
	Resolved = { Charging = true, Idle = true },
}

function RunLogic.canMove(from: Types.RunPhase, to: Types.RunPhase): boolean
	local row = NEXT[from]
	return row ~= nil and row[to] == true
end

function RunLogic.isLive(s: State): boolean
	local p = s.phase
	return p == "Flight" or p == "Reveal" or p == "Countdown" or p == "Escape"
end

function RunLogic.canBegin(s: State): boolean
	return RunLogic.canMove(s.phase, "Charging")
end

export type Begun = { ok: boolean, runId: number?, reason: string? }

-- A new charge starts a new run with a new run ID.
function RunLogic.begin(s: State): Begun
	if not RunLogic.canBegin(s) then
		return { ok = false, reason = "busy" }
	end
	s.phase = "Charging"
	s.runId = s.nextRunId
	s.nextRunId += 1
	s.pending = nil
	s.outcome = nil
	return { ok = true, runId = s.runId }
end

-- Cancel or rejected release: Charging -> Idle. Nothing else is touched.
function RunLogic.cancel(s: State): boolean
	if s.phase ~= "Charging" then
		return false
	end
	s.phase = "Idle"
	return true
end

function RunLogic.launch(s: State, pending: Types.InventoryItem, now: number, flightTime: number): boolean
	if not RunLogic.canMove(s.phase, "Flight") then
		return false
	end
	s.phase = "Flight"
	s.pending = pending
	s.landAt = now + flightTime
	s.revealEnd = s.landAt + Config.Chase.RevealSeconds
	s.escapeAt = s.revealEnd + Config.Chase.CountdownSeconds
	return true
end

-- Timed transitions Flight -> Reveal -> Countdown -> Escape. Returns every phase entered, in
-- order, so a long frame cannot skip an entry action. Deadlines are fixed, so RUN happens at
-- `escapeAt` no matter when the step runs.
function RunLogic.advance(s: State, now: number): { Types.RunPhase }
	local entered: { Types.RunPhase } = {}
	while true do
		if s.phase == "Flight" and now >= s.landAt then
			s.phase = "Reveal"
		elseif s.phase == "Reveal" and now >= s.revealEnd then
			s.phase = "Countdown"
		elseif s.phase == "Countdown" and now >= s.escapeAt then
			s.phase = "Escape"
		else
			break
		end
		table.insert(entered, s.phase)
	end
	return entered
end

export type Resolution = { ok: boolean, reason: string?, outcome: Types.RunOutcome? }

-- Resolves the run once. success / captured only from Escape; aborted from any live phase.
-- A stale runId, a run already resolved or a run not yet escaping is rejected.
function RunLogic.resolve(s: State, runId: number, outcome: Types.RunOutcome): Resolution
	if runId ~= s.runId then
		return { ok = false, reason = "stale_run" }
	end
	if s.phase == "Resolved" then
		return { ok = false, reason = "already_resolved" }
	end
	if outcome == "aborted" then
		if not RunLogic.isLive(s) then
			return { ok = false, reason = "not_live" }
		end
	elseif s.phase ~= "Escape" then
		return { ok = false, reason = "not_escaping" }
	end
	s.phase = "Resolved"
	s.outcome = outcome
	return { ok = true, outcome = outcome }
end

export type Settled = { ok: boolean, reason: string?, outcome: Types.RunOutcome?, awarded: Types.InventoryItem? }

local function hasItem(profile: Types.Profile, id: string): boolean
	for _, item in profile.inventory do
		if item.id == id then
			return true
		end
	end
	return false
end

-- Resolve and apply the reward. Only "success" moves the pending creature into the inventory,
-- once; any outcome clears the pending reward and touches nothing else the player owns.
function RunLogic.settle(s: State, profile: Types.Profile, runId: number, outcome: Types.RunOutcome): Settled
	local r = RunLogic.resolve(s, runId, outcome)
	if not r.ok then
		return { ok = false, reason = r.reason }
	end
	local pending = s.pending
	s.pending = nil
	local awarded: Types.InventoryItem? = nil
	if outcome == "success" and pending and not hasItem(profile, pending.id) then
		table.insert(profile.inventory, pending)
		ProgressionLogic.discover(profile, pending, os.time()) -- the index keeps it even after a sale
		awarded = pending
	end
	SocialLogic.noteRun(profile, outcome, awarded) -- escapes, capture streak and the longest brought-home spit
	return { ok = true, outcome = outcome, awarded = awarded }
end

-- Finish event: the server's own crossing time against the wall's. A tie goes to the runner.
function RunLogic.finish(s: State, profile: Types.Profile, runId: number, runnerTime: number, wallTime: number): Settled
	if s.phase ~= "Escape" and s.phase ~= "Resolved" then
		return { ok = false, reason = "not_escaping" }
	end
	return RunLogic.settle(s, profile, runId, ChaseMath.decide(runnerTime, wallTime, Config.Chase.TieEpsilon))
end

-- Placement option: marks one owned item as chosen for display (Economy builds on this).
-- Unknown ids and repeats change nothing.
function RunLogic.place(profile: Types.Profile, itemId: any): boolean
	if type(itemId) ~= "string" then
		return false
	end
	for _, item in profile.inventory do
		if item.id == itemId then
			if item.placed then
				return false
			end
			item.placed = true
			return true
		end
	end
	return false
end

return RunLogic
