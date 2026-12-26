--!strict
-- Pure profile operations for progression: the index, rebirth, advanced prestige, the rebirth shop,
-- the mutation machine and fusion. Server authority; ProgressionService wires it to remotes.
-- Every commit validates first and mutates after (or rolls back), so a failure never leaves a
-- half-applied profile, and the txn stamps make a repeated confirmation a no-op.
-- A rebirth resets ONLY: money, stored pad cash, unclaimed offline earnings, spit power and speed (stats and the old
-- upgrade levels), both training tiers, and every creature that is not an exclusive (with its pad) (ASK-47).
-- Everything else on the profile is untouched, including the index, base level and pads, the other upgrades and
-- fields later tasks add (passes, event items, achievements, cosmetics), so nothing protected can be lost. A rebirth
-- is refused while any creature is held by an unfinished trade or gift. Advanced prestige keeps its old contract:
-- the same reset WITHOUT the creature reset (creatures and pads stay), plus the rebirth count and shards.
-- tests/node/mirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local ProgressionMath = require(Shared:WaitForChild("ProgressionMath"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local Types = require(Shared:WaitForChild("Types"))

local Util = require(Shared:WaitForChild("Util"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))

local P = Config.Progression
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local ProgressionLogic = {}

local function slugOf(name: string): string
	return WorldData.slug(name)
end

export type Result = { ok: boolean, reason: string?, [string]: any }
export type Ctx = { now: number, newId: () -> string, fault: (() -> ())? }

local function fail(reason: string): Result
	return { ok = false, reason = reason }
end

local function findItem(profile: Types.Profile, id: any): (Types.InventoryItem?, number?)
	if type(id) ~= "string" then
		return nil, nil
	end
	for i, item in profile.inventory do
		if item.id == id then
			return item, i
		end
	end
	return nil, nil
end

local function isPlaced(profile: Types.Profile, id: string): boolean
	for _, v in profile.placements do
		if v == id then
			return true
		end
	end
	return false
end

-- ---- index ----

-- Records a creature (and its mutation) as discovered. Never removed: selling keeps the silhouette.
function ProgressionLogic.discover(profile: Types.Profile, item: Types.InventoryItem, now: number): boolean
	local entry = WorldData.entry(item.creature)
	if not entry then
		return false
	end
	if profile.discovered == nil then
		profile.discovered = {}
	end
	local rec = profile.discovered[entry.id]
	local isNew = rec == nil
	if not rec then
		rec = { first = now, mutations = {} }
		profile.discovered[entry.id] = rec
	end
	rec.mutations[item.mutation or "Normal"] = true
	return isNew
end

function ProgressionLogic.indexSummary(profile: Types.Profile): { found: number, total: number, exclusiveFound: number, exclusiveTotal: number, mutationsFound: number }
	local found, mut, exFound = 0, 0, 0
	for _, e in WorldData.roster do
		local rec = profile.discovered[e.id]
		if rec then
			found += 1
			for _ in rec.mutations do
				mut += 1
			end
		end
	end
	for _, e in WorldData.exclusive do
		if profile.discovered[e.id] then
			exFound += 1
		end
	end
	return { found = found, total = #WorldData.roster, exclusiveFound = exFound, exclusiveTotal = #WorldData.exclusive, mutationsFound = mut }
end

-- ---- derived bonuses (read by the economy and the roll) ----

function ProgressionLogic.incomeMultiplier(profile: Types.Profile): number
	local pr = profile.progression
	return if pr then ProgressionMath.incomeMultiplier(pr.rebirths, pr.prestige) else 1
end

-- Extra Luck levels from rebirths and the Lucky perk, added to the Luck upgrade level.
function ProgressionLogic.luckLevels(profile: Types.Profile): number
	local pr = profile.progression
	if not pr then
		return 0
	end
	return P.LuckLevelsPerRebirth * pr.rebirths + ProgressionMath.perkEffect("Lucky", pr.perks.Lucky or 0)
end

-- ---- rebirth ----

function ProgressionLogic.goals(profile: Types.Profile): { money: number, zone: string, rarity: string, moneyMet: boolean, zoneMet: boolean, met: boolean, floor: number }
	local incomes = {}
	for _, item in profile.inventory do
		table.insert(incomes, EconomyMath.itemIncome(item.rarity, item.mutation))
	end
	local potential = ProgressionMath.potentialRate(incomes, EconomyMath.slotCount(profile.baseLevel), EconomyMath.incomeMultiplier(profile.upgrades.Income or 0), ProgressionLogic.incomeMultiplier(profile))
	return ProgressionMath.goalState(profile.progression.rebirths, profile.money, ProgressionMath.zoneCaught(profile.inventory), potential)
end

-- A creature held by an unfinished trade or gift (or a pending transfer record) blocks a reset that removes creatures.
function ProgressionLogic.tradeLocked(profile: Types.Profile): boolean
	for _, item in profile.inventory do
		if item.reserved ~= nil then
			return true
		end
	end
	return profile.transfers ~= nil and next(profile.transfers) ~= nil
end

local function clearTable(t: any)
	for k in t do
		t[k] = nil
	end
end

local function restoreTable(t: any, from: any)
	clearTable(t)
	for k, v in from do
		t[k] = v
	end
end

-- Runs `fn` as one unit: if it errors, every field it may touch is put back in place and the call
-- fails with "failed" (failure recovery); otherwise its result is returned.
local function transact(profile: Types.Profile, fn: () -> Result): Result
	local backup = {
		money = profile.money, power = profile.power, speedLevel = profile.speedLevel, pending = profile.offline.pending,
		treadmillTier = profile.treadmillTier, spitPlatformTier = profile.spitPlatformTier, pendingTiers = profile.store.pendingTiers,
		padCash = Util.deepCopy(profile.padCash), upgrades = Util.deepCopy(profile.upgrades), progression = Util.deepCopy(profile.progression),
		inventory = Util.deepCopy(profile.inventory), discovered = Util.deepCopy(profile.discovered), placements = Util.deepCopy(profile.placements),
	}
	local ok, result = pcall(fn)
	if ok then
		return result :: Result
	end
	profile.money, profile.power, profile.speedLevel, profile.offline.pending = backup.money, backup.power, backup.speedLevel, backup.pending
	profile.treadmillTier, profile.spitPlatformTier = backup.treadmillTier, backup.spitPlatformTier
	profile.store.pendingTiers = backup.pendingTiers
	restoreTable(profile.placements, backup.placements)
	restoreTable(profile.padCash, backup.padCash)
	restoreTable(profile.upgrades, backup.upgrades)
	restoreTable(profile.progression, backup.progression)
	restoreTable(profile.inventory, backup.inventory)
	restoreTable(profile.discovered, backup.discovered)
	return fail("failed")
end

local function grantExclusives(profile: Types.Profile, ctx: Ctx): { string }
	local pr = profile.progression
	local granted = {}
	for _, ex in ProgressionMath.exclusives(pr.bestRebirths, pr.prestige) do
		local id = slugOf(ex.Name)
		if not pr.claimed[id] then
			local item: Types.InventoryItem = { id = ctx.newId(), creature = ex.Name, rarity = ex.Rarity, distance = 0, acquired = ctx.now, exclusive = true }
			table.insert(profile.inventory, item) -- a milestone reward is not blocked by Storage
			ProgressionLogic.discover(profile, item, ctx.now)
			pr.claimed[id] = true
			table.insert(granted, ex.Name)
		end
	end
	return granted
end

local KEEP_COMMON = {
	"Index discoveries and mutations seen", "Cosmetics, spit styles and chests", "Passes, event items and achievements",
	"Base level and pads, Luck, Offline, Storage, Mutation, Charge Assist and Income upgrades",
}
local KEEP = table.clone(KEEP_COMMON)
table.insert(KEEP, 1, "Exclusive creatures")
table.insert(KEEP, "Rebirth shards, perks, titles and effects")
-- Prestige replaces the shard balance, so shards are NOT kept (they are listed under "lose"). It keeps every creature.
local KEEP_PRESTIGE = table.clone(KEEP_COMMON)
table.insert(KEEP_PRESTIGE, 1, "Your creatures and their pads")
table.insert(KEEP_PRESTIGE, "Perks, titles, effects, exclusives and your best rebirth count")

-- Snapshot only what rebirth removes. Sorting makes a rearrangement harmless.
local function rebirthLossIds(profile: Types.Profile): { string }
	local ids: { string } = {}
	for _, item in profile.inventory do
		if item.exclusive ~= true then
			table.insert(ids, item.id)
		end
	end
	table.sort(ids)
	return ids
end

local function lossOf(profile: Types.Profile, lost: number): { [string]: number }
	local cash = 0
	for _, v in profile.padCash do
		cash += v
	end
	return {
		money = profile.money, padCash = cash, offlinePending = profile.offline.pending,
		power = profile.power, speed = profile.speedLevel, treadmillTier = profile.treadmillTier, spitPlatformTier = profile.spitPlatformTier, pendingTiers = profile.store.pendingTiers,
		creatures = lost,
	}
end

-- What a rebirth would reset, keep and grant, plus whether the goals are met. Changes nothing.
-- The second result stays on the server with the one-time confirmation token.
function ProgressionLogic.rebirthPreview(profile: Types.Profile): (Result, { string })
	local ids = rebirthLossIds(profile)
	local pr = profile.progression
	local g = ProgressionLogic.goals(profile)
	local after = pr.rebirths + 1
	local best = math.max(pr.bestRebirths, after)
	local newExclusive = {}
	for _, ex in ProgressionMath.exclusives(best, pr.prestige) do
		if not pr.claimed[slugOf(ex.Name)] then
			table.insert(newExclusive, ex.Name)
		end
	end
	local locked = ProgressionLogic.tradeLocked(profile)
	return {
		ok = g.met and not locked, reason = if pr.rebirths >= P.RebirthMaxCount then "max" elseif not g.met then "goals" elseif locked then "trade_locked" else nil,
		goals = g, lose = lossOf(profile, #ids), keep = KEEP,
		gain = {
			incomeBefore = ProgressionMath.incomeMultiplier(pr.rebirths, pr.prestige), incomeAfter = ProgressionMath.incomeMultiplier(after, pr.prestige),
			trainingBefore = 1 + P.TrainingPerRebirth * pr.rebirths, trainingAfter = 1 + P.TrainingPerRebirth * after,
			luckLevels = P.LuckLevelsPerRebirth, shards = ProgressionMath.shardsFor(pr.rebirths), exclusives = newExclusive,
			effect = ProgressionMath.effect(best, pr.prestige), startCash = ProgressionMath.perkEffect("StartCash", pr.perks.StartCash or 0),
		},
	}, ids
end

local function applyReset(profile: Types.Profile)
	local pr = profile.progression
	profile.money = ProgressionMath.perkEffect("StartCash", pr.perks.StartCash or 0)
	clearTable(profile.padCash)
	profile.offline.pending = 0
	profile.upgrades.Power, profile.upgrades.Speed = nil, nil
	profile.power, profile.speedLevel = Config.Balance.StartPower, Config.Balance.StartSpeedLevel
	profile.treadmillTier, profile.spitPlatformTier = 1, 1
	StoreLogic.deliverTiers(profile)
end

-- The rebirth's creature reset (ASK-47): only the exclusives stay, on the pads they had; the Index keeps every discovery.
local function resetCreatures(profile: Types.Profile)
	local kept: { [string]: boolean } = {}
	for i = #profile.inventory, 1, -1 do
		local item = profile.inventory[i]
		if item.exclusive == true then
			kept[item.id] = true
		else
			table.remove(profile.inventory, i)
		end
	end
	for pad, id in profile.placements do
		if not kept[id] then
			profile.placements[pad] = nil
		end
	end
end

local function checkTxn(pr: Types.Progression, txn: any, last: string): Result?
	if type(txn) ~= "string" or txn == "" then
		return fail("bad_txn")
	end
	if last == txn then
		return fail("repeat")
	end
	return nil
end

function ProgressionLogic.rebirth(profile: Types.Profile, txn: any, ctx: Ctx, previewIds: { string }): Result
	local pr = profile.progression
	local bad = checkTxn(pr, txn, pr.txn)
	if bad then
		return bad
	end
	if pr.rebirths >= P.RebirthMaxCount then
		return fail("max")
	end
	local ids = rebirthLossIds(profile)
	if #ids ~= #previewIds then
		return fail("inventory_changed")
	end
	for i, id in ids do
		if previewIds[i] ~= id then
			return fail("inventory_changed")
		end
	end
	if not ProgressionLogic.goals(profile).met then
		return fail("goals")
	end
	if ProgressionLogic.tradeLocked(profile) then
		return fail("trade_locked")
	end
	return transact(profile, function()
		local done = pr.rebirths
		local shards = ProgressionMath.shardsFor(done)
		applyReset(profile)
		resetCreatures(profile)
		pr.rebirths = done + 1
		pr.totalRebirths += 1
		pr.bestRebirths = math.max(pr.bestRebirths, pr.rebirths)
		pr.shards += shards
		pr.txn = txn :: string
		local granted = grantExclusives(profile, ctx)
		if ctx.fault then
			ctx.fault()
		end
		return { ok = true, rebirths = pr.rebirths, shards = shards, exclusives = granted }
	end)
end

function ProgressionLogic.prestigePreview(profile: Types.Profile): Result
	local pr = profile.progression
	local can = P.PrestigeEnabled == 1 and pr.rebirths >= P.PrestigeRebirths
	local after = pr.prestige + 1
	local names = {}
	for _, ex in ProgressionMath.exclusives(pr.bestRebirths, after) do
		if not pr.claimed[slugOf(ex.Name)] then
			table.insert(names, ex.Name)
		end
	end
	local lose = lossOf(profile, 0)
	lose.rebirths = pr.rebirths
	lose.shards = pr.shards
	return {
		ok = can, reason = if can then nil else (if P.PrestigeEnabled == 1 then "goals" else "disabled"), need = P.PrestigeRebirths, have = pr.rebirths, lose = lose, keep = KEEP_PRESTIGE,
		gain = {
			incomeBefore = ProgressionMath.incomeMultiplier(pr.rebirths, pr.prestige), incomeAfter = ProgressionMath.incomeMultiplier(0, after),
			shards = P.PrestigeShardBonus, exclusives = names, effect = ProgressionMath.effect(pr.bestRebirths, after),
		},
	}
end

-- Advanced prestige: a rebirth that also resets the rebirth count and shards for a permanent income level.
function ProgressionLogic.prestige(profile: Types.Profile, txn: any, ctx: Ctx): Result
	local pr = profile.progression
	local bad = checkTxn(pr, txn, pr.txn)
	if bad then
		return bad
	end
	if P.PrestigeEnabled ~= 1 then
		return fail("disabled")
	end
	if pr.rebirths < P.PrestigeRebirths then
		return fail("goals")
	end
	return transact(profile, function()
		applyReset(profile) -- no creature reset: prestige keeps creatures and pads
		pr.rebirths = 0
		pr.prestige += 1
		pr.shards = P.PrestigeShardBonus
		pr.txn = txn :: string
		local granted = grantExclusives(profile, ctx)
		if ctx.fault then
			ctx.fault()
		end
		return { ok = true, prestige = pr.prestige, exclusives = granted }
	end)
end

-- ---- rebirth shop, titles ----

function ProgressionLogic.buyPerk(profile: Types.Profile, id: any): Result
	if type(id) ~= "string" or (Config.Perks :: any)[id] == nil then
		return fail("bad_perk")
	end
	local pr = profile.progression
	local level = pr.perks[id] or 0
	local cost = ProgressionMath.perkCost(id, level)
	if not cost then
		return fail("max_level")
	end
	if pr.shards < cost then
		return fail("unaffordable")
	end
	pr.shards -= cost
	pr.perks[id] = level + 1
	return { ok = true, level = level + 1, cost = cost }
end

-- Rebirth titles plus the ones earned by achievements.
function ProgressionLogic.titles(profile: Types.Profile): { string }
	local pr = profile.progression
	local out = ProgressionMath.titles(pr.bestRebirths, pr.prestige)
	if profile.achievements then
		for _, t in SocialMath.achievementTitles(profile.achievements) do
			table.insert(out, t)
		end
	end
	return out
end

function ProgressionLogic.setTitle(profile: Types.Profile, name: any): Result
	if type(name) ~= "string" then
		return fail("bad_title")
	end
	local pr = profile.progression
	for _, t in ProgressionLogic.titles(profile) do
		if t == name then
			pr.title = name
			return { ok = true, title = name }
		end
	end
	return fail("locked")
end

-- ---- mutation machine ----

function ProgressionLogic.machineCost(item: Types.InventoryItem): number
	return ProgressionMath.machineCost(EconomyMath.sellPrice(item.rarity, nil))
end

-- One use: pays the price, rolls `roll` in [0, 1) against the visible odds. A better mutation
-- replaces the current one; a worse or equal result never downgrades. The mutation seen is
-- discovered either way.
function ProgressionLogic.machine(profile: Types.Profile, itemId: any, roll: any, ctx: Ctx): Result
	local item = findItem(profile, itemId)
	if not item then
		return fail("unknown_item")
	end
	if item.reserved then
		return fail("reserved")
	end
	if not Util.isFiniteNumber(roll) or roll < 0 or roll >= 1 then
		return fail("bad_roll")
	end
	local cost = ProgressionLogic.machineCost(item)
	if profile.money < cost then
		return fail("unaffordable")
	end
	return transact(profile, function()
		profile.money -= cost
		local before = item.mutation or "Normal"
		local rolled = ProgressionMath.machineRoll(roll :: number)
		local after, outcome = before, "nothing"
		if rolled then
			ProgressionLogic.discover(profile, { id = item.id, creature = item.creature, rarity = item.rarity, distance = 0, acquired = 0, mutation = rolled }, ctx.now)
			if EconomyMath.mutationFactor(rolled) > EconomyMath.mutationFactor(before) then
				item.mutation, after, outcome = rolled, rolled, "upgraded"
			else
				outcome = "kept"
			end
		end
		if ctx.fault then
			ctx.fault()
		end
		return { ok = true, cost = cost, before = before, rolled = rolled, after = after, outcome = outcome }
	end)
end

-- ---- fusion ----

-- Validates a fusion without changing anything (the preview). Returns the output on success.
function ProgressionLogic.fusePlan(profile: Types.Profile, ids: any): Result
	if type(ids) ~= "table" or #ids ~= P.FuseCount then
		return fail("bad_count")
	end
	local seen: { [string]: boolean } = {}
	local first: Types.InventoryItem? = nil
	for _, id in ids do
		local item = findItem(profile, id)
		if not item then
			return fail("unknown_item")
		end
		if seen[item.id] then
			return fail("duplicate")
		end
		seen[item.id] = true
		if item.reserved then
			return fail("reserved")
		end
		if item.favorite then
			return fail("favorite")
		end
		if isPlaced(profile, item.id) then
			return fail("placed")
		end
		if first and (item.creature ~= first.creature or (item.mutation or "Normal") ~= (first.mutation or "Normal")) then
			return fail("mismatch")
		end
		first = first or item
	end
	local f = first :: Types.InventoryItem
	local to = ProgressionMath.nextMutation(f.mutation)
	if not to then
		return fail("max_mutation")
	end
	return { ok = true, creature = f.creature, rarity = f.rarity, from = f.mutation or "Normal", to = to, count = #ids }
end

function ProgressionLogic.fuse(profile: Types.Profile, ids: any, txn: any, ctx: Ctx): Result
	local pr = profile.progression
	local bad = checkTxn(pr, txn, pr.fuseTxn)
	if bad then
		return bad
	end
	local plan = ProgressionLogic.fusePlan(profile, ids)
	if not plan.ok then
		return plan
	end
	return transact(profile, function()
		local base = findItem(profile, ids[1]) :: Types.InventoryItem
		local output: Types.InventoryItem = { id = "", creature = base.creature, rarity = base.rarity, distance = base.distance, acquired = ctx.now, mutation = plan.to :: string }
		for _, id in ids do
			local _, index = findItem(profile, id)
			table.remove(profile.inventory, index :: number)
		end
		if ctx.fault then
			ctx.fault() -- tests break the commit here: everything above must be rolled back
		end
		output.id = ctx.newId()
		table.insert(profile.inventory, output)
		ProgressionLogic.discover(profile, output, ctx.now)
		pr.fuseTxn = txn :: string
		return { ok = true, output = output, from = plan.from, to = plan.to }
	end)
end

-- ---- display snapshot ----

function ProgressionLogic.snapshot(profile: Types.Profile): { [string]: any }
	local pr = profile.progression
	local perks = {}
	for _, id in ProgressionMath.perkIds() do
		local level = pr.perks[id] or 0
		perks[id] = { level = level, max = (Config.Perks :: any)[id].MaxLevel, cost = ProgressionMath.perkCost(id, level), effect = ProgressionMath.perkEffect(id, level) }
	end
	local discovered = {}
	for id, rec in profile.discovered do
		discovered[id] = rec.mutations
	end
	return {
		rebirths = pr.rebirths, totalRebirths = pr.totalRebirths, prestige = pr.prestige, shards = pr.shards, title = pr.title,
		titles = ProgressionLogic.titles(profile), effect = ProgressionMath.effect(pr.bestRebirths, pr.prestige),
		income = ProgressionMath.incomeMultiplier(pr.rebirths, pr.prestige), luckLevels = ProgressionLogic.luckLevels(profile),
		goals = ProgressionLogic.goals(profile), perks = perks, discovered = discovered, index = ProgressionLogic.indexSummary(profile),
		prestigeOn = P.PrestigeEnabled == 1, prestigeNeed = P.PrestigeRebirths, odds = ProgressionMath.machineOdds(),
	}
end

return ProgressionLogic
