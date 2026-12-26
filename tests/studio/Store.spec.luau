--!strict
-- Studio only (npm run build:place adds it as StoreSpec): require(ServerScriptService.StoreSpec)().
-- Runs the REAL StoreLogic / EconomyLogic / DataService. The shipped catalog is all disabled with no
-- ids; the fixtures enable a COPY of it with test ids (never real ones) and put the catalog back,
-- so nothing is bought and no Marketplace call is made. Returns the failure count.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local WorldData = require(RS.Shared.WorldData)
local DataService = require(SSS.Server.DataService)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local StoreLogic = require(SSS.Server.StoreLogic)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local function copy(t: any): any
		return HttpService:JSONDecode(HttpService:JSONEncode(t))
	end
	local function same(a: any, b: any): boolean
		if type(a) == "table" and type(b) == "table" then
			for k, v in a do
				if not same(v, b[k]) then
					return false
				end
			end
			for k in b do
				if a[k] == nil then
					return false
				end
			end
			return true
		end
		return a == b
	end
	local function prof(): any
		return DataService.defaultProfile()
	end
	local function withPads(p: any, n: number): any
		for i = 1, n do
			table.insert(p.inventory, { id = "p" .. i, creature = "Toasty Toado", rarity = "Rare", distance = 1, acquired = 1, placed = true })
			p.placements[tostring(i)] = "p" .. i
		end
		return p
	end

	-- the shipped catalog
	local allOff, noIds = true, true
	for _, p in Config.Products do
		allOff = allOff and p.Enabled == false and select(1, StoreLogic.availability(p)) == false
		noIds = noIds and p.Id == nil
	end
	check("every shipped product is disabled with no id; the rules are unverified", allOff and noIds and Config.Store.RulesVerified == 0 and #Config.Products == 25)
	local base = withPads(prof(), 2)
	local rate = EconomyLogic.totalRate(base)
	check("a default profile has neutral entitlements", StoreLogic.income(base) == 1 and StoreLogic.power(base) == 1 and StoreLogic.speed(base) == 1 and EconomyLogic.totalRate(base) == rate and not StoreLogic.autoCollect(base))
	local live = prof()
	local liveBefore = copy(live)
	local liveRes = StoreLogic.processReceipt(live, { PurchaseId = "live1", ProductId = 201, PlayerId = 1 }, { now = 1, eligible = true })
	check("with the shipped catalog a receipt grants nothing", liveRes.decision == "not_processed" and same(live, liveBefore))

	-- fixtures on a temporary, numbered copy
	local ids: { [string]: number } = { vip = 101, double_money = 102, double_power = 103, double_speed = 104, auto_collect = 105, storage = 106, base_slots = 107, galaxy_spit = 108, offline_boost = 109, income_hour = 201, income_3h = 204, speed_hour = 202, cash_pack = 203, neon_sunset = 110, pixel_pulse = 111, cherry_blossom = 112, trail_set = 113, rookie_kit = 114, starter_pack = 115, value_bundle = 116, value_upgrade = 117 }
	local saved = {}
	for i, p in Config.Products do
		saved[i] = { Enabled = p.Enabled, Id = p.Id }
		p.Enabled, p.Id = true, ids[p.Key]
	end
	Config.Store.RulesVerified = 1
	local function receipt(key: string, pid: string): any
		return { PurchaseId = pid, ProductId = ids[key], PlayerId = 1 }
	end
	local function ctx(extra: any?): any
		local c: any = { now = 1000, eligible = true }
		for k, v in extra or {} do
			c[k] = v
		end
		return c
	end

	local c = prof()
	local cBefore = copy(c)
	local cancelled = StoreLogic.promptFinished(c, "cash_pack", false)
	check("fixture cancellation: no receipt, nothing granted", cancelled.reason == "cancelled" and same(c, cBefore))

	local r = prof()
	local rBefore = copy(r)
	local first = StoreLogic.processReceipt(r, receipt("cash_pack", "R1"), ctx({ fault = function()
		error("boom")
	end }))
	check("fixture retry: a failed grant leaves the profile untouched and is retried", first.decision == "not_processed" and same(r, rBefore))
	local second = StoreLogic.processReceipt(r, receipt("cash_pack", "R1"), ctx())
	local third = StoreLogic.processReceipt(r, receipt("cash_pack", "R1"), ctx())
	check("fixture retry then duplicate: granted once, redelivery acknowledged without paying", second.decision == "granted" and not second.duplicate and third.decision == "granted" and third.duplicate == true and r.money == 25000)

	local m = prof()
	local mBefore = copy(m)
	local missing = true
	for _, bad in { 0, 999999, -1 } do
		missing = missing and StoreLogic.processReceipt(m, { PurchaseId = "M" .. bad, ProductId = bad, PlayerId = 1 }, ctx()).reason == "unknown_product"
	end
	check("fixture missing id: unknown and id-less products are never granted", missing and StoreLogic.processReceipt(m, { PurchaseId = "Mx" }, ctx()).reason == "unknown_product" and StoreLogic.processReceipt(m, { ProductId = 203 }, ctx()).reason == "bad_receipt" and StoreLogic.productById(nil) == nil and same(m, mBefore))

	local e = prof()
	local eBefore = copy(e)
	check("fixture ineligible player: nothing granted or recorded", StoreLogic.processReceipt(nil, receipt("cash_pack", "I0"), ctx()).reason == "no_profile" and StoreLogic.processReceipt(e, receipt("cash_pack", "I1"), ctx({ eligible = false })).reason == "ineligible" and same(e, eBefore))

	local d = prof()
	StoreLogic.processReceipt(d, receipt("cash_pack", "D1"), ctx())
	StoreLogic.processReceipt(d, receipt("cash_pack", "D1"), ctx())
	local reloaded: any = DataService.migrate(copy(d))
	check("fixture duplicate receipt: paid once, still remembered after a rejoin", d.money == 25000 and StoreLogic.processReceipt(reloaded, receipt("cash_pack", "D1"), ctx()).duplicate == true and reloaded.money == 25000)

	local many = prof()
	for i = 1, 600 do
		StoreLogic.processReceipt(many, receipt("cash_pack", "B" .. i), ctx())
	end
	local replay = StoreLogic.processReceipt(many, receipt("cash_pack", "B1"), ctx())
	check("a receipt is still recognised after 600 later purchases", replay.decision == "granted" and replay.duplicate == true and many.money == 600 * 25000)

	-- entitlements
	local en = withPads(prof(), 2)
	StoreLogic.syncPass(en, "double_money", true)
	check("double money doubles the pad rate", math.abs(EconomyLogic.totalRate(en) - 2 * rate) < 1e-6)
	StoreLogic.syncPass(en, "vip", true)
	check("VIP stacks", math.abs(EconomyLogic.totalRate(en) - 2.2 * rate) < 1e-6 and StoreLogic.isVip(en))
	StoreLogic.syncPass(en, "double_power", true)
	StoreLogic.syncPass(en, "double_speed", true)
	StoreLogic.syncPass(en, "auto_collect", true)
	check("power, speed and auto-collect entitlements", StoreLogic.power(en) == 2 and StoreLogic.speed(en) == 2 and StoreLogic.autoCollect(en))
	local sl = prof()
	table.insert(sl.inventory, { id = "z", creature = "Toasty Toado", rarity = "Common", distance = 1, acquired = 1 })
	check("pads: 9 is not there until the pass", EconomyLogic.place(sl, "z", 9).reason == "bad_pad")
	StoreLogic.syncPass(sl, "base_slots", true)
	check("pads: the extra-pads pass opens pad 9", EconomyLogic.place(sl, "z", 9).ok)
	local st = prof()
	local cap = EconomyLogic.capacity(st)
	StoreLogic.syncPass(st, "storage", true)
	check("storage pass adds room", EconomyLogic.capacity(st) == cap + 25)
	StoreLogic.syncPass(st, "galaxy_spit", true)
	check("cosmetic pass unlocks its spit style", EconomyLogic.spitUnlocked(st, 10))
	StoreLogic.syncPass(en, "vip", false)
	check("losing a pass removes it", not StoreLogic.isVip(en))

	-- timed boost against a fixed clock
	local tb = withPads(prof(), 2)
	StoreLogic.clock = function()
		return 1000
	end
	StoreLogic.processReceipt(tb, receipt("income_hour", "T1"), ctx())
	check("timed income is doubled until it expires", math.abs(EconomyLogic.totalRate(tb) - 2 * rate) < 1e-6 and tb.store.timed.income == 4600)
	StoreLogic.clock = function()
		return 4600
	end
	check("and ends exactly on time", EconomyLogic.totalRate(tb) == rate)
	StoreLogic.clock = function()
		return os.time()
	end

	-- trail styles and the Rookie Kit (step 1 of the Spit shop plan)
	local paidIds = { "neon_sunset", "pixel_pulse", "cherry_blossom", "candy_pop" }
	local lockedForever, noBonus = true, true
	local inf = prof()
	inf.bestDistance = math.huge
	for _, id in paidIds do
		for i, s in WorldData.spitStyles do
			if s.id == id then
				lockedForever = lockedForever and s.paid == true and not EconomyLogic.spitUnlocked(inf, i) and EconomyLogic.equipSpit(inf, id).reason == "locked"
			end
		end
		noBonus = noBonus and (Config.SpitStyleBonus.Styles :: any)[id] == nil
	end
	check("every paid style is locked at bestDistance = math.huge", lockedForever)
	check("no paid style has a SpitStyleBonus row", noBonus)
	local zoneless = true
	for _, s in EconomyLogic.snapshot(inf).spit.styles do
		if table.find(paidIds, s.id) then
			zoneless = zoneless and s.zone == "" and s.store == true and not s.unlocked
		end
	end
	check("the snapshot gives paid styles the Store label and no zone", zoneless)
	local ts = prof()
	StoreLogic.syncPass(ts, "trail_set", true)
	check("the Trail Set grants its three styles and equipping works", ts.cosmetics.neon_sunset and ts.cosmetics.pixel_pulse and ts.cosmetics.cherry_blossom and not ts.cosmetics.candy_pop and EconomyLogic.equipSpit(ts, "pixel_pulse").ok)
	local rk = withPads(prof(), 2)
	StoreLogic.clock = function()
		return 1000
	end
	StoreLogic.syncPass(rk, "rookie_kit", true)
	StoreLogic.clock = function()
		return 2000
	end
	StoreLogic.syncPass(rk, "rookie_kit", true)
	StoreLogic.syncPass(rk, "rookie_kit", false)
	StoreLogic.syncPass(rk, "rookie_kit", true)
	check("Rookie Kit: Candy Pop and one Income Hour, granted once", rk.cosmetics.candy_pop == true and rk.store.timed.income == 4600 and rk.store.granted["rookie_kit/income_hour"] == true)
	rk.spit = "candy_pop"
	StoreLogic.syncPass(rk, "rookie_kit", false)
	check("a refunded pass revokes its style and an equipped one falls back", rk.cosmetics.candy_pop == nil and rk.spit == "basic" and not EconomyLogic.spitUnlocked(rk, #WorldData.spitStyles))

	-- Starter Pack, Value Bundle, Value Upgrade (ASK-65)
	StoreLogic.clock = function()
		return 1000
	end
	local sp, vb, vu = StoreLogic.product("starter_pack"), StoreLogic.product("value_bundle"), StoreLogic.product("value_upgrade")
	local refs: { [string]: number } = { double_money = 399, vip = 249, auto_collect = 199, offline_boost = 199, storage = 149, base_slots = 149, galaxy_spit = 149, income_hour = 79, speed_hour = 79, double_power = 299, double_speed = 299, cash_pack = 99 }
	local refsOk = sp.TargetPrice == 329 and vb.TargetPrice == 999 and vu.TargetPrice == 749
	for k, v in refs do
		refsOk = refsOk and StoreLogic.product(k).TargetPrice == v
	end
	check("bundle TargetPrices and the 12 reference prices", refsOk)
	local cleanBundles = true
	for _, b in { sp, vb, vu } do
		for _, bad in { "cash_pack", "double_power", "double_speed", "speed_hour" } do
			cleanBundles = cleanBundles and not table.find(b.Includes, bad)
			for _, g in b.Grants or {} do
				cleanBundles = cleanBundles and g.Key ~= bad
			end
		end
		cleanBundles = cleanBundles and not string.find(string.lower(b.Name .. " " .. b.Desc), "%%") and not string.find(string.lower(b.Desc), "%f[%a]off%f[%A]")
	end
	check("no excluded key in any bundle and no percent text", cleanBundles and #vb.Includes == 7 and #vu.Includes == 5 and #sp.Includes == 2)
	local function visible(p: any): string
		local out = {}
		for _, k in { "starter_pack", "value_bundle", "value_upgrade" } do
			if StoreLogic.canPrompt(p, StoreLogic.product(k)) then
				table.insert(out, k)
			end
		end
		return table.concat(out, ",")
	end
	local a = withPads(prof(), 2)
	check("a fresh player sees Starter Pack and Value Bundle", visible(a) == "starter_pack,value_bundle")
	StoreLogic.syncPass(a, "starter_pack", true)
	check("Starter Pack: its passes work, one hour doubles income, the full bundle is hidden, the upgrade shown", StoreLogic.autoCollect(a) and StoreLogic.storageBonus(a) == 25 and not StoreLogic.isVip(a) and StoreLogic.income(a) == 2 and a.store.timed.income == 4600 and visible(a) == "value_upgrade")
	local a2 = copy(a)
	local snapSp = nil
	for _, row in StoreLogic.snapshot(a2, 5) do
		if row.key == "starter_pack" then
			snapSp = row
		end
	end
	check("the snapshot lists the owned parts and hides the pack", snapSp ~= nil and snapSp.hidden == true and #snapSp.parts == 2 and snapSp.parts[1].owned and snapSp.parts[2].owned)
	StoreLogic.syncPass(a, "value_upgrade", true)
	local full = prof()
	StoreLogic.syncPass(full, "value_bundle", true)
	check("Starter Pack + Upgrade equals the Value Bundle", StoreLogic.isVip(a) == StoreLogic.isVip(full) and StoreLogic.storageBonus(a) == StoreLogic.storageBonus(full) and StoreLogic.slotBonus(a) == 4 and StoreLogic.slotBonus(full) == 4 and StoreLogic.offlineBonus(a) == StoreLogic.offlineBonus(full) and StoreLogic.autoCollect(a) and StoreLogic.autoCollect(full) and a.cosmetics.galaxy == true and full.cosmetics.galaxy == true and visible(a) == "" and visible(full) == "")
	check("Value Bundle: no hour, no cash, no power or speed", next(full.store.timed) == nil and StoreLogic.power(full) == 1 and StoreLogic.speed(full) == 1 and full.money == prof().money)
	local singles = prof()
	StoreLogic.syncPass(singles, "auto_collect", true)
	StoreLogic.syncPass(singles, "storage", true)
	check("both singles act as the Starter Pack for the upgrade path", visible(singles) == "value_upgrade")
	local all = prof()
	for _, k in { "rookie_kit", "starter_pack", "value_bundle", "double_money", "vip", "storage" } do
		StoreLogic.syncPass(all, k, true)
	end
	StoreLogic.syncPass(all, "value_bundle", true)
	check("no double grant: two pack hours at most, one Double Money, one VIP", all.store.timed.income == 8200 and StoreLogic.income(all) == 2 * 2 * 1.1 and StoreLogic.storageBonus(all) == 25)
	StoreLogic.syncPass(all, "starter_pack", false)
	StoreLogic.syncPass(all, "starter_pack", true)
	check("refund then rebuy: no second Starter Pack hour", all.store.timed.income == 8200 and all.store.granted["starter_pack/income_hour"] == true)
	-- Income 3 Hours (ASK-66): one shared income timer, one cap, one multiplier
	StoreLogic.clock = function()
		return 1000
	end
	local sh = prof()
	StoreLogic.processReceipt(sh, receipt("income_hour", "H1"), ctx())
	StoreLogic.processReceipt(sh, receipt("income_3h", "H3"), ctx())
	check("Income 3 Hours: hour plus 3 hours is 4 h on one timer, income x2 never x4", sh.store.timed.income == 1000 + 4 * 3600 and sh.store.timed.income_hour == nil and StoreLogic.income(sh) == 2)
	local snapRows = {}
	for _, r in StoreLogic.snapshot(sh, 1000) do
		snapRows[r.key] = r
	end
	check("Income 3 Hours: the snapshot reads the shared timer for both products", snapRows.income_hour.timedLeft == 4 * 3600 and snapRows.income_3h.timedLeft == 4 * 3600)
	for i = 1, 12 do
		StoreLogic.processReceipt(sh, receipt(if i % 2 == 0 then "income_3h" else "income_hour", "X" .. i), ctx())
	end
	check("Income 3 Hours: the 24 h cap holds across both products", sh.store.timed.income == 1000 + Config.Store.TimedBoostMaxSeconds and StoreLogic.income(sh) == 2)
	local sp = prof()
	StoreLogic.processReceipt(sp, receipt("speed_hour", "S1"), ctx())
	StoreLogic.processReceipt(sp, receipt("income_3h", "S2"), ctx())
	check("Income 3 Hours: a speed hour keeps its own timer", StoreLogic.speed(sp) == 2 and sp.store.timed.speed_hour == 4600 and StoreLogic.income(sp) == 2)
	local both = prof()
	StoreLogic.syncPass(both, "rookie_kit", true)
	StoreLogic.syncPass(both, "starter_pack", true)
	StoreLogic.processReceipt(both, receipt("income_3h", "K1"), ctx())
	check("Income 3 Hours: pack grants and the product share the timer", both.store.timed.income == 1000 + 3600 + 3600 + 10800 and StoreLogic.income(both) == 2)
	local old = prof()
	old.store.timed.income_hour = 9000
	old.store.timed.speed_hour = 3000
	StoreLogic.clean(old)
	check("Income 3 Hours: an old income_hour entry is folded into the shared timer", old.store.timed.income == 9000 and old.store.timed.income_hour == nil and old.store.timed.speed_hour == 3000)
	local old2 = prof()
	old2.store.timed.income_hour = 5000
	old2.store.timed.income = 7000
	StoreLogic.clean(old2)
	check("Income 3 Hours: the fold keeps the later end", old2.store.timed.income == 7000 and old2.store.timed.income_hour == nil)

	local rf = prof()
	rf.bestDistance = 0
	StoreLogic.syncPass(rf, "value_bundle", true)
	StoreLogic.syncPass(rf, "double_money", true)
	rf.spit = "galaxy"
	StoreLogic.syncPass(rf, "value_bundle", false)
	check("refund: parts lapse unless another pass covers them; Galaxy revoked and unequipped", not StoreLogic.isVip(rf) and not StoreLogic.autoCollect(rf) and StoreLogic.storageBonus(rf) == 0 and StoreLogic.income(rf) == 2 and rf.cosmetics.galaxy == nil and rf.spit == "basic")
	StoreLogic.clock = function()
		return os.time()
	end

	-- put the shipped catalog back
	for i, p in Config.Products do
		p.Enabled, p.Id = saved[i].Enabled, saved[i].Id
	end
	Config.Store.RulesVerified = 0
	check("the shipped catalog is restored (still all disabled, no ids)", Config.Products[1].Enabled == false and Config.Products[1].Id == nil and Config.Store.RulesVerified == 0)

	local v6 = copy(prof())
	v6.version = 6
	v6.store = nil
	local mig: any = DataService.migrate(v6)
	check("profile v7 migration adds the store block", mig ~= nil and mig.version == Config.Data.Version and next(mig.store.receipts) == nil)

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	return failures
end
