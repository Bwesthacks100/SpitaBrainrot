--!strict
-- The temporary multipliers on top of a profile: the running world event, the season and weekend
-- rotation. EventsService sets them from server time; EconomyLogic and the chase roll read them.
-- Cleared with `clear()` when an event ends. tests/node/eventsmirror.js mirrors it.

local BonusLogic = {}

export type Effect = { income: number, luck: number, mutation: number }

local world: Effect = { income = 1, luck = 0, mutation = 0 }
local season: Effect = { income = 0, luck = 0, mutation = 0 }

function BonusLogic.setWorld(income: number, luck: number, mutation: number)
	world = { income = income, luck = luck, mutation = mutation }
end

function BonusLogic.setSeason(income: number, luck: number, mutation: number)
	season = { income = income, luck = luck, mutation = mutation }
end

function BonusLogic.clear()
	world = { income = 1, luck = 0, mutation = 0 }
	season = { income = 0, luck = 0, mutation = 0 }
end

-- Studio specs save the live multipliers, run from a neutral state and put them back, so a running
-- event or weekend on a live server neither skews their expected numbers nor gets lost.
function BonusLogic.snapshot(): { world: Effect, season: Effect }
	return { world = table.clone(world), season = table.clone(season) }
end

function BonusLogic.restore(s: { world: Effect, season: Effect })
	world, season = table.clone(s.world), table.clone(s.season)
end

-- Pad income multiplier from events (world multiplier x (1 + season fraction)).
function BonusLogic.income(): number
	return world.income * (1 + season.income)
end

function BonusLogic.luck(): number
	return world.luck + season.luck
end

function BonusLogic.mutation(): number
	return world.mutation + season.mutation
end

return BonusLogic
