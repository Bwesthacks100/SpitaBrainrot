--!strict
-- Studio only (tests/ is not Rojo-mapped; npm run build:place adds this as ServerScriptService.EconomySpec).
-- In the command bar: require(game.ServerScriptService.EconomySpec)()  -> number of failures.
-- Mirrors the Economy and World sections of tests/node/run.js against the REAL Luau modules.
-- STATUS: not yet run (no Studio instance was connected); see state/TESTS.md P-020.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local EconomyMath = require(RS.Shared.EconomyMath)
local WorldData = require(RS.Shared.WorldData)
local EconomyText = require(RS.Shared.EconomyText)
local CreatureModel = require(RS.Shared.CreatureModel)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local DataService = require(SSS.Server.DataService)
local BonusLogic = require(SSS.Server.BonusLogic)
local HttpService = game:GetService("HttpService")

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
	local function profile(): any
		return DataService.migrate({ version = 1 }) :: any
	end
	local function item(id: string, rarity: string?): any
		return { id = id, creature = "Toasty Toado", rarity = rarity or "Common", distance = 10, acquired = 0 }
	end

	-- Short creature cash (ASK-53); tests/node/run.js holds the same table.
	for _, case in {
		{ 0, "0" },
		{ 7, "7" },
		{ 37.4, "37" },
		{ 999, "999" },
		{ 999.5, "1K" },
		{ 1000, "1K" },
		{ 12345, "12.3K" },
		{ 429687, "429.7K" },
		{ 999949, "999.9K" },
		{ 999960, "1M" },
		{ 2500000, "2.5M" },
		{ 257812500, "257.8M" },
		{ 1000000000, "1B" },
		{ 42000000000, "42B" },
		{ 1000000000000, "1T" },
		{ 375000000000000, "375T" },
		{ 999940000000000, "999.9T" },
		{ 999960000000000, "1.00e+15" },
		{ -429687, "-429.7K" },
	} do
		local got = EconomyText.abbrev(case[1])
		check(("abbrev %s -> %s (got %s)"):format(tostring(case[1]), case[2], got), got == case[2])
	end
	check("abbrev NaN", EconomyText.abbrev(0 / 0) == "0")

	-- Economy
	check("slots", EconomyMath.slotCount(1) == 8 and EconomyMath.slotCount(7) == 64)
	check("rare golden income", EconomyMath.itemIncome("Rare", "Golden") == 50)
	local p = profile()
	p.baseLevel = 2
	for i = 1, 10 do
		table.insert(p.inventory, item("c" .. i))
		EconomyLogic.place(p, "c" .. i, nil)
	end
	check("ten $1 creatures = $10/s", EconomyLogic.totalRate(p) == 10)
	p.lastLogout = 1000
	local acc = EconomyLogic.accountOffline(p, 1000 + 24 * 3600)
	check("24h away accounts $108,000", acc.ok and p.offline.pending == 108000)
	check("same logout accounted once", not EconomyLogic.accountOffline(p, 1000 + 48 * 3600).ok)
	local money = p.money
	local c1 = EconomyLogic.claimOffline(p, 5)
	check("claim pays once", c1.ok and p.money == money + 108000 and not EconomyLogic.claimOffline(p, 6).ok)
	local q = profile()
	q.money = 1234567
	local before = q.money
	local r = EconomyLogic.buyUpgrade(q, "Luck", "MAX")
	check("MAX never overspends", r.ok and q.money >= 0 and q.money == before - (r.cost :: number) and q.upgrades.Luck == r.level)
	check("bad bulk request refused", not EconomyLogic.buyUpgrade(q, "Income", 7).ok and not EconomyLogic.buyUpgrade(q, "Nope", 1).ok)
	local spent = q.money
	check("Power and Speed are trained, not sold (ASK-47)", EconomyLogic.buyUpgrade(q, "Power", 1).reason == "bad_kind" and EconomyLogic.buyUpgrade(q, "Speed", "MAX").reason == "bad_kind" and q.money == spent and q.power == Config.Balance.StartPower)
	local z = profile()
	local startMoney = z.money
	z.upgrades.Income = 10
	for _ = 1, 120 do EconomyLogic.accrue(z, 1) end
	check("empty base earns zero for 120 seconds", z.money == startMoney and EconomyLogic.totalRate(z) == 0 and EconomyLogic.snapshot(z).effectiveRate == 0)
	table.insert(z.inventory, item("stored"))
	for _ = 1, 120 do EconomyLogic.accrue(z, 1) end
	check("stored creature earns zero", z.money == startMoney and EconomyLogic.totalRate(z) == 0)
	z.lastLogout = 1000
	EconomyLogic.accountOffline(z, 4600)
	check("empty base earns zero offline", z.offline.pending == 0)
	EconomyLogic.place(z, "stored", 1)
	local rate = EconomyLogic.totalRate(z)
	EconomyLogic.accrue(z, 4)
	check("placed creature earns correct rate", rate > 0 and math.abs(z.padCash["1"] - 4 * rate) < 0.001)
	EconomyLogic.unplace(z, 1)
	local removedMoney = z.money
	for _ = 1, 120 do EconomyLogic.accrue(z, 1) end
	check("removal stops income immediately", z.money == removedMoney and EconomyLogic.totalRate(z) == 0)
	local s = profile()
	table.insert(s.inventory, item("a", "Rare"))
	table.insert(s.inventory, item("b"))
	EconomyLogic.place(s, "a", nil)
	EconomyLogic.accrue(s, 4)
	check("pad stores income", s.padCash["1"] == 100)
	check("collect once", EconomyLogic.collect(s, 1).ok and s.money >= 100 and not EconomyLogic.collect(s, 1).ok)
	check("swap to empty pad", EconomyLogic.swap(s, 1, 5).ok and s.placements["5"] == "a")
	EconomyLogic.favorite(s, "b", true)
	check("favourite protected", EconomyLogic.sell(s, "b").reason == "favorite")
	local m0 = s.money
	check("sell pays once", EconomyLogic.sell(s, "a").ok and s.money == m0 + Config.Economy.Sell.Rare and not EconomyLogic.sell(s, "a").ok)
	local m2: any = DataService.migrate({ version = 2, money = 9, inventory = { { id = "x", creature = "a", rarity = "Common", distance = 1, acquired = 0, placed = true } } })
	check("v2 -> current keeps fields and gives placed items pads", m2 ~= nil and m2.version == Config.Data.Version and m2.money == 9 and m2.placements["1"] == "x" and m2.baseLevel == 1)

	-- Equip best (ASK-54): a full base of Commons takes the Rare and the Epic; two Commons go back to storage.
	local eb = profile()
	for i = 1, EconomyLogic.slots(eb) do
		table.insert(eb.inventory, item("c" .. i))
		EconomyLogic.place(eb, "c" .. i, nil)
	end
	table.insert(eb.inventory, item("r", "Rare"))
	table.insert(eb.inventory, item("e", "Epic"))
	eb.padCash["2"] = 30
	local ebCount, ebMoney = #eb.inventory, eb.money
	check("equip best: a full base refuses a plain place", EconomyLogic.place(eb, "r", nil).reason == "base_full")
	local ebr = EconomyLogic.equipBest(eb)
	local stored = 0
	for _, it in eb.inventory do
		if not it.placed then
			stored += 1
		end
	end
	check("equip best: the stronger two go on, two weakest go to storage", ebr.ok and #ebr.placed == 2 and #ebr.removed == 2 and #eb.inventory == ebCount and stored == 2)
	check("equip best: income rises and the removed pad cash is banked", EconomyLogic.totalRate(eb) == (EconomyLogic.slots(eb) - 2) * EconomyMath.itemIncome("Common", nil) + EconomyMath.itemIncome("Rare", nil) + EconomyMath.itemIncome("Epic", nil) and eb.money - ebMoney == ebr.collected)
	check("equip best: a second press changes nothing", EconomyLogic.equipBest(eb).reason == "already_best")

	-- Spit styles (ASK-54): bonuses off by default, only the equipped unlocked style counts, Galaxy stays cosmetic.
	local sb = profile()
	local fireIndex, galaxyIndex = 0, 0
	for i, st in WorldData.spitStyles do
		if st.id == "fire" then fireIndex = i elseif st.id == "galaxy" then galaxyIndex = i end
	end
	sb.bestDistance = WorldData.zones[galaxyIndex - 1].upper + 1
	sb.spit = "fire"
	local none = EconomyLogic.styleBonus(sb)
	check("spit style bonus is off by default", Config.SpitStyleBonus.SpitBonusEnabled == 0 and none.distance == 0 and none.wallSlow == 0 and none.luck == 0 and none.mutation == 0)
	Config.SpitStyleBonus.SpitBonusEnabled = 1
	local fire = EconomyLogic.styleBonus(sb)
	sb.spit = "galaxy"
	local galaxy = EconomyLogic.styleBonus(sb)
	sb.spit, sb.bestDistance = "fire", 0
	local locked = EconomyLogic.styleBonus(sb)
	Config.SpitStyleBonus.SpitBonusEnabled = 0
	check("spit style bonus: Fire +5% distance when on; Galaxy and a locked style give nothing", fire.distance == 0.05 and galaxy.distance == 0 and galaxy.luck == 0 and locked.distance == 0 and fireIndex > 1)
	local seenP = profile()
	seenP.bestDistance = WorldData.zones[fireIndex - 1].upper + 1
	check("spit style notice: a locked style cannot be marked seen", EconomyLogic.markSpitSeen(seenP, "galaxy").reason == "locked")
	local ms = EconomyLogic.markSpitSeen(seenP, "fire")
	check("spit style notice: marking the newest marks the earlier unlocked ones, once", ms.ok and seenP.spitSeen.fire and seenP.spitSeen.slime and EconomyLogic.markSpitSeen(seenP, "fire").reason == "nothing")
	check("spitSeen survives migration and defaults to a table", type((DataService.migrate({ version = 1 }) :: any).spitSeen) == "table")

	local mig: any = DataService.migrate({ version = 2, money = 1e6, power = 300, speedLevel = 150, inventory = {} })
	check("migrated stats are kept and the save starts on the tiers it qualifies for", mig.power == 300 and mig.speedLevel == 150 and mig.spitPlatformTier == 8 and mig.treadmillTier == 8)
	local sold = profile()
	table.insert(sold.inventory, item("o", "Rare"))
	EconomyLogic.place(sold, "o", nil)
	sold.lastLogout = 1000
	EconomyLogic.accountOffline(sold, 1000 + 12 * 3600)
	local earned = sold.offline.pending
	EconomyLogic.sell(sold, "o")
	sold.lastLogout = 900000
	EconomyLogic.accountOffline(sold, 900000 + 3600)
	check("unclaimed offline earnings survive an empty base", earned > 0 and sold.offline.pending == earned)
	local late = profile()
	check("snapshot lists spit styles and only the cash upgrades", #EconomyLogic.snapshot(late).spit.styles == 16 and EconomyLogic.snapshot(late).upgrades.Power == nil and EconomyLogic.snapshot(late).upgrades.Luck ~= nil)

	check("luck bumps a rarity one tier", EconomyMath.rollOutcome("Rare", 10, 0, 0, 0.99, 0).rarity == "Epic" and EconomyMath.rollOutcome("Rare", 0, 0, 0, 0.99, 0).rarity == "Rare")
	check("top tier cannot be bumped", EconomyMath.rollOutcome("Transcendent", 25, 0, 0, 0.99, 0).rarity == "Transcendent")
	check("mutation rolls", EconomyMath.rollOutcome("Common", 0, 0, 0.99, 0.001, 0).mutation == "Golden" and EconomyMath.rollOutcome("Common", 0, 0, 0.99, 0.5, 0).mutation == nil)
	check("assist bonus", EconomyMath.assistBonus(0) == 0 and EconomyMath.assistBonus(20) > 0)
	local full = profile()
	for i = 1, Config.Economy.StartStorage do
		table.insert(full.inventory, item("f" .. i))
	end
	check("storage enforced then bought", not EconomyLogic.hasRoom(full) and (function()
		full.money = 1e6
		EconomyLogic.buyUpgrade(full, "Storage", 1)
		return EconomyLogic.hasRoom(full)
	end)())
	local zp = profile()
	table.insert(zp.inventory, { id = "z", creature = "Omega Omelette", rarity = "Transcendent", distance = 60000, acquired = 1 })
	local items: any = EconomyLogic.snapshot(zp).items
	check("snapshot items carry distance and exclusive (rebirth zone goal)", items[1].distance == 60000 and items[1].exclusive == false)
	local resolved = true
	for _, e in WorldData.roster do
		local id, vol, pitch = WorldData.soundSpec(e)
		if not (table.find(WorldData.idles, e.idle) and WorldData.carryScales[e.carry] and id ~= "" and vol > 0 and pitch > 0 and e.icon == "viewport:" .. e.id) then
			resolved = false
		end
	end
	check("catalog fields resolve", resolved)
	local iconOk, icon = pcall(CreatureModel.icon, WorldData.roster[1])
	check("icon builds", iconOk and (icon :: ViewportFrame):FindFirstChildOfClass("Camera") ~= nil)

	-- Persistence boundary: the real DataService load/save/release against an injected backend that
	-- serialises through JSON like a DataStore (string keys, no sparse arrays, no shared tables).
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
		local user = { UserId = -77 } :: any
		-- a stored v2 profile (as written by the previous version) loads and migrates
		store["player_-77"] = HttpService:JSONEncode({ profile = { version = 2, money = 500, power = 14, speedLevel = 2, bestDistance = 40, settings = { reducedCameraMotion = false }, lastLogout = 0,
			inventory = { { id = "m1", creature = "Toasty Toado", rarity = "Common", distance = 5, acquired = 1, placed = true } } } })
		local e1 = DataService.load(user)
		local p1: any = e1.profile
		check("persist: v2 record migrates on load", not e1.loadFailed and p1.version == Config.Data.Version and p1.placements["1"] == "m1" and p1.power == 14)
		table.insert(p1.inventory, { id = "m2", creature = "Flamingo Fridge", rarity = "Rare", distance = 5, acquired = 1, mutation = "Golden", favorite = true })
		EconomyLogic.place(p1, "m2", 5)
		p1.money = 1e6
		EconomyLogic.buyUpgrade(p1, "Income", 5)
		EconomyLogic.buyUpgrade(p1, "Luck", 5)
		EconomyLogic.buyUpgrade(p1, "Base", 1)
		p1.treadmillTier, p1.speedLevel = 3, 7.5 -- training fields round-trip with the save
		EconomyLogic.accrue(p1, 9)
		EconomyLogic.equipSpit(p1, "basic")
		p1.offline.pending = 1234
		DataService.markDirty(user)
		local function same(x: any, y: any): boolean -- deep equality, numbers within float noise (DataStore JSON)
			if type(x) == "number" and type(y) == "number" then
				return math.abs(x - y) <= 1e-9 * math.max(1, math.abs(x))
			elseif type(x) == "table" and type(y) == "table" then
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
		local before: any = { placements = p1.placements, padCash = p1.padCash, upgrades = p1.upgrades, inventory = p1.inventory, baseLevel = p1.baseLevel, money = p1.money, power = p1.power }
		before = HttpService:JSONDecode(HttpService:JSONEncode(before)) -- detach from the live profile
		DataService.release(user) -- saves, stamps lastLogout, drops the lock
		local e2 = DataService.load(user)
		local p2: any = e2.profile
		local after: any = { placements = p2.placements, padCash = p2.padCash, upgrades = p2.upgrades, inventory = p2.inventory, baseLevel = p2.baseLevel, money = p2.money, power = p2.power }
		check("persist: placements, pad cash, upgrades, inventory, base level, money survive rejoin", same(before, after) and p2.baseLevel == 2 and p2.upgrades.Income == 5 and p2.padCash["5"] ~= nil)
		check("persist: training tiers and stats survive rejoin (v8)", p2.treadmillTier == 3 and p2.speedLevel == 7.5 and p2.spitPlatformTier == 2) -- power 14 qualified for tier 2 at migration
		check("persist: favourite and mutation survive", p2.inventory[2].favorite == true and p2.inventory[2].mutation == "Golden")
		check("persist: logout time stamped", p2.lastLogout > 0)
		p2.lastLogout = os.time() - 24 * 3600
		local acc = EconomyLogic.accountOffline(p2, os.time())
		local pending = p2.offline.pending
		check("persist: offline accounted after rejoin", acc.ok and pending > 1234)
		local claim = EconomyLogic.claimOffline(p2, os.time())
		DataService.markDirty(user)
		DataService.release(user)
		local e3 = DataService.load(user)
		local p3: any = e3.profile
		check("persist: claim stamp survives and the claim cannot repeat", claim.ok and p3.offline.pending == 0 and p3.offline.claimedAt > 0 and not EconomyLogic.claimOffline(p3, os.time()).ok)
		-- the second release stamped a new logout time: it is accounted once, then never again
		local first = EconomyLogic.accountOffline(p3, os.time() + 3600)
		check("persist: each logout is accounted once", first.ok and not EconomyLogic.accountOffline(p3, os.time() + 99999).ok)
		DataService.release(user)
		DataService.setBackend(nil)
	end

	-- World
	check("roster >= 100", #WorldData.roster >= 100)
	local sigs: { [string]: boolean } = {}
	local distinct = 0
	local builtOk = true
	for _, e in WorldData.roster do
		if not sigs[e.signature] then
			sigs[e.signature] = true
			distinct += 1
		end
		local ok, model = pcall(CreatureModel.build, e)
		if not ok or #(model :: Model):GetChildren() < 5 then
			builtOk = false
		else
			(model :: Model):Destroy()
		end
	end
	check("every roster entry is a distinct finished model", distinct == #WorldData.roster and builtOk)
	check("12 zones contiguous", #WorldData.zones == 12 and WorldData.zones[12].localHi == Config.World.AlleyLength)
	local contiguous = true
	for i = 2, 12 do
		if WorldData.zones[i].lower ~= WorldData.zones[i - 1].upper or WorldData.zones[i].localLo ~= WorldData.zones[i - 1].localHi then
			contiguous = false
		end
	end
	check("zone bounds contiguous", contiguous)
	check("1:1 early", WorldData.localDistance(300) == 300)
	local zone, offset = WorldData.segmentFor(30000)
	check("late-game segment", zone.rarity == "Cosmic" and offset >= 0 and WorldData.localDistance(1e9) < Config.World.AlleyLength)
	check("16 spit styles (12 earned, 4 store styles appended)", #WorldData.spitStyles == 16 and WorldData.spitStyles[12].id == "cosmic" and WorldData.spitStyles[16].id == "candy_pop")
	-- Title: a plaza left by an older build keeps its parts but gets the current title on both faces.
	local WorldBuilder = require(SSS.Server.WorldBuilder)
	local lobby = Instance.new("Folder")
	local oldPlaza = Instance.new("Model")
	oldPlaza.Name = "Plaza"
	oldPlaza.Parent = lobby
	local sign = Instance.new("Part")
	sign.Name = "FountainSign"
	sign.Parent = oldPlaza
	for _, gname in { "Gui", "GuiB" } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = gname
		gui.Parent = sign
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Text = "SPIT A BRAINROT!"
		label.Parent = gui
	end
	WorldBuilder.buildPlaza(lobby)
	local front = sign:FindFirstChild("Gui") and (sign :: any).Gui:FindFirstChild("Text")
	local back = sign:FindFirstChild("GuiB") and (sign :: any).GuiB:FindFirstChild("Text")
	check(
		"existing plaza sign retitled",
		front ~= nil and back ~= nil and front.Text == "Spit a Brainrot" and back.Text == "Spit a Brainrot" and #lobby:GetChildren() == 1
	)
	lobby:Destroy()
	BonusLogic.restore(liveBonus)
	return failures
end
