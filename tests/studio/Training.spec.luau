--!strict
-- Studio only (npm run build:place adds it as ServerScriptService.TrainingSpec): require(game.ServerScriptService.TrainingSpec)()
-- -> number of failures. The training tracks (ASK-47) against the REAL Luau modules: tier rows, a treadmill tick and a
-- platform hit, tier purchases, the caps, the rebirth multiplier, save v8 and the cash shop refusing Power and Speed.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local TrainingMath = require(RS.Shared.TrainingMath)
local TrainingLogic = require(SSS.Server.TrainingLogic)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local DataService = require(SSS.Server.DataService)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-9)
	end

	-- Rows
	local rowsOk = #Config.Treadmill.Tiers == 20 and #Config.SpitPlatform.Tiers == 20
	for _, track in TrainingMath.tracks do
		for i = 2, 20 do
			local a, b = TrainingMath.row(track, i - 1), TrainingMath.row(track, i)
			if not (b.CashCost == math.floor(1000 * 3.2 ^ (i - 2)) and TrainingMath.requirement(track, b) > TrainingMath.requirement(track, a) and b.Look == math.ceil(i / 5) and b.Grade == (i - 1) % 5 + 1) then
				rowsOk = false
			end
		end
	end
	check("20 rows per track, x3.2 costs from $1,000, rising requirements, four looks of five grades", rowsOk)

	-- A tick and a hit
	local p: any = DataService.defaultProfile()
	check("new profile starts on tier 1 of both tracks", p.treadmillTier == 1 and p.spitPlatformTier == 1)
	check("one tick adds the tier's gain", near(TrainingLogic.tick(p), 1) and near(p.speedLevel, 1))
	local weak = TrainingLogic.hit(p, 0.2, 0)
	check("a Weak hit adds 2 x 0.7", weak.ok and weak.tier == "Weak" and near(weak.added, 1.4))
	local sp = TrainingLogic.hit(p, 0.99, 0)
	check("a Super Perfect hit adds 2 x 1.35 x the platform bonus", sp.tier == "SuperPerfect" and near(sp.added, 2 * 1.35 * Config.Training.SuperPerfectBonus))
	check("bad holds refused", TrainingLogic.hit(p, 0.05, 0).reason == "too_short" and TrainingLogic.hit(p, 11, 0).reason == "timeout" and TrainingLogic.hit(p, 0 / 0, 0).reason == "too_short")
	check("the top platform tier widens Super Perfect for hits only", TrainingMath.hitTier(0.94, 20) == "SuperPerfect" and TrainingMath.hitTier(0.94, 1) == "Perfect")
	check("assist is added to the meter like a shot", TrainingLogic.hit(p, 0.92, 0.05).tier == "SuperPerfect" and TrainingLogic.hit(p, 0.92, 0).tier == "Perfect")

	-- Purchases
	local q: any = DataService.defaultProfile()
	q.money = 1e15
	check("tier 2 needs training first", TrainingLogic.buyTier(q, "SpitPlatform").reason == "needs_training" and q.money == 1e15)
	q.power = TrainingMath.row("SpitPlatform", 2).MinPowerRequirement
	local b = TrainingLogic.buyTier(q, "SpitPlatform")
	check("then it costs its price once", b.ok and b.tier == 2 and q.spitPlatformTier == 2 and q.money == 1e15 - 1000)
	check("unknown and junk tracks refused", TrainingLogic.buyTier(q, "Nope").reason == "bad_track" and TrainingLogic.buyTier(q, 5).reason == "bad_track" and TrainingLogic.buyTier(q, nil).reason == "bad_track")
	q.money = 999
	q.speedLevel = 5
	check("unaffordable refused without spending", TrainingLogic.buyTier(q, "Treadmill").reason == "unaffordable" and q.money == 999)
	q.treadmillTier, q.speedLevel, q.money = 20, 2400, 1e15
	check("the last tier is final", TrainingLogic.buyTier(q, "Treadmill").reason == "max_level" and q.money == 1e15)

	-- Caps and the rebirth multiplier
	local c: any = DataService.defaultProfile()
	c.speedLevel, c.power = 2399.5, 4409
	TrainingLogic.tick(c)
	TrainingLogic.hit(c, 0.99, 0)
	check("stats stop at 2,400 and 4,410", c.speedLevel == Config.Training.MaxSpeedLevel and c.power == Config.Training.MaxPower and TrainingLogic.tick(c) == 0)
	c.progression.rebirths = 2
	check("rebirths multiply training", near(TrainingMath.tickGain(1, 2), 1.5) and near(TrainingMath.hitGain(1, "Great", 2), 3))
	check("snapshot reports both tracks", TrainingLogic.snapshot(c).Treadmill.tier == 1 and TrainingLogic.snapshot(c).SpitPlatform.cap == 4410 and TrainingLogic.snapshot(c).rebirths == 2)

	-- Save v8 and the cash shop
	local m: any = DataService.migrate({ version = 7, money = 5, power = 300, speedLevel = 150, inventory = {}, upgrades = { Power = 40, Speed = 30 } })
	check("v7 -> v8 keeps the stats and starts on the qualified tiers", m.version == 8 and m.power == 300 and m.speedLevel == 150 and m.spitPlatformTier == 8 and m.treadmillTier == 8 and m.upgrades.Power == 40)
	local veteran: any = DataService.migrate({ version = 7, power = 4414, speedLevel = 2404, upgrades = { Power = 200, Speed = 150 } })
	local hit = TrainingLogic.hit(veteran, 0.99, 0)
	local tick = TrainingLogic.tick(veteran)
	check("a migrated veteran keeps above-cap power after a hit", veteran.spitPlatformTier == 20 and hit.ok and hit.added == 0 and hit.total == 4414 and veteran.power == 4414)
	check("a migrated veteran keeps above-cap speed after a tick", veteran.treadmillTier == 20 and tick == 0 and veteran.speedLevel == 2404)
	local junk: any = DataService.migrate({ version = 8, treadmillTier = 99, spitPlatformTier = -3 })
	check("junk tiers are cleaned", junk.treadmillTier == 20 and junk.spitPlatformTier == 1)
	local e: any = DataService.defaultProfile()
	e.money = 1e9
	check("the cash shop no longer sells Power or Speed", EconomyLogic.buyUpgrade(e, "Power", 1).reason == "bad_kind" and EconomyLogic.buyUpgrade(e, "Speed", "MAX").reason == "bad_kind" and e.money == 1e9)
	return failures
end
