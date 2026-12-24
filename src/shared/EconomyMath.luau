--!strict
-- Pure economy maths shared by server (authority) and client (display). No Instances, no clocks.
-- tests/node/mirror.js mirrors every function here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))

local EconomyMath = {}

export type Plan = { ok: boolean, reason: string?, count: number, cost: number, newLevel: number }

local function spec(kind: string): any?
	return (Config.Upgrades :: any)[kind]
end

-- The upgrades cash can buy. Power and Speed are not among them (ASK-47): the spit platform and the treadmill raise
-- those stats (TrainingMath); their Config.Upgrades rows only read old saved levels.
function EconomyMath.kinds(): { string }
	return { "Luck", "Offline", "Storage", "Base", "Mutation", "Assist", "Income" }
end

function EconomyMath.isKind(kind: any): boolean
	return type(kind) == "string" and table.find(EconomyMath.kinds(), kind) ~= nil
end

function EconomyMath.mutationFactor(mutation: string?): number
	local f = (Config.Mutations :: any)[mutation or "Normal"]
	return if type(f) == "number" then f else 1
end

-- Income per second of one creature: rarity income times the mutation factor.
function EconomyMath.itemIncome(rarity: string, mutation: string?): number
	local base = (Config.Income :: any)[rarity]
	if type(base) ~= "number" then
		return 0
	end
	return base * EconomyMath.mutationFactor(mutation)
end

function EconomyMath.sellPrice(rarity: string, mutation: string?): number
	local base = (Config.Economy.Sell :: any)[rarity]
	if type(base) ~= "number" then
		return 0
	end
	return base * EconomyMath.mutationFactor(mutation)
end

-- Base total: sum of income over occupied pads. `incomes` holds one number per occupied pad.
function EconomyMath.baseTotal(incomes: { number }): number
	local sum = 0
	for _, v in incomes do
		sum += v
	end
	return sum
end

