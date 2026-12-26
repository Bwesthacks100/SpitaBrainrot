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
	return { owned = {}, timed = {}, receipts = {}, pendingTiers = 0 }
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

local function timedLeft(profile: any, key: string, now: number): number
	local t = if profile.store then profile.store.timed[key] else nil
	return if t and t > now then t - now else 0
end

-- ---- what an entitlement does (read by the economy, the shot and the chase) ----

local function pass(profile: any, effect: string): any?
	for _, p in Config.Products do
		if p.Effect == effect and p.Kind == "pass" and owns(profile, p.Key) then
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

function StoreLogic.canPrompt(profile: any, p: any): boolean
	return profile ~= nil and (p.Effect ~= "treadmillTier" or
		((profile.store.pendingTiers or 0) == 0 and profile.treadmillTier + p.Value <= TrainingMath.maxTier("Treadmill")))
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
	for _, p in Config.Products do
		if p.Effect == "timedIncome" and timedLeft(profile, p.Key, now) > 0 then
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
	for _, t in Config.Products do
		if t.Effect == "timedSpeed" and timedLeft(profile, t.Key, now) > 0 then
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

-- Spit styles owned through a pass (applied to profile.cosmetics by syncPass).
function StoreLogic.cosmetics(profile: any): { string }
	local out = {}
	for _, p in Config.Products do
		if p.Effect == "cosmetic" and owns(profile, p.Key) then
			table.insert(out, p.Value)
		end
	end
	return out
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
	if ownedByPlatform and p.Effect == "cosmetic" then
		profile.cosmetics[p.Value] = true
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
		local start = math.max(now, profile.store.timed[p.Key] or 0)
		profile.store.timed[p.Key] = math.min(start + p.Seconds, now + K.TimedBoostMaxSeconds)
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
		table.insert(out, {
			key = p.Key, name = p.Name, desc = StoreLogic.describe(p), kind = p.Kind, available = ok, reason = why,
			effect = p.Effect, value = p.Value, id = p.Id, hidden = not StoreLogic.canPrompt(profile, p), pendingTiers = profile.store.pendingTiers,
			owned = owns(profile, p.Key), timedLeft = timedLeft(profile, p.Key, now),
		})
	end
	return out
end

return StoreLogic
