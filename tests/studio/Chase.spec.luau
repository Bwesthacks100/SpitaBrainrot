--!strict
-- Studio only: tests/ is not Rojo-mapped. Paste into a temporary ModuleScript under
-- ServerScriptService, then in the command bar: require(game.ServerScriptService.ChaseSpec)()
-- Returns the number of failures. Mirrors tests/node/run.js (Chase, Banking, migration) against the
-- REAL Luau modules. STATUS: not yet run (no Studio session available); see state/TESTS.md P-010.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local ChaseMath = require(RS.Shared.ChaseMath)
local LaunchMath = require(RS.Shared.LaunchMath)
local WorldData = require(RS.Shared.WorldData)
local RunLogic = require(SSS.Server.RunLogic)
local DataService = require(SSS.Server.DataService)
local ShotLogic = require(SSS.Server.ShotLogic)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local function item(id: string)
		return { id = id, creature = "Toasty Toado", rarity = "Common", distance = 54, acquired = 0 }
	end
	local function profile(): any
		return { inventory = {}, money = 0 }
	end
	local function escape(id: string): RunLogic.State
		local s = RunLogic.new()
		RunLogic.begin(s)
		RunLogic.launch(s, item(id), 0, 1.5)
		RunLogic.advance(s, 1000)
		return s
	end
	local eps = Config.Chase.TieEpsilon

	-- Chase maths
	check("same distance, same wall speed regardless of speed level", ChaseMath.wallSpeed(120) == LaunchMath.wallSpeed(120))
	check("longer shot, faster wall", ChaseMath.wallSpeed(250) > ChaseMath.wallSpeed(40))
	check("wall start = landing + lead", math.abs(ChaseMath.wallStart(250) - (250 + 30)) < 1e-9)
	check("wall cross time D=250", math.abs(ChaseMath.wallCrossTime(ChaseMath.wallStart(250), ChaseMath.wallSpeed(250), 0) - 8.75) < 1e-9)
	check("crossing time interpolates", math.abs((ChaseMath.crossingTime(10, 0, 0, 1, 5) :: number) - 0.5) < 1e-9)
	check("tie goes to runner", ChaseMath.decide(5, 5, eps) == "success" and ChaseMath.decide(5 + eps, 5, eps) == "success")
	check("one frame late loses", ChaseMath.decide(5 + eps * 1.01, 5, eps) == "captured")
	check("every rarity has creatures and income", (function()
		for _, r in Config.Rarity do
			if #(Config.Creatures :: any)[r.Name] < 3 or (Config.Income :: any)[r.Name] == nil then
				return false
			end
		end
		return true
	end)())

	-- WalkSpeed soft cap (ASK-47): exact to the knee, never past WalkMax, the wall shares the factor, outcomes unchanged
	local W = Config.WalkCap
	check("walk curve", LaunchMath.walkSpeed(0) == W.WalkMin and LaunchMath.walkSpeed(40) == 40 and LaunchMath.walkSpeed(W.WalkKnee) == W.WalkKnee and LaunchMath.walkSpeed(1e6) <= W.WalkMax and LaunchMath.walkSpeed(4820) > W.WalkMax - 0.1)
	local fair = true
	for _, level in { 0, 13, 138, 710, 1781, 2400 } do
		for _, d in { 40, 250, 500, 2000, 12500, 50000, 90000 } do
			local landing = WorldData.localDistance(d)
			local plan = ChaseMath.runPlan(d, landing, level)
			local logical = ChaseMath.decide(d / LaunchMath.runnerSpeed(level), ChaseMath.wallStart(d) / ChaseMath.wallSpeed(d), eps)
			local physical = ChaseMath.decide(landing / plan.runnerSpeed, plan.wallTime, eps)
			if logical ~= physical or plan.runnerSpeed > W.WalkMax + 1e-9 or plan.runnerSpeed < W.WalkMin - 1e-9 or math.sign(plan.spare) ~= math.sign(LaunchMath.spareSeconds(d, level)) then
				fair = false
			end
		end
	end
	check("capped runs keep every logical outcome and stay inside the WalkSpeed band", fair)
	check("risk uses the physical spare", math.abs(LaunchMath.physicalSpare(500, 500, 2400) - LaunchMath.spareSeconds(500, 2400) / LaunchMath.capFactor(500, 500, 2400)) < 1e-9 and LaunchMath.capFactor(500, 500, 2400) < 1)

	-- Banking
	local s, p = escape("a"), profile()
	check("win awards one", RunLogic.finish(s, p, s.runId, 4, 5).ok and #p.inventory == 1)
	local again = true
	for _ = 1, 10 do
		again = again and not RunLogic.finish(s, p, s.runId, 4, 5).ok
	end
	check("repeated finish does nothing", again and #p.inventory == 1)
	s, p = escape("b"), profile()
	check("loss awards none", RunLogic.finish(s, p, s.runId, 6, 5).outcome == "captured" and #p.inventory == 0)
	s, p = escape("c"), profile()
	check("tie awards runner once", RunLogic.finish(s, p, s.runId, 5, 5).outcome == "success" and #p.inventory == 1)
	s, p = RunLogic.new(), profile()
	RunLogic.begin(s)
	RunLogic.launch(s, item("d"), 0, 1)
	RunLogic.advance(s, 1.1)
	check("reset during reveal aborts", RunLogic.settle(s, p, s.runId, "aborted").ok and #p.inventory == 0 and s.pending == nil)
	check("abort is idempotent and a new run can begin", not RunLogic.settle(s, p, s.runId, "aborted").ok and RunLogic.begin(s).ok)
	s, p = escape("e"), profile()
	RunLogic.settle(s, p, s.runId, "aborted")
	check("disconnect in chase then late finish awards nothing", not RunLogic.finish(s, p, s.runId, 1, 5).ok and #p.inventory == 0)
	s, p = escape("f"), profile()
	check("stale run id rejected", RunLogic.finish(s, p, s.runId + 1, 1, 5).reason == "stale_run")
	local st = ShotLogic.newState()
	ShotLogic.begin(st, 0, true)
	ShotLogic.release(st, 1, 1, true, 10, 0)
	ShotLogic.clearCooldown(st)
	check("retry skips cooldown", ShotLogic.begin(st, 1.5, true).ok)

	-- Movement validation and placement
	local w = { x = 0, y = 3, z = 0, bucket = 0, t = 0 }
	check("idle then teleport refused", ChaseMath.acceptStep(w, 0, 3, 0, 5, 20) and not ChaseMath.acceptStep(w, 0, 3, -(ChaseMath.bankCap(20) + 1), 5.001, 20))
	check("off-world refused", not ChaseMath.acceptStep(w, 10000, 3, 0, 5.002, 20) and not ChaseMath.acceptStep(w, 0, 10000, 0, 5.003, 20))
	local pp = profile()
	table.insert(pp.inventory, item("pl"))
	check("placement marks once", RunLogic.place(pp, "pl") and not RunLogic.place(pp, "pl") and not RunLogic.place(pp, 5))
	check("home is the safe line", ChaseMath.home().Z == Config.World.SafeLineZ)

	-- Migration
	local v1: any = { version = 1, money = 500, power = 14, speedLevel = 3, bestDistance = 99, settings = { reducedCameraMotion = true }, lastLogout = 5 }
	local m: any = DataService.migrate(v1)
	check("v1 migrates with empty inventory and keeps fields", m ~= nil and #m.inventory == 0 and m.money == 500 and m.power == 14 and m.version == Config.Data.Version)
	local keep: any = DataService.migrate({ version = 1, inventory = { item("keep") } })
	check("migration keeps an existing inventory", keep ~= nil and #keep.inventory == 1 and keep.inventory[1].id == "keep")
	return failures
end