function EconomyMath.slotCount(baseLevel: number): number
	local slots = Config.Economy.Slots
	local i = math.floor(Util.clamp(baseLevel, 1, #slots))
	return slots[i]
end

-- Level -> effect helpers (levels are the purchased count, 0 = none).
function EconomyMath.incomeMultiplier(level: number): number
	return 1 + Config.Upgrades.Income.Step * level
end

function EconomyMath.offlineRate(level: number): number
	return math.min(1, Config.Economy.OfflineRate + Config.Upgrades.Offline.Step * level)
end

function EconomyMath.storageCapacity(level: number): number
	return Config.Economy.StartStorage + Config.Upgrades.Storage.Step * level
end

function EconomyMath.powerFor(level: number): number
	return Config.Balance.StartPower + Config.Upgrades.Power.Step * level + Config.Economy.PowerCurve * level * level
end

function EconomyMath.speedFor(level: number): number
	return Config.Balance.StartSpeedLevel + Config.Upgrades.Speed.Step * level + Config.Economy.SpeedCurve * level * level
end

-- ---- Effects with gameplay consumers ----

-- Chance that a find is bumped one rarity tier (consumed when the creature is rolled).
function EconomyMath.luckChance(level: number): number
	return math.min(Config.Economy.LuckCap, Config.Upgrades.Luck.Step * level)
end

function EconomyMath.mutationChance(level: number): number
	return math.min(Config.Economy.MutationCap, Config.Economy.BaseMutationChance + Config.Upgrades.Mutation.Step * level)
end

-- Added to the charge meter (clamped to 1) before the tier is chosen; the server and the client
-- meter apply the same bonus.
function EconomyMath.assistBonus(level: number): number
	return Config.Upgrades.Assist.Step * level
end

-- Inventory capacity is enforced when a run starts (ShotService) and shown by the manager.
function EconomyMath.hasRoom(owned: number, storageLevel: number): boolean
	return owned < EconomyMath.storageCapacity(storageLevel)
end

local MUTATIONS = { "Golden", "Diamond", "Frozen", "Toxic", "Electric", "Lava", "Rainbow", "Galaxy", "Glitched", "Celestial" }
EconomyMath.mutationNames = MUTATIONS

-- Weighted by 1 / income factor: the bigger the factor, the rarer the mutation.
function EconomyMath.pickMutation(roll: number): string
	local total = 0
	for _, name in MUTATIONS do
		total += 1 / EconomyMath.mutationFactor(name)
	end
	local x = Util.clamp(roll, 0, 0.999999) * total
	for _, name in MUTATIONS do
		x -= 1 / EconomyMath.mutationFactor(name)
		if x < 0 then
			return name
		end
	end
	return MUTATIONS[#MUTATIONS]
end

function EconomyMath.nextRarity(rarity: string): string?
	for i, r in Config.Rarity do
		if r.Name == rarity then
			local n = Config.Rarity[i + 1]
			return n and n.Name or nil
		end
	end
	return nil
end

export type Outcome = { rarity: string, mutation: string?, jackpot: boolean }

-- The creature roll at Reveal: Luck may lift the rarity one tier, the Mutation chance may mutate
-- it. r1..r2 are independent rolls in [0, 1); r3 picks which mutation.
function EconomyMath.rollOutcome(zoneRarity: string, luckLevel: number, mutationLevel: number, r1: number, r2: number, r3: number): Outcome
	local rarity, jackpot = zoneRarity, false
	local up = EconomyMath.nextRarity(zoneRarity)
	if up and r1 < EconomyMath.luckChance(luckLevel) then
		rarity, jackpot = up, true
	end
	local mutation: string? = nil
	if r2 < EconomyMath.mutationChance(mutationLevel) then
		mutation = EconomyMath.pickMutation(r3)
	end
	return { rarity = rarity, mutation = mutation, jackpot = jackpot }
end

function EconomyMath.effect(kind: string, level: number): number
	local s = spec(kind)
	if not s then
		return 0
	end
	if kind == "Power" then
		return EconomyMath.powerFor(level)
	elseif kind == "Speed" then
		return EconomyMath.speedFor(level)
	elseif kind == "Offline" then
		return EconomyMath.offlineRate(level)
	elseif kind == "Storage" then
		return EconomyMath.storageCapacity(level)
	elseif kind == "Income" then
		return EconomyMath.incomeMultiplier(level)
	elseif kind == "Base" then
		return EconomyMath.slotCount(level + 1)
	end
	if kind == "Luck" then
		return EconomyMath.luckChance(level)
	elseif kind == "Mutation" then
		return EconomyMath.mutationChance(level)
	end
	return EconomyMath.assistBonus(level)
end

-- Geometric price of the purchase that takes `level` -> `level + 1`.
function EconomyMath.upgradeCost(kind: string, level: number): number
	local s = spec(kind)
	if not s or level < 0 then
		return math.huge
	end
	return math.floor(s.Base * s.Growth ^ level)
end

function EconomyMath.maxLevel(kind: string): number
	local s = spec(kind)
	return if s then s.MaxLevel else 0
end

-- Bulk purchase. `request` is one of Config.Economy.BulkSteps or "MAX". Fixed counts are
-- all-or-nothing (clamped to the levels left); MAX buys as many as are affordable. The summed
-- cost never exceeds `money` and is the exact amount the caller must deduct.
function EconomyMath.plan(kind: string, level: number, money: number, request: any): Plan
	local none = { ok = false, reason = "", count = 0, cost = 0, newLevel = level }
	local s = spec(kind)
	if not s then
		none.reason = "bad_kind"
		return none
	end
	if not Util.isFiniteNumber(money) or money < 0 or not Util.isFiniteNumber(level) or level < 0 then
		none.reason = "bad_state"
		return none
	end
	local want: number
	if request == "MAX" then
		want = s.MaxLevel
	elseif type(request) == "number" and table.find(Config.Economy.BulkSteps, request) then
		want = request
	else
		none.reason = "bad_count"
		return none
	end
	local room = s.MaxLevel - level
	if room <= 0 then
		none.reason = "max_level"
		return none
	end
	want = math.min(want, room)
	local count, cost = 0, 0
	while count < want do
		local c = EconomyMath.upgradeCost(kind, level + count)
		if cost + c > money then
			break
		end
		cost += c
		count += 1
	end
	if count == 0 or (request ~= "MAX" and count < want) then
		none.reason = "unaffordable"
		return none
	end
	return { ok = true, count = count, cost = cost, newLevel = level + count }
end

-- Offline earnings: `rate` $/s while away, at `offlineRate`, for at most `capSeconds`.
function EconomyMath.offlineAmount(rate: number, awaySeconds: number, offlineRate: number, capSeconds: number): number
	if not (Util.isFiniteNumber(rate) and Util.isFiniteNumber(awaySeconds)) or rate <= 0 or awaySeconds <= 0 then
		return 0
	end
	return rate * offlineRate * math.min(awaySeconds, capSeconds)
end

function EconomyMath.offlineCapSeconds(): number
	return Config.Economy.OfflineCapHours * 3600
end

-- Daily estimate with the cap spelled out for the UI.
function EconomyMath.dailyEstimate(rate: number, offlineRate: number): { perDay: number, capHours: number, explain: string }
	local cap = Config.Economy.OfflineCapHours
	local perDay = EconomyMath.offlineAmount(rate, 24 * 3600, offlineRate, EconomyMath.offlineCapSeconds())
	return {
		perDay = perDay,
		capHours = cap,
		explain = ("You earn %d%% of your rate while away, for at most %d hours per trip. Being away longer earns nothing extra."):format(
			math.floor(offlineRate * 100 + 0.5),
			cap
		),
	}
end

-- The effective rate is the sum of active occupied pads.
function EconomyMath.effectiveRate(rate: number): number
	return rate
end

-- Seconds until the first spit platform and treadmill tiers (tier 2) are affordable from $0 at `rate` $/s.
function EconomyMath.timeToFirstUpgrades(rate: number): { power: number, speed: number }
	local r = EconomyMath.effectiveRate(rate)
	return {
		power = Config.SpitPlatform.Tiers[2].CashCost / r,
		speed = Config.Treadmill.Tiers[2].CashCost / r,
	}
end

return EconomyMath
