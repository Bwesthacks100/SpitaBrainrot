--!strict
-- Pure Store rules, server authority. The catalog is Config.Products; a product can only be bought
-- when it is verified, enabled AND has a real Roblox id (none do yet). Entitlements live in the
-- profile (`store`): passes are re-read from Roblox by the server (`syncPass`), developer products
-- arrive through `processReceipt`, which is idempotent through a receipt log. Nothing a client sends
-- ever grants anything. tests/node/storemirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local WorldData = require(Shared:WaitForChild("WorldData"))

local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local K = Config.Store
local StoreLogic = {}

export type Result = { ok: boolean, decision: string, reason: string?, [string]: any }
export type Ctx = { now: number, eligible: boolean, fault: (() -> ())? }

-- Server clock for the multipliers below (tests replace it).
StoreLogic.clock = function(): number
	return os.time()
end

function StoreLogic.defaults(): { [string]: any }
	return { owned = {}, timed = {}, receipts = {}, granted = {}, pendingTiers = 0 }
end

function StoreLogic.clean(raw: any)
	if type(raw.store) ~= "table" then
		raw.store = StoreLogic.defaults()
	end
	for k, v in StoreLogic.defaults() do
		if type(raw.store[k]) ~= type(v) then
			raw.store[k] = v
		end
	end
	-- A timer that used to be named after its product (income_hour) now lives on the shared timer: keep the later end.
	for _, p in Config.Products do
		local old = raw.store.timed[p.Key]
		if p.Timer and p.Timer ~= p.Key and old ~= nil then
			if type(old) == "number" and Util.isFiniteNumber(old) then
				raw.store.timed[p.Timer] = math.max(raw.store.timed[p.Timer] or 0, old)
			end
			raw.store.timed[p.Key] = nil
		end
	end
end

function StoreLogic.product(key: any): any?
	for _, p in Config.Products do
		if p.Key == key then
			return p
		end
	end
	return nil
end

-- A product with no id can never match: a missing id is never "found".
function StoreLogic.productById(id: any): any?
	if not Util.isFiniteNumber(id) then
		return nil
	end
	for _, p in Config.Products do
		if p.Id ~= nil and p.Id == id then
			return p
		end
	end
	return nil
end

-- (available, reason): why a product cannot be bought right now.
function StoreLogic.availability(p: any): (boolean, string?)
	if not p.Enabled then
		return false, "disabled"
	end
	if p.Id == nil then
		return false, "no_id"
	end
	if K.RulesVerified ~= 1 then
		return false, "unverified"
	end
	return true, nil
end

local function owns(profile: any, key: string): boolean
	return profile.store ~= nil and profile.store.owned[key] == true
end

-- Owned directly, or listed in the Includes of an owned bundle.
local function has(profile: any, key: string): boolean
	if owns(profile, key) then
		return true
	end
	for _, b in Config.Products do
		if b.Includes and owns(profile, b.Key) and table.find(b.Includes, key) then
			return true
		end
	end
	return false
end

-- The timer a timed product or grant adds to: products that share a Timer share one end time and one cap.
local function timerOf(p: any): string
	return p.Timer or p.Key
end

-- Same, for a grant, which names its product by Key.
local function grantTimer(g: any): string
	local p = StoreLogic.product(g.Key)
	return if p then timerOf(p) else g.Key
end

local function timedLeft(profile: any, key: string, now: number): number
	local t = if profile.store then profile.store.timed[key] else nil
	return if t and t > now then t - now else 0
end

-- ---- what an entitlement does (read by the economy, the shot and the chase) ----

local function pass(profile: any, effect: string): any?
	for _, p in Config.Products do
		if p.Effect == effect and p.Kind == "pass" and has(profile, p.Key) then
			return p
		end
	end
	return nil
end

-- The shop text for a product: {value} becomes the entry's Value.
function StoreLogic.describe(p: any): string
	return (string.gsub(p.Desc, "{value}", tostring(p.Value)))
end

function StoreLogic.quantum(profile: any): number
	local p = pass(profile, "quantum")
	return if p then p.Value else 1
end

-- Never discard a paid tier if ordinary progress or another receipt fills the cap.
function StoreLogic.deliverTiers(profile: any)
	local tier = TrainingMath.cleanTier("Treadmill", profile.treadmillTier)
	local pending = profile.store.pendingTiers or 0
	local delivered = math.min(pending, TrainingMath.maxTier("Treadmill") - tier)
	profile.treadmillTier = tier + delivered
	profile.store.pendingTiers = pending - delivered
end

local function hasAll(profile: any, keys: { string }): boolean
	for _, key in keys do
		if not has(profile, key) then
			return false
		end
	end
	return true
end

