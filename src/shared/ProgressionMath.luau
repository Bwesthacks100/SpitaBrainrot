--!strict
-- Pure progression numbers: rebirth goals and rewards, prestige, perks, titles, effects, exclusive
-- creatures, the mutation machine odds and the fusion ladder. No profile access here (see
-- server/ProgressionLogic). tests/node/mirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))

local P = Config.Progression
local ProgressionMath = {}

function ProgressionMath.rarityIndex(name: string): number
	for i, r in Config.Rarity do
		if r.Name == name then
			return i
		end
	end
	return 0
end

-- Cash needed for the next rebirth when `done` rebirths were already made.
function ProgressionMath.rebirthMoney(done: number): number
	return math.floor(P.RebirthMoneyBase * P.RebirthMoneyGrowth ^ done)
end

-- The zone a rebirth needs a catch from (Config.Progression.RebirthZone) and its rarity and theme names.
function ProgressionMath.rebirthZone(): { index: number, rarity: string, theme: string, lower: number }
	local i = math.clamp(P.RebirthZone, 1, #Config.Rarity)
	return { index = i, rarity = Config.Rarity[i].Name, theme = Config.Zones[i].Theme, lower = if i > 1 then Config.Rarity[i - 1].Bound else 0 }
end

-- True when one of `items` (inventory entries with distance and exclusive) was caught in the rebirth zone. A creature
-- belongs to the zone its logical landing distance fell in, so a Luck jackpot from the zone before does not count, and
-- neither does an exclusive (granted, never caught).
function ProgressionMath.zoneCaught(items: { any }): boolean
	local lower = ProgressionMath.rebirthZone().lower
	for _, it in items do
		if it.exclusive ~= true and type(it.distance) == "number" and it.distance > lower then
			return true
		end
	end
	return false
end

-- Income per second your best creatures could earn if they filled the base: the top `slots` incomes
-- times the Income upgrade and the permanent bonus. Independent of what is placed right now, so
-- unplacing creatures cannot lower the goal.
function ProgressionMath.potentialRate(incomes: { number }, slots: number, incomeMult: number, permanent: number): number
	local sorted = table.clone(incomes)
	table.sort(sorted, function(a, b)
		return a > b
	end)
	local total = 0
	for i = 1, math.min(slots, #sorted) do
		total += sorted[i]
	end
	return total * incomeMult * permanent
end

-- The goals for the next rebirth from plain numbers, so the server (profile) and the client (live
-- snapshot) evaluate exactly the same rule: cash of at least the configured curve AND the pacing floor
-- (RebirthPaceSeconds of potential income), plus a creature caught in the rebirth zone (ProgressionMath.zoneCaught).
function ProgressionMath.goalState(done: number, money: number, zoneMet: boolean, potential: number): { money: number, zone: string, rarity: string, moneyMet: boolean, zoneMet: boolean, met: boolean, floor: number }
	local zone = ProgressionMath.rebirthZone()
	local floor = math.floor(potential * P.RebirthPaceSeconds)
	local need = math.max(ProgressionMath.rebirthMoney(done), floor)
	local mm = money >= need
	return { money = need, zone = zone.theme, rarity = zone.rarity, moneyMet = mm, zoneMet = zoneMet, met = mm and zoneMet and done < P.RebirthMaxCount, floor = floor }
end

-- Permanent income multiplier from rebirths and prestige.
function ProgressionMath.incomeMultiplier(rebirths: number, prestige: number): number
	return (1 + P.IncomePerRebirth * rebirths) * (1 + P.PrestigeIncomePerLevel * prestige)
end

function ProgressionMath.shardsFor(done: number): number
	return P.ShardsBase + P.ShardsPerRebirth * done
end

function ProgressionMath.perkCost(id: string, level: number): number?
	local spec = (Config.Perks :: any)[id]
	if not spec or level >= spec.MaxLevel then
		return nil
	end
	return math.floor(spec.Cost * spec.Growth ^ level)
end

function ProgressionMath.perkEffect(id: string, level: number): number
	local spec = (Config.Perks :: any)[id]
	return if spec then spec.Step * level else 0
end

function ProgressionMath.perkIds(): { string }
	return { "StartCash", "Lucky" }
end

local function unlocked(list: any, bestRebirths: number, prestige: number): { any }
	local out = {}
	for _, e in list do
		if bestRebirths >= e.Rebirths and prestige >= e.Prestige then
			table.insert(out, e)
		end
	end
	return out
end

function ProgressionMath.titles(bestRebirths: number, prestige: number): { string }
	local out = {}
	for _, t in unlocked(Config.Titles, bestRebirths, prestige) do
		table.insert(out, t.Name)
	end
	return out
end

-- The grandest unlocked effect (later entries are grander), or nil.
function ProgressionMath.effect(bestRebirths: number, prestige: number): string?
	local list = unlocked(Config.RebirthEffects, bestRebirths, prestige)
	return if #list > 0 then list[#list].Id else nil
end

function ProgressionMath.exclusives(bestRebirths: number, prestige: number): { any }
	return unlocked(Config.Exclusive, bestRebirths, prestige)
end

-- Mutation ladder, weakest first: Normal, Golden, Diamond, ...
function ProgressionMath.ladder(): { string }
	local out = { "Normal" }
	for _, n in EconomyMath.mutationNames do
		table.insert(out, n)
	end
	return out
end

function ProgressionMath.nextMutation(m: string?): string?
	local l = ProgressionMath.ladder()
	for i, n in l do
		if n == (m or "Normal") then
			return l[i + 1]
		end
	end
	return nil
end

function ProgressionMath.machineCost(sale: number): number
	return math.max(P.MachineMinCost, math.floor(P.MachineCostFactor * sale))
end

-- Visible odds of one machine use: { name, chance } including the "nothing happens" outcome.
function ProgressionMath.machineOdds(): { { name: string, chance: number } }
	local total = 0
	for _, n in EconomyMath.mutationNames do
		total += 1 / EconomyMath.mutationFactor(n)
	end
	local out = { { name = "Nothing", chance = P.MachineFailChance } }
	for _, n in EconomyMath.mutationNames do
		table.insert(out, { name = n, chance = (1 - P.MachineFailChance) * (1 / EconomyMath.mutationFactor(n)) / total })
	end
	return out
end

-- One machine roll r in [0, 1): the mutation it shows, or nil for "nothing happens".
function ProgressionMath.machineRoll(r: number): string?
	if r < P.MachineFailChance then
		return nil
	end
	return EconomyMath.pickMutation((r - P.MachineFailChance) / (1 - P.MachineFailChance))
end

return ProgressionMath
