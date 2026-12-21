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

function ProgressionMath.rebirthRarity(done: number): string
	local list = P.RebirthRarityGoals
	return list[math.min(done + 1, #list)]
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
-- (RebirthPaceSeconds of potential income), plus a creature of the goal rarity or better.
function ProgressionMath.goalState(done: number, money: number, rarities: { string }, potential: number): { money: number, rarity: string, moneyMet: boolean, rarityMet: boolean, met: boolean, floor: number }
	local rarity = ProgressionMath.rebirthRarity(done)
	local floor = math.floor(potential * P.RebirthPaceSeconds)
	local need = math.max(ProgressionMath.rebirthMoney(done), floor)
	local want = ProgressionMath.rarityIndex(rarity)
	local mm, rm = money >= need, false
	for _, r in rarities do
		if ProgressionMath.rarityIndex(r) >= want then
			rm = true
			break
		end
	end
	return { money = need, rarity = rarity, moneyMet = mm, rarityMet = rm, met = mm and rm and done < P.RebirthMaxCount, floor = floor }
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
