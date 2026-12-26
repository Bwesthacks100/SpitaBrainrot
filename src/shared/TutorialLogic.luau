--!strict
-- First-run guide as pure data and rules. The client observes the facts below (it never decides
-- anything the server owns) and the server only stores how far the guide got, one step at a time.
-- tests/node/uimirror.js mirrors this file.

local TutorialLogic = {}

export type Step = { id: string, title: string, text: string, target: string }
export type State = { stage: number, done: boolean, skipped: boolean }
export type Facts = {
	onPad: boolean,
	shot: boolean,
	won: boolean,
	placed: boolean,
	collected: boolean,
	treadmill: boolean,
	trainer: boolean,
	speedShop: boolean,
	spitShop: boolean,
}

-- Order (ASK-54): spit -> collect -> treadmill -> spit trainer -> Speed shop -> Spit shop.
-- `target` names what the arrows point at: Pad (launch pad), Charge (the charge meter on screen),
-- Line (safe line), BasePad (a free pad of your base), Collect (your Collect All), Treadmill / Trainer (your
-- treadmill / spit platform behind the base), SpeedShop / SpitShop (the lobby shop counters).
TutorialLogic.steps = {
	{ id = "pad", title = "Walk to the launch pad", text = "Follow the arrows from your base to the glowing pad.", target = "Pad" },
	{ id = "charge", title = "Hold to charge, release to spit", text = "Hold the mouse button, screen or right trigger, then let go on a bright colour. A short spit is the safer one: you land close to home, the run is short and the wall is slow. A far spit finds better creatures but the wall is faster.", target = "Charge" },
	{ id = "run", title = "Run home!", text = "Your creature is grabbed where you land. Run back across the safe line before the wall catches you.", target = "Line" },
	{ id = "place", title = "Put it on a pad", text = "Open Inventory (or use the placement button after the run) and place your creature on a pad at your base.", target = "BasePad" },
	{ id = "collect", title = "Collect your cash", text = "Placed creatures earn money all the time. Walk over a pad or press Collect All.", target = "Collect" },
	{ id = "treadmill", title = "Run on your treadmill", text = "Behind your base: stand on your treadmill to train speed. More speed outruns the wall.", target = "Treadmill" },
	{ id = "trainer", title = "Hit your spit trainer", text = "Stand on your spit platform, hold the button and let go on a bright colour to train power. More power spits further.", target = "Trainer" },
	{ id = "speedshop", title = "Visit the Speed shop", text = "The Running Speed shop in the lobby sells better treadmill tiers for cash.", target = "SpeedShop" },
	{ id = "spitshop", title = "Visit the Spit shop", text = "The Spit Power shop next to it sells better spit platform tiers for cash.", target = "SpitShop" },
} :: { Step }

function TutorialLogic.default(): State
	return { stage = 1, done = false, skipped = false }
end

-- Sanitises whatever a saved profile holds.
function TutorialLogic.clean(raw: any): State
	local s = TutorialLogic.default()
	if type(raw) ~= "table" then
		return s
	end
	if type(raw.stage) == "number" and raw.stage == raw.stage and raw.stage >= 1 and raw.stage <= #TutorialLogic.steps + 1 then
		s.stage = math.floor(raw.stage)
	end
	s.skipped = raw.skipped == true
	s.done = raw.done == true or s.stage > #TutorialLogic.steps
	return s
end

-- The step the facts say the player is on: the first one not yet satisfied (steps are in order).
function TutorialLogic.stageFor(f: Facts): number
	local met = { f.onPad or f.shot, f.shot, f.won, f.placed, f.collected, f.treadmill, f.trainer, f.speedShop, f.spitShop }
	for i, ok in met do
		if not ok then
			return i
		end
	end
	return #TutorialLogic.steps + 1
end

-- Server rule: the guide moves forward one step at a time, never back, never after it is done.
function TutorialLogic.advance(s: State, stage: any): (boolean, string?)
	if s.done then
		return false, "done"
	end
	if type(stage) ~= "number" or stage ~= math.floor(stage) then
		return false, "bad_stage"
	end
	if stage ~= s.stage + 1 then
		return false, "out_of_order"
	end
	s.stage = stage
	if stage > #TutorialLogic.steps then
		s.done = true
	end
	return true, nil
end

-- Which stage the client should ask the server for now (or nil). The server accepts one step at a
-- time, so after each acknowledgement the next satisfied stage is requested until the saved stage
-- catches the observed facts. A request that got no answer (dropped or throttled) is repeated after
-- `retry` seconds. `pending` / `sentAt` describe the last request.
function TutorialLogic.nextRequest(s: State, f: Facts, pending: number, sentAt: number, now: number, retry: number): number?
	if s.done or TutorialLogic.stageFor(f) <= s.stage then
		return nil
	end
	local nextStage = s.stage + 1
	if pending == nextStage and now - sentAt < retry then
		return nil
	end
	return nextStage
end

function TutorialLogic.skip(s: State)
	s.done, s.skipped = true, true
end

function TutorialLogic.restart(s: State)
	s.stage, s.done, s.skipped = 1, false, false
end

-- A profile that already has progress never sees the guide (used by the v4 migration).
function TutorialLogic.forVeteran(): State
	return { stage = #TutorialLogic.steps + 1, done = true, skipped = false }
end

return TutorialLogic