-- A bundle is offered only while it still adds something (some Include missing), its Needs are owned and its Unless are not all owned.
function StoreLogic.canPrompt(profile: any, p: any): boolean
	if profile == nil then
		return false
	end
	if p.Includes and hasAll(profile, p.Includes) then
		return false
	end
	if p.Needs and not hasAll(profile, p.Needs) then
		return false
	end
	if p.Unless and hasAll(profile, p.Unless) then
		return false
	end
	return p.Effect ~= "treadmillTier" or
		((profile.store.pendingTiers or 0) == 0 and profile.treadmillTier + p.Value <= TrainingMath.maxTier("Treadmill"))
end

function StoreLogic.income(profile: any): number
	local now = StoreLogic.clock()
	local m = 1
	local money = pass(profile, "money")
	if money then
		m *= money.Value
	end
	local vip = pass(profile, "vip")
	if vip then
		m *= 1 + K.VipIncome
	end
	local seen: { [string]: boolean } = {}
	for _, p in Config.Products do
		local timer = timerOf(p)
		if p.Effect == "timedIncome" and not seen[timer] and timedLeft(profile, timer, now) > 0 then
			seen[timer] = true -- one multiplier per timer, however many products feed it
			m *= p.Value
		end
	end
	return m
end

function StoreLogic.power(profile: any): number
	local p = pass(profile, "power")
	return if p then p.Value else 1
end

function StoreLogic.speed(profile: any): number
	local now = StoreLogic.clock()
	local m = 1
	local p = pass(profile, "speed")
	if p then
		m *= p.Value
	end
	local seen: { [string]: boolean } = {}
	for _, t in Config.Products do
		local timer = timerOf(t)
		if t.Effect == "timedSpeed" and not seen[timer] and timedLeft(profile, timer, now) > 0 then
			seen[timer] = true
			m *= t.Value
		end
	end
	return m
end

function StoreLogic.storageBonus(profile: any): number
	local p = pass(profile, "storage")
	return if p then p.Value else 0
end

function StoreLogic.slotBonus(profile: any): number
	local p = pass(profile, "slots")
	return if p then p.Value else 0
end

function StoreLogic.offlineBonus(profile: any): number
	local p = pass(profile, "offline")
	return if p then p.Value else 0
end

function StoreLogic.autoCollect(profile: any): boolean
	return pass(profile, "autocollect") ~= nil
end

function StoreLogic.isVip(profile: any): boolean
	return pass(profile, "vip") ~= nil
end

-- Spit style ids a product sells: its own Value (a cosmetic pass) or its Styles (a bundle).
local function stylesOf(p: any): { string }
	local out = if p.Effect == "cosmetic" then { p.Value } else table.clone(p.Styles or {})
	for _, key in p.Includes or {} do
		local inc = StoreLogic.product(key)
		if inc and inc.Effect == "cosmetic" then
			table.insert(out, inc.Value)
		end
	end
	return out
end

-- Spit styles owned through a pass or a bundle (applied to profile.cosmetics by syncPass).
function StoreLogic.cosmetics(profile: any): { string }
	local out = {}
	for _, p in Config.Products do
		if p.Kind == "pass" and has(profile, p.Key) then
			for _, id in stylesOf(p) do
				if not table.find(out, id) then
					table.insert(out, id)
				end
			end
		end
	end
	return out
end

-- A style the calendar gives away is earned for free, so a refund never takes it back.
local function earnedFree(id: string): boolean
	for _, r in Config.CalendarRewards do
		if r.Cosmetic == id then
			return true
		end
	end
	return false
end

-- A style outside the player's reach once its cosmetic flag is gone: a paid one always, an earned one by distance.
local function lockedWithoutFlag(profile: any, id: string): boolean
	for i, s in WorldData.spitStyles do
		if s.id == id then
			if s.paid then
				return true
			end
			local zone = WorldData.zones[i - 1]
			return i > 1 and (zone == nil or profile.bestDistance <= zone.upper)
		end
	end
	return false
end

-- Hands over the one-time grants of a bundle. `store.granted` makes a re-sync, a rejoin or an
-- unrefund-then-rebuy a no-op, so a grant is paid once per account.
local function applyGrants(profile: any, p: any)
	for _, g in p.Grants or {} do
		local flag = p.Key .. "/" .. g.Key
		if not profile.store.granted[flag] then
			if g.Effect == "timedIncome" or g.Effect == "timedSpeed" then
				local now = StoreLogic.clock()
				local timer = grantTimer(g)
				local start = math.max(now, profile.store.timed[timer] or 0)
				profile.store.timed[timer] = math.min(start + g.Seconds, now + K.TimedBoostMaxSeconds)
			else
				error("not a grantable effect: " .. tostring(g.Effect))
			end
			profile.store.granted[flag] = true
		end
	end
end

-- ---- passes: the server re-reads ownership from Roblox and records it here ----

