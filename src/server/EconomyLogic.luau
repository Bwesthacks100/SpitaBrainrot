--!strict
-- Pure profile operations for the economy: placement, collecting, selling, upgrades, accrual and
-- the once-only offline claim. Server authority; EconomyService wires it to remotes and the world.
-- tests/node/mirror.js mirrors every function here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local Util = require(Shared:WaitForChild("Util"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local Types = require(Shared:WaitForChild("Types"))
local ProgressionMath = require(Shared:WaitForChild("ProgressionMath"))
local BonusLogic = require(script.Parent:WaitForChild("BonusLogic"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))

local EconomyLogic = {}

export type Result = { ok: boolean, reason: string?, [string]: any }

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

-- Lifetime earnings feed the leaderboard and achievements (records exist on every v5 profile).
local function earned(profile: Types.Profile, amount: number)
	if profile.records and amount > 0 then
		profile.records.lifetimeMoney += amount
	end
end

-- Room for one more creature (Storage upgrade). Checked when a run starts.
function EconomyLogic.capacity(profile: Types.Profile): number
	return EconomyMath.storageCapacity(profile.upgrades.Storage or 0) + StoreLogic.storageBonus(profile)
end

function EconomyLogic.hasRoom(profile: Types.Profile): boolean
	return #profile.inventory < EconomyLogic.capacity(profile)
end

function EconomyLogic.slots(profile: Types.Profile): number
	return math.min(Config.Economy.Slots[#Config.Economy.Slots], EconomyMath.slotCount(profile.baseLevel) + StoreLogic.slotBonus(profile))
end

-- Returns a pad index as an integer inside the base, or nil.
local function padIndex(profile: Types.Profile, pad: any): number?
	if not Util.isFiniteNumber(pad) or pad ~= math.floor(pad) then
		return nil
	end
	if pad < 1 or pad > EconomyLogic.slots(profile) then
		return nil
	end
	return pad
end

local function padOf(profile: Types.Profile, itemId: string): string?
	for k, id in profile.placements do
		if id == itemId then
			return k
		end
	end
	return nil
end

local function firstFree(profile: Types.Profile): number?
	for i = 1, EconomyLogic.slots(profile) do
		if profile.placements[tostring(i)] == nil then
			return i
		end
	end
	return nil
end

function EconomyLogic.itemAt(profile: Types.Profile, pad: number): Types.InventoryItem?
	local id = profile.placements[tostring(pad)]
	return id and (findItem(profile, id)) or nil
end

function EconomyLogic.padRate(profile: Types.Profile, pad: number): number
	local item = EconomyLogic.itemAt(profile, pad)
	if not item then
		return 0
	end
	local pr = profile.progression -- permanent rebirth / prestige income
	local permanent = if pr then ProgressionMath.incomeMultiplier(pr.rebirths, pr.prestige) else 1
	return EconomyMath.itemIncome(item.rarity, item.mutation) * EconomyMath.incomeMultiplier(profile.upgrades.Income or 0) * permanent * BonusLogic.income() * StoreLogic.income(profile)
end

-- Base total with the Income upgrade applied: sum over occupied pads.
function EconomyLogic.totalRate(profile: Types.Profile): number
	local incomes = {}
	for i = 1, EconomyLogic.slots(profile) do
		table.insert(incomes, EconomyLogic.padRate(profile, i))
	end
	return EconomyMath.baseTotal(incomes)
end

-- Place an owned, unplaced item on `pad` (nil = first free pad).
function EconomyLogic.place(profile: Types.Profile, itemId: any, pad: any): Result
	local item = findItem(profile, itemId)
	if not item then
		return fail("unknown_item")
	end
	if padOf(profile, item.id) then
		return fail("already_placed")
	end
	if item.reserved then
		return fail("reserved")
	end
	local target: number?
	if pad == nil then
		target = firstFree(profile)
		if not target then
			return fail("base_full")
		end
	else
		target = padIndex(profile, pad)
		if not target then
			return fail("bad_pad")
		end
		if profile.placements[tostring(target)] ~= nil then
			return fail("pad_taken")
		end
	end
	profile.placements[tostring(target :: number)] = item.id
	item.placed = true
	return { ok = true, pad = target }
end

-- "Equip best" (ASK-54): the pads end up holding the strongest creatures you own (highest money/s). Weaker pad
-- creatures are taken off (their stored cash is banked, as unplace does) and stay in your storage, where every
-- creature already lives, so nothing is lost and storage never overflows. Reserved creatures (in a trade) are left
-- exactly where they are. Ties keep the creature already on a pad. Returns the ids placed and taken off.
function EconomyLogic.equipBest(profile: Types.Profile): Result
	local slots = EconomyLogic.slots(profile)
	local fixed = 0
	local candidates: { Types.InventoryItem } = {}
	for _, item in profile.inventory do
		if item.reserved then
			if padOf(profile, item.id) then
				fixed += 1
			end
		else
			table.insert(candidates, item)
		end
	end
	local function rate(item: Types.InventoryItem): number
		return EconomyMath.itemIncome(item.rarity, item.mutation)
	end
	table.sort(candidates, function(x, y)
		local rx, ry = rate(x), rate(y)
		if rx ~= ry then
			return rx > ry
		end
		local px, py = padOf(profile, x.id) ~= nil, padOf(profile, y.id) ~= nil
		if px ~= py then
			return px
		end
		return x.id < y.id
	end)
	local keep: { [string]: boolean } = {}
	for i = 1, math.min(#candidates, math.max(0, slots - fixed)) do
		keep[candidates[i].id] = true
	end
	local removed: { string } = {}
	local banked = 0
	for i = 1, slots do
		local id = profile.placements[tostring(i)]
		local item = id and findItem(profile, id)
		if item and not item.reserved and not keep[item.id] then
			local r = EconomyLogic.unplace(profile, i)
			banked += r.collected or 0
			table.insert(removed, item.id)
		end
	end
	local placed: { string } = {}
	for _, item in candidates do
		if keep[item.id] and not padOf(profile, item.id) then
			if EconomyLogic.place(profile, item.id, nil).ok then
				table.insert(placed, item.id)
			end
		end
	end
	if #placed == 0 and #removed == 0 then
		return fail("already_best")
	end
	return { ok = true, placed = placed, removed = removed, collected = banked }
end

-- Moves a creature to an empty pad or swaps two occupied pads. Stored cash travels with the item.
function EconomyLogic.swap(profile: Types.Profile, a: any, b: any): Result
	local pa, pb = padIndex(profile, a), padIndex(profile, b)
	if not pa or not pb then
		return fail("bad_pad")
	end
	if pa == pb then
		return fail("same_pad")
	end
	local ka, kb = tostring(pa), tostring(pb)
	local ia, ib = profile.placements[ka], profile.placements[kb]
	if ia == nil and ib == nil then
		return fail("empty")
	end
	profile.placements[ka], profile.placements[kb] = ib, ia
	local ca, cb = profile.padCash[ka], profile.padCash[kb]
	profile.padCash[ka], profile.padCash[kb] = cb, ca
	return { ok = true }
end

-- Takes a creature off its pad (its stored cash is banked first so nothing is lost).
function EconomyLogic.unplace(profile: Types.Profile, pad: any): Result
	local p = padIndex(profile, pad)
	if not p then
		return fail("bad_pad")
	end
	local k = tostring(p)
	local id = profile.placements[k]
	if not id then
		return fail("empty")
	end
	local cash = profile.padCash[k] or 0
	profile.money += cash
	earned(profile, cash)
	profile.padCash[k] = nil
	profile.placements[k] = nil
	local item = findItem(profile, id)
	if item then
		item.placed = false
	end
	return { ok = true, collected = cash }
end

function EconomyLogic.collect(profile: Types.Profile, pad: any): Result
	local p = padIndex(profile, pad)
	if not p then
		return fail("bad_pad")
	end
	local k = tostring(p)
	local cash = profile.padCash[k] or 0
	if profile.placements[k] == nil or cash <= 0 then
		return fail("nothing")
	end
	profile.money += cash
	earned(profile, cash)
	profile.padCash[k] = nil
	return { ok = true, collected = cash }
end

function EconomyLogic.collectAll(profile: Types.Profile): Result
	local total = 0
	for i = 1, EconomyLogic.slots(profile) do
		local r = EconomyLogic.collect(profile, i)
		if r.ok then
			total += r.collected :: number
		end
	end
	if total <= 0 then
		return fail("nothing")
	end
	return { ok = true, collected = total }
end

function EconomyLogic.favorite(profile: Types.Profile, itemId: any, on: any): Result
	local item = findItem(profile, itemId)
	if not item then
		return fail("unknown_item")
	end
	if type(on) ~= "boolean" then
		return fail("bad_value")
	end
	item.favorite = on
	return { ok = true, favorite = on }
end

-- Sells one owned item. Favorites are protected. A placed item leaves its pad (its stored cash is
-- banked) and the sale is atomic: the item is removed once, the price paid once.
function EconomyLogic.sell(profile: Types.Profile, itemId: any): Result
	local item, index = findItem(profile, itemId)
	if not item or not index then
		return fail("unknown_item")
	end
	if item.favorite then
		return fail("favorite")
	end
	if item.reserved then
		return fail("reserved")
	end
	local price = EconomyMath.sellPrice(item.rarity, item.mutation)
	local k = padOf(profile, item.id)
	if k then
		profile.money += profile.padCash[k] or 0
		earned(profile, profile.padCash[k] or 0)
		profile.padCash[k] = nil
		profile.placements[k] = nil
	end
	table.remove(profile.inventory, index)
	profile.money += price
	earned(profile, price)
	return { ok = true, price = price }
end

-- Buys upgrade levels. Costs are validated against the server's own money.
function EconomyLogic.buyUpgrade(profile: Types.Profile, kind: any, request: any): Result
	if not EconomyMath.isKind(kind) then
		return fail("bad_kind") -- includes the retired Power and Speed upgrades (training raises those stats)
	end
	local level = if kind == "Base" then profile.baseLevel - 1 else (profile.upgrades[kind] or 0)
	local plan = EconomyMath.plan(kind, level, profile.money, request)
	if not plan.ok then
		return fail(plan.reason or "unaffordable")
	end
	profile.money -= plan.cost
	if kind == "Base" then
		profile.baseLevel = plan.newLevel + 1
	end
	profile.upgrades[kind] = plan.newLevel
	return { ok = true, count = plan.count, cost = plan.cost, level = plan.newLevel }
end

-- Passive accrual for `dt` server seconds. Only occupied active pads store income (capped).
function EconomyLogic.accrue(profile: Types.Profile, dt: number): number
	if not Util.isFiniteNumber(dt) or dt <= 0 then
		return 0
	end
	dt = math.min(dt, Config.Economy.MaxTickSeconds)
	local total = 0
	for i = 1, EconomyLogic.slots(profile) do
		local rate = EconomyLogic.padRate(profile, i)
		if rate > 0 then
			local k = tostring(i)
			local cap = rate * Config.Economy.PadStoreSeconds
			profile.padCash[k] = math.min(cap, (profile.padCash[k] or 0) + rate * dt)
			total += rate
		end
	end
	return total
end

function EconomyLogic.offlineRate(profile: Types.Profile): number
	return math.min(1, EconomyMath.offlineRate(profile.upgrades.Offline or 0) + StoreLogic.offlineBonus(profile))
end

-- Converts the time since `lastLogout` into pending offline earnings, exactly once per logout
-- (the claim stamp `offline.accounted`). Server clock only; capped at OfflineCapHours of earnings.
function EconomyLogic.accountOffline(profile: Types.Profile, now: number): Result
	local off = profile.offline
	local last = profile.lastLogout
	if not Util.isFiniteNumber(last) or last <= 0 or off.accounted == last then
		return fail("nothing")
	end
	local away = math.max(0, now - last)
	local rate = EconomyLogic.totalRate(profile)
	local cap = EconomyMath.offlineCapSeconds()
	local gained = EconomyMath.offlineAmount(rate, away, EconomyLogic.offlineRate(profile), cap)
	local ceiling = EconomyMath.offlineAmount(rate, cap, EconomyLogic.offlineRate(profile), cap)
	-- The ceiling limits new earnings only: money already earned is never taken back (e.g. after the
	-- creature that earned it was sold).
	off.pending = math.max(off.pending, math.min(off.pending + gained, ceiling))
	off.away = away
	off.accounted = last
	return { ok = true, pending = off.pending, away = away, capped = away > cap }
end

-- Claims the pending earnings once. Repeats find nothing.
function EconomyLogic.claimOffline(profile: Types.Profile, now: number): Result
	local off = profile.offline
	if off.pending <= 0 then
		return fail("nothing")
	end
	local amount = off.pending
	local away = off.away
	profile.money += amount
	earned(profile, amount)
	off.pending = 0
	off.claimedAt = now
	return { ok = true, amount = amount, away = away, cappedSeconds = math.min(away, EconomyMath.offlineCapSeconds()) }
end

-- Spit style i unlocks when the best shot has reached zone i (style 1 is always owned). A paid style never does.
function EconomyLogic.spitUnlocked(profile: Types.Profile, index: number): boolean
	if index <= 1 then
		return true
	end
	local style = WorldData.spitStyles[index]
	if style and profile.cosmetics and profile.cosmetics[style.id] then
		return true -- an event or store cosmetic grants the style outright
	end
	if style and style.paid then
		return false -- a store style is an entitlement only: no distance ever unlocks it
	end
	local zone = WorldData.zones[index - 1]
	return zone ~= nil and profile.bestDistance > zone.upper
end

function EconomyLogic.equipSpit(profile: Types.Profile, id: any): Result
	if type(id) ~= "string" then
		return fail("bad_value")
	end
	for i, style in WorldData.spitStyles do
		if style.id == id then
			if not EconomyLogic.spitUnlocked(profile, i) then
				return fail("locked")
			end
			profile.spit = id
			return { ok = true, spit = id }
		end
	end
	return fail("bad_value")
end

-- The equipped style's gameplay bonus (ASK-54, Config.SpitStyleBonus): all zero while the switch is off, for a style
-- without a row (cosmetic ones like Galaxy) and for a style the profile no longer has unlocked.
export type StyleBonus = { distance: number, wallSlow: number, mutation: number, luck: number }
function EconomyLogic.styleBonus(profile: Types.Profile): StyleBonus
	local none = { distance = 0, wallSlow = 0, mutation = 0, luck = 0 }
	local B = Config.SpitStyleBonus
	local row = (B.Styles :: any)[profile.spit]
	if B.SpitBonusEnabled ~= 1 or not row then
		return none
	end
	for i, style in WorldData.spitStyles do
		if style.id == profile.spit then
			if not EconomyLogic.spitUnlocked(profile, i) then
				return none
			end
			return { distance = row.Distance, wallSlow = row.WallSlow, mutation = row.Mutation, luck = row.Luck }
		end
	end
	return none
end

-- The player has seen the "new spit style" notice naming `id` (an unlocked style), which covers every unlocked style
-- up to it, so a returning player with several new ones gets one notice. Stored so it is shown once.
function EconomyLogic.markSpitSeen(profile: Types.Profile, id: any): Result
	if type(id) ~= "string" then
		return fail("bad_value")
	end
	for i, style in WorldData.spitStyles do
		if style.id == id then
			if not EconomyLogic.spitUnlocked(profile, i) then
				return fail("locked")
			end
			local marked = 0
			for j = 1, i do
				local s = WorldData.spitStyles[j]
				if not profile.spitSeen[s.id] and EconomyLogic.spitUnlocked(profile, j) then
					profile.spitSeen[s.id] = true
					marked += 1
				end
			end
			return if marked > 0 then { ok = true, marked = marked } else fail("nothing")
		end
	end
	return fail("bad_value")
end

-- Display snapshot: plain data only, sent to the owning client.
function EconomyLogic.snapshot(profile: Types.Profile): { [string]: any }
	local pads = {}
	for i = 1, EconomyLogic.slots(profile) do
		local item = EconomyLogic.itemAt(profile, i)
		if item then
			pads[tostring(i)] = {
				id = item.id, creature = item.creature, rarity = item.rarity, mutation = item.mutation or "Normal",
				favorite = item.favorite == true, income = EconomyLogic.padRate(profile, i), cash = profile.padCash[tostring(i)] or 0,
			}
		end
	end
	local upgrades = {}
	for _, kind in EconomyMath.kinds() do
		local level = if kind == "Base" then profile.baseLevel - 1 else (profile.upgrades[kind] or 0)
		local atMax = level >= EconomyMath.maxLevel(kind)
		local current, nextValue = EconomyMath.effect(kind, level), if atMax then nil else EconomyMath.effect(kind, level + 1)
		upgrades[kind] = {
			level = level, max = EconomyMath.maxLevel(kind), current = current, next = nextValue,
			cost = if atMax then nil else EconomyMath.upgradeCost(kind, level),
		}
	end
	local rate = EconomyLogic.totalRate(profile)
	local styles = {}
	for i, style in WorldData.spitStyles do
		local row = (Config.SpitStyleBonus.Styles :: any)[style.id]
		table.insert(styles, {
			id = style.id, name = style.name, unlocked = EconomyLogic.spitUnlocked(profile, i), zone = if style.paid then "" else (WorldData.zones[i - 1] and WorldData.zones[i - 1].theme or ""), store = style.paid == true,
			seen = i <= 1 or profile.spitSeen[style.id] == true,
			bonus = if row and Config.SpitStyleBonus.SpitBonusEnabled == 1 then row.Text else nil,
		})
	end
	local items = {}
	for _, item in profile.inventory do
		table.insert(items, {
			id = item.id, creature = item.creature, rarity = item.rarity, mutation = item.mutation or "Normal",
			favorite = item.favorite == true, placed = padOf(profile, item.id) ~= nil,
			price = EconomyMath.sellPrice(item.rarity, item.mutation), distance = item.distance, exclusive = item.exclusive == true,
		})
	end
	return {
		money = profile.money, rate = rate, effectiveRate = rate, baseLevel = profile.baseLevel,
		assist = EconomyMath.assistBonus(profile.upgrades.Assist or 0),
		spit = { equipped = profile.spit, styles = styles }, slots = EconomyLogic.slots(profile), pads = pads, upgrades = upgrades, items = items,
		storage = { used = #profile.inventory, capacity = EconomyLogic.capacity(profile) },
		offline = {
			pending = profile.offline.pending, away = profile.offline.away,
			estimate = EconomyMath.dailyEstimate(rate, EconomyLogic.offlineRate(profile)),
		},
	}
end

return EconomyLogic
