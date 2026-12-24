--!strict
-- Studio only (npm run build:place adds it as ProgressionSpec): require(ServerScriptService.ProgressionSpec)().
-- Runs the REAL ProgressionLogic / ProgressionMath / DataService against profiles, including a save,
-- rejoin and replay round trip through a JSON-serialising backend. Returns the failure count.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local EconomyMath = require(RS.Shared.EconomyMath)
local ProgressionMath = require(RS.Shared.ProgressionMath)
local TrainingMath = require(RS.Shared.TrainingMath)
local WorldData = require(RS.Shared.WorldData)
local CreatureModel = require(RS.Shared.CreatureModel)
local DataService = require(SSS.Server.DataService)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local ProgressionLogic = require(SSS.Server.ProgressionLogic)
local BonusLogic = require(SSS.Server.BonusLogic)

return function(): number
	-- Neutral event multipliers while the spec runs; the live values come back before it returns.
	local liveBonus = BonusLogic.snapshot()
	BonusLogic.clear()
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local n = 0
	local function ctx(fault: (() -> ())?): ProgressionLogic.Ctx
		return { now = 1000, newId = function()
			n += 1
			return "id" .. n
		end, fault = fault }
	end
	local function item(id: string, rarity: string, extra: any?): any
		local it: any = { id = id, creature = "Turbo Turtello", rarity = rarity, distance = 10, acquired = 1 }
		for k, v in extra or {} do
			it[k] = v
		end
		return it
	end
	local function same(x: any, y: any): boolean
		if type(x) == "table" and type(y) == "table" then
			for k, v in x do
				if not same(v, y[k]) then
					return false
				end
			end
			for k in y do
				if x[k] == nil then
					return false
				end
			end
			return true
		end
		return x == y
	end
	local function rich(): any
		local p: any = DataService.defaultProfile()
		p.money, p.power, p.speedLevel, p.baseLevel, p.bestDistance, p.spit = 1e13, 77, 9, 3, 5000, "fire"
		p.upgrades = { Power = 30, Speed = 20, Base = 2, Luck = 3 }
		p.padCash = { ["1"] = 55 }
		p.offline.pending = 999
		p.treadmillTier, p.spitPlatformTier = 6, 7
		-- e1 is an exclusive on pad 1 (kept by a rebirth); z12 is the Zone 12 catch the rebirth goal needs (ASK-47).
		p.inventory = { item("e1", "Epic", { placed = true, exclusive = true }), item("c1", "Common", { favorite = true }), item("z12", "Transcendent", { distance = 60000 }) }
		p.placements = { ["1"] = "e1", ["2"] = "c1" }
		p.passes, p.achievements, p.cosmetics = { vip = true }, { first = 1 }, { hat = "red" }
		return p
	end
	local function copy(t: any): any
		return HttpService:JSONDecode(HttpService:JSONEncode(t))
	end

	check("default profile has progression and an empty index", DataService.defaultProfile().progression.rebirths == 0 and next(DataService.defaultProfile().discovered) == nil and Config.Data.Version >= 4)
	check("goals grow and need a Zone 12 catch", ProgressionMath.rebirthMoney(1) > ProgressionMath.rebirthMoney(0) and ProgressionMath.rebirthZone().theme == "Infinity Realm" and ProgressionMath.rebirthZone().lower == 50000)

	local p = rich()
	local before = copy(p)
	local pv, lossIds = ProgressionLogic.rebirthPreview(p)
	check("preview is read only and lists losses", pv.ok and pv.lose.padCash == 55 and pv.lose.power == 77 and pv.lose.creatures == 2 and pv.lose.treadmillTier == 6 and same(copy(p), before))
	for _, change in { "addition", "replacement", "removal" } do
		local q = rich()
		local _, ids = ProgressionLogic.rebirthPreview(q)
		if change == "addition" then
			table.insert(q.inventory, item("new", "Common"))
		elseif change == "replacement" then
			q.inventory[2] = item("new", "Common")
		else
			table.remove(q.inventory, 2)
		end
		local unchanged = copy(q)
		local stale = ProgressionLogic.rebirth(q, "stale", ctx(), ids)
		check("inventory " .. change .. " requires a fresh preview", stale.reason == "inventory_changed" and same(copy(q), unchanged))
		local _, fresh = ProgressionLogic.rebirthPreview(q)
		check("fresh preview after " .. change .. " works", ProgressionLogic.rebirth(q, "fresh", ctx(), fresh).ok)
	end
	local reordered = rich()
	local _, original = ProgressionLogic.rebirthPreview(reordered)
	reordered.inventory[2], reordered.inventory[3] = reordered.inventory[3], reordered.inventory[2]
	table.insert(reordered.inventory, item("newEx", "Epic", { exclusive = true }))
	check("reordering and new exclusives leave losses unchanged", ProgressionLogic.rebirth(reordered, "order", ctx(), original).ok and reordered.inventory[2].id == "newEx")
	local r = ProgressionLogic.rebirth(p, "t1", ctx(), lossIds)
	check("rebirth resets the listed fields", r.ok and p.money == 0 and next(p.padCash) == nil and p.offline.pending == 0 and p.power == Config.Balance.StartPower and p.speedLevel == 0 and p.upgrades.Power == nil and p.upgrades.Speed == nil and p.treadmillTier == 1 and p.spitPlatformTier == 1)
	check("rebirth resets creatures but keeps exclusives and their pads", #p.inventory == 2 and p.inventory[1].id == "e1" and p.placements["1"] == "e1" and p.placements["2"] == nil and p.discovered ~= nil)
	check("rebirth keeps the protected parts", p.baseLevel == 3 and p.upgrades.Base == 2 and p.spit == "fire" and p.bestDistance == 5000 and p.passes.vip == true and p.achievements.first == 1 and p.cosmetics.hat == "red")
	check("exclusive granted once and discovered", p.inventory[2].exclusive == true and p.discovered.rebirth_rooster ~= nil and p.progression.claimed.rebirth_rooster == true)
	local locked = rich()
	locked.inventory[3].reserved = "txn"
	local lockedBefore = copy(locked)
	check("a creature held by a trade blocks the rebirth", ProgressionLogic.rebirth(locked, "tl", ctx(), lossIds).reason == "trade_locked" and ProgressionLogic.rebirthPreview(locked).reason == "trade_locked" and same(copy(locked), lockedBefore))
	local after = copy(p)
	check("replay refused, profile unchanged", ProgressionLogic.rebirth(p, "t1", ctx(), lossIds).reason == "repeat" and same(copy(p), after))
	local p2 = rich()
	local snapshot = copy(p2)
	local rf = ProgressionLogic.rebirth(p2, "tf", ctx(function()
		error("boom")
	end), lossIds)
	check("failed rebirth rolls back completely", not rf.ok and rf.reason == "failed" and same(copy(p2), snapshot))
	check("income multiplier applies to pads", math.abs(EconomyLogic.padRate(p, 1) - EconomyMath.itemIncome("Epic", nil) * (1 + Config.Progression.IncomePerRebirth)) < 1e-6 and ProgressionLogic.luckLevels(p) == Config.Progression.LuckLevelsPerRebirth)
	check("training multiplier from the rebirth", TrainingMath.multiplier(p.progression.rebirths) == 1 + Config.Progression.TrainingPerRebirth)

	-- machine
	local m = rich()
	m.money = 1e9
	table.insert(m.inventory, item("r1", "Rare"))
	local mr = ProgressionLogic.machine(m, "r1", 0.5, ctx())
	check("machine upgrades and discovers", mr.ok and mr.outcome == "upgraded" and m.inventory[4].mutation == mr.rolled and m.discovered.turbo_turtello.mutations[mr.rolled] == true)
	local mb = copy(m)
	check("machine failure restores money and creature", ProgressionLogic.machine(m, "r1", 0.5, ctx(function()
		error("x")
	end)).reason == "failed" and same(copy(m), mb))
	check("machine rejects bad rolls", ProgressionLogic.machine(m, "r1", 1, ctx()).reason == "bad_roll" and ProgressionLogic.machine(m, "zz", 0.5, ctx()).reason == "unknown_item")
	local odds = ProgressionMath.machineOdds()
	local total = 0
	for _, o in odds do
		total += o.chance
	end
	check("machine odds are normalised", math.abs(total - 1) < 1e-9 and ProgressionMath.machineRoll(0) == nil and ProgressionMath.machineRoll(Config.Progression.MachineFailChance) == "Golden")

	-- fusion
	local f = rich()
	f.inventory, f.placements = { item("t1", "Rare"), item("t2", "Rare"), item("t3", "Rare"), item("t4", "Rare") }, {}
	local fb = copy(f)
	local plan = ProgressionLogic.fusePlan(f, { "t1", "t2", "t3" })
	check("fusion preview is read only", plan.ok and plan.to == "Golden" and same(copy(f), fb))
	local ff = ProgressionLogic.fuse(f, { "t1", "t2", "t3" }, "x1", ctx(function()
		error("boom")
	end))
	check("failed fusion restores inputs", ff.reason == "failed" and same(copy(f), fb))
	local fr = ProgressionLogic.fuse(f, { "t1", "t2", "t3" }, "x1", ctx())
	check("fusion commits once", fr.ok and #f.inventory == 2 and f.inventory[2].mutation == "Golden" and ProgressionLogic.fuse(f, { "t1", "t2", "t3" }, "x1", ctx()).reason == "repeat")
	check("fusion protects favourites", (function()
		f.inventory[1].favorite = true
		local ok = ProgressionLogic.fusePlan(f, { "t4", "t4", "t4" }).reason == "favorite"
		f.inventory[1].favorite = nil
		return ok
	end)())
	check("fusion refuses duplicates", ProgressionLogic.fusePlan(f, { "t4", "t4", "t4" }).reason == "duplicate" and ProgressionLogic.fusePlan(f, { "t4", "t5", "t6" }).reason == "unknown_item")

	-- prestige
	local pr = rich()
	pr.progression.rebirths, pr.progression.bestRebirths, pr.progression.shards = Config.Progression.PrestigeRebirths, Config.Progression.PrestigeRebirths, 50
	local keptIds = {}
	for _, it in pr.inventory do
		keptIds[it.id] = true
	end
	local pp = ProgressionLogic.prestige(pr, "p1", ctx())
	local allKept = true
	for id in keptIds do
		local found = false
		for _, it in pr.inventory do
			found = found or it.id == id
		end
		allKept = allKept and found
	end
	check("prestige keeps every creature and pad (only a rebirth resets creatures)", pp.ok and allKept and pr.placements["2"] == "c1" and pr.treadmillTier == 1)
	check("prestige resets rebirths and shards, keeps best and grants the exclusive", pp.ok and pr.progression.rebirths == 0 and pr.progression.prestige == 1 and pr.progression.shards == Config.Progression.PrestigeShardBonus and pr.progression.bestRebirths == Config.Progression.PrestigeRebirths and pr.progression.claimed.ascended_avocado == true)
	check("title and perk rules", ProgressionLogic.setTitle(pr, "Ascendant").ok and ProgressionLogic.setTitle(pr, "Nope").reason == "locked" and ProgressionLogic.buyPerk(pr, "x").reason == "bad_perk")

	-- goals use one rule for server and client
	local gs = ProgressionMath.goalState(0, Config.Progression.RebirthMoneyBase, ProgressionMath.zoneCaught({ item("a", "Common") }), 0)
	local gs2 = ProgressionMath.goalState(0, Config.Progression.RebirthMoneyBase, ProgressionMath.zoneCaught({ item("a", "Common"), item("z", "Transcendent", { distance = 50001 }) }), 0)
	local gj = ProgressionMath.zoneCaught({ item("j", "Transcendent", { distance = 49000 }), item("x", "Transcendent", { distance = 0, exclusive = true }) })
	check("goal state flips on a Zone 12 catch and on sale; jackpots and exclusives do not count", gs.moneyMet and not gs.zoneMet and not gs.met and gs2.met and not gj)

	-- pacing floor: the goal is at least RebirthPaceSeconds of the income the best creatures could earn
	local pot = ProgressionMath.potentialRate({ 1e9, 1e9, 5 }, 2, 1, 1)
	local gf = ProgressionMath.goalState(0, 0, false, pot)
	local target = pot * 120
	check("two minutes of potential income and a Zone 12 catch unlock rebirth",
		not ProgressionMath.goalState(0, target - 1, true, pot).met
		and not ProgressionMath.goalState(0, target, false, pot).met
		and ProgressionMath.goalState(0, target, true, pot).met)
	check("pacing floor lifts the cash goal for high income", pot == 2e9 and gf.money == 2e9 * Config.Progression.RebirthPaceSeconds and gf.money > ProgressionMath.rebirthMoney(0) and ProgressionMath.goalState(0, 0, false, 0).money == ProgressionMath.rebirthMoney(0))
	local pvp = ProgressionLogic.prestigePreview((function()
		local q: any = rich()
		q.progression.rebirths, q.progression.shards = Config.Progression.PrestigeRebirths, 50
		return q
	end)())
	local keepsShards = false
	for _, k in pvp.keep do
		if string.find(string.lower(k), "shard") then
			keepsShards = true
		end
	end
	check("prestige preview loses shards and does not claim to keep them", pvp.lose.shards == 50 and not keepsShards and pvp.gain.shards == Config.Progression.PrestigeShardBonus)

	-- every mutation has its own look on the model
	local seen: { [string]: boolean } = {}
	local distinct = true
	for _, name in ProgressionMath.ladder() do
		if name ~= "Normal" then
			local m = CreatureModel.build(WorldData.roster[1], name)
			local body = m:FindFirstChild("Body") :: BasePart
			local key = tostring(body.Color) .. tostring(body.Material)
			if seen[key] or m:GetAttribute("Mutation") ~= name then
				distinct = false
			end
			seen[key] = true
		end
	end
	local normal = CreatureModel.build(WorldData.roster[1], nil)
	check("each mutation looks different from Normal and from each other", distinct and normal:GetAttribute("Mutation") == nil)

	-- exclusive catalogue
	check("exclusive creatures resolve through WorldData but are not in the roster", WorldData.entry("Phoenix Pancake") ~= nil and #WorldData.roster == 108 and #WorldData.exclusive == #Config.Exclusive)

	-- persistence: save, rejoin, replay
	do
		local store: { [string]: string } = {}
		DataService.setBackend({
			update = function(key, fn)
				local old: any = if store[key] then HttpService:JSONDecode(store[key]) else nil
				local new = fn(old)
				if new == nil then
					return true, old
				end
				store[key] = HttpService:JSONEncode(new)
				return true, HttpService:JSONDecode(store[key])
			end,
		})
		local user = { UserId = -88 } :: any
		store["player_-88"] = HttpService:JSONEncode({ profile = { version = 3, money = 5, power = 10, speedLevel = 0, bestDistance = 40, settings = { reducedCameraMotion = false }, lastLogout = 0,
			inventory = { { id = "m1", creature = "Toasty Toado", rarity = "Common", distance = 5, acquired = 1, mutation = "Lava" } }, placements = {}, padCash = {}, baseLevel = 1, upgrades = {}, offline = { accounted = 0, pending = 0, away = 0, claimedAt = 0 }, spit = "basic" } })
		local e1 = DataService.load(user)
		local a: any = e1.profile
		check("persist: v3 record migrates to v4 with its creature discovered", not e1.loadFailed and a.version == Config.Data.Version and a.discovered.toasty_toado ~= nil and a.discovered.toasty_toado.mutations.Lava == true and a.progression.rebirths == 0)
		a.money = 1e13
		table.insert(a.inventory, item("z12", "Transcendent", { distance = 60000 })) -- the Zone 12 catch
		local _, savedIds = ProgressionLogic.rebirthPreview(a)
		local rb = ProgressionLogic.rebirth(a, "tx", ctx(), savedIds)
		DataService.markDirty(user)
		local saved = copy({ inv = a.inventory, prog = a.progression, disc = a.discovered, money = a.money, power = a.power })
		DataService.release(user)
		local e2 = DataService.load(user)
		local b: any = e2.profile
		check("persist: rebirth, shards, exclusive, discoveries and reset stats survive a rejoin", rb.ok and same(saved, copy({ inv = b.inventory, prog = b.progression, disc = b.discovered, money = b.money, power = b.power })))
		check("persist: a replayed confirmation after the rejoin changes nothing", ProgressionLogic.rebirth(b, "tx", ctx(), savedIds).reason == "repeat" and b.progression.rebirths == 1)
		DataService.release(user)
		DataService.setBackend(nil)
	end

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	BonusLogic.restore(liveBonus)
	return failures
end