-- `owned` must come from the platform (UserOwnsGamePassAsync), never from a client message.
function StoreLogic.syncPass(profile: any, key: any, ownedByPlatform: boolean): Result
	local p = StoreLogic.product(key)
	if not p or p.Kind ~= "pass" then
		return { ok = false, decision = "none", reason = "unknown_product" }
	end
	local ok, why = StoreLogic.availability(p)
	if not ok then
		return { ok = false, decision = "none", reason = why }
	end
	profile.store.owned[p.Key] = if ownedByPlatform then true else nil
	if ownedByPlatform then
		for _, id in StoreLogic.cosmetics(profile) do
			profile.cosmetics[id] = true
		end
		applyGrants(profile, p)
	else
		-- A refunded pass takes its styles back unless another owned pass or a free reward still covers them.
		local still = StoreLogic.cosmetics(profile)
		for _, id in stylesOf(p) do
			if not table.find(still, id) and not earnedFree(id) then
				profile.cosmetics[id] = nil
				if profile.spit == id and lockedWithoutFlag(profile, id) then
					profile.spit = "basic"
				end
			end
		end
	end
	return { ok = true, decision = "none" }
end

-- ---- developer products: ProcessReceipt ----

local function notProcessed(reason: string): Result
	return { ok = false, decision = "not_processed", reason = reason }
end

local function applyProduct(profile: any, p: any, now: number)
	if p.Effect == "treadmillTier" then
		profile.store.pendingTiers = (profile.store.pendingTiers or 0) + p.Value
		StoreLogic.deliverTiers(profile)
	elseif p.Effect == "cash" then
		profile.money += p.Money
	elseif p.Effect == "timedIncome" or p.Effect == "timedSpeed" then
		local timer = timerOf(p)
		local start = math.max(now, profile.store.timed[timer] or 0)
		profile.store.timed[timer] = math.min(start + p.Seconds, now + K.TimedBoostMaxSeconds)
	else
		error("not a developer-product effect: " .. tostring(p.Effect))
	end
end

-- The decision for one receipt. "granted" means Roblox may treat it as done (the caller saves first);
-- anything else makes Roblox offer the receipt again later. A receipt id is granted at most once.
function StoreLogic.processReceipt(profile: any?, info: any, ctx: Ctx): Result
	if type(info) ~= "table" or type(info.PurchaseId) ~= "string" or info.PurchaseId == "" or #info.PurchaseId > 128 then
		return notProcessed("bad_receipt")
	end
	if profile == nil then
		return notProcessed("no_profile")
	end
	local logged = profile.store.receipts[info.PurchaseId]
	if logged ~= nil then
		return { ok = true, decision = "granted", duplicate = true, key = logged.key } -- a repeat is acknowledged, never paid again
	end
	if not ctx.eligible then
		return notProcessed("ineligible")
	end
	local p = StoreLogic.productById(info.ProductId)
	if not p then
		return notProcessed("unknown_product")
	end
	local ok, why = StoreLogic.availability(p)
	if not ok then
		return notProcessed(why or "unavailable")
	end
	if p.Kind ~= "product" then
		return notProcessed("not_a_product")
	end
	local backup = Util.deepCopy(profile)
	local done, err = pcall(function()
		applyProduct(profile, p, ctx.now)
		profile.store.receipts[info.PurchaseId] = { key = p.Key, at = ctx.now }
		if ctx.fault then
			ctx.fault()
		end
	end)
	if not done then
		Util.restoreInto(profile, backup)
		return notProcessed("failed")
	end
	-- The receipt log is the only proof a purchase was granted and is never trimmed: Roblox may redeliver
	-- any receipt that was not acknowledged, however many purchases came after it.
	return { ok = true, decision = "granted", duplicate = false, key = p.Key }
end

-- A prompt the player closed or that failed. No receipt exists, so nothing changes.
function StoreLogic.promptFinished(_profile: any, _key: any, purchased: boolean): Result
	return { ok = purchased, decision = "none", reason = if purchased then nil else "cancelled" }
end

-- What the store window shows. Unavailable products are listed as such, never hidden or priced.
function StoreLogic.snapshot(profile: any, now: number): { any }
	local out = {}
	for _, p in Config.Products do
		local ok, why = StoreLogic.availability(p)
		local parts = nil
		if p.Includes then
			parts = {}
			for _, key in p.Includes do
				local inc = StoreLogic.product(key)
				table.insert(parts, { key = key, name = if inc then inc.Name else key, owned = has(profile, key) })
			end
		end
		table.insert(out, {
			parts = parts,
			key = p.Key, name = p.Name, desc = StoreLogic.describe(p), kind = p.Kind, available = ok, reason = why,
			effect = p.Effect, value = p.Value, styles = p.Styles, id = p.Id, hidden = not StoreLogic.canPrompt(profile, p), pendingTiers = profile.store.pendingTiers,
			owned = owns(profile, p.Key), timedLeft = timedLeft(profile, timerOf(p), now),
		})
	end
	return out
end

return StoreLogic
