--!strict
-- Shared type contracts. No runtime logic.

export type TierName = "Weak" | "Good" | "Great" | "Perfect" | "SuperPerfect"

export type RiskLabel = "comfortable" | "close" | "dangerous" | "upgrade"

export type RarityName = string

export type Settings = {
	reducedCameraMotion: boolean,
	shake: boolean,
	music: number, -- 0..1
	effects: number, -- 0..1
	graphics: number, -- 1..3
}

export type Tutorial = { stage: number, done: boolean, skipped: boolean }

export type InventoryItem = {
	id: string, -- unique instance id, assigned by the server when the creature is rolled
	creature: string,
	rarity: RarityName,
	distance: number,
	acquired: number,
	placed: boolean?, -- true while the item sits on a pad (see Profile.placements)
	mutation: string?, -- Config.Mutations key; nil = Normal
	favorite: boolean?,
	exclusive: boolean?, -- granted by a rebirth milestone
	locked: boolean?, -- cannot be traded or gifted
	reserved: string?, -- txn of the unfinished transfer holding this item
}

export type Offline = {
	accounted: number, -- the lastLogout value already converted into `pending` (claim stamp)
	pending: number, -- unclaimed offline earnings
	away: number, -- seconds away that produced `pending` (display)
	claimedAt: number, -- os.time() of the last claim
}

export type Progression = {
	rebirths: number, -- rebirths since the last prestige
	totalRebirths: number,
	bestRebirths: number, -- highest `rebirths` ever (unlocks titles, effects, exclusives)
	prestige: number,
	shards: number, -- rebirth currency
	perks: { [string]: number },
	title: string,
	claimed: { [string]: boolean }, -- exclusive creatures already granted
	txn: string, -- last committed rebirth/prestige id (replay guard)
	fuseTxn: string, -- last committed fusion id
}

export type Discovery = { first: number, mutations: { [string]: boolean } }

export type Upgrades = { [string]: number }

export type Records = {
	lifetimeMoney: number,
	escapes: number,
	captures: number,
	winStreak: number,
	bestStreak: number,
	longestSpit: number, -- best distance of a spit whose creature was brought home
	trades: number,
	gifts: number,
	visitsMade: number,
	visitsReceived: number,
}

export type MailEntry = { id: string, from: number, fromName: string, item: InventoryItem, note: string, at: number }

-- A recovery record: written to a profile BEFORE a creature moves between owners.
export type Transfer = {
	txn: string,
	partner: number,
	kind: string, -- "trade" | "gift"
	give: { string }, -- item ids this owner loses
	get: { InventoryItem }, -- items this owner receives (embedded so either side can finish alone)
	deliver: string, -- "inventory" | "mailbox"
	note: string,
	fromName: string,
	state: string, -- "prepared" | "decided"
	at: number,
}

export type Profile = {
	version: number,
	money: number,
	power: number,
	speedLevel: number,
	treadmillTier: number, -- 1..20 (Config.Treadmill.Tiers); raises speedLevel by training
	spitPlatformTier: number, -- 1..20 (Config.SpitPlatform.Tiers); raises power by training
	bestDistance: number,
	settings: Settings,
	tutorial: Tutorial,
	progression: Progression,
	discovered: { [string]: Discovery }, -- creature id -> first time found and mutations seen (kept after a sale)
	lastLogout: number,
	inventory: { InventoryItem },
	placements: { [string]: string }, -- pad index ("1".."64") -> item id
	padCash: { [string]: number }, -- income stored on a pad until collected
	baseLevel: number, -- 1..#Config.Economy.Slots
	upgrades: Upgrades, -- purchased levels per kind (Power, Speed, ...)
	offline: Offline,
	spit: string, -- equipped spit cosmetic (WorldData.spitStyles id)
	records: Records,
	achievements: { [string]: number }, -- achievement id -> unlock time
	mailbox: { MailEntry },
	transfers: { [string]: Transfer }, -- unfinished multi-owner transfers (reserved items)
	trades: { done: { [string]: number }, log: { { [string]: any } } }, -- applied txn ids (replay guard) and the display log
	social: { tradeOptIn: boolean, visitsOpen: boolean },
	events: any, -- EventsMath.defaults(): chest, login streak, playtime, missions, calendar, welcome-back, world-event claims
	store: { pendingTiers: number, granted: { [string]: boolean }, owned: { [string]: boolean }, timed: { [string]: number }, receipts: { [string]: any } }, -- entitlements, timed boosts and the idempotency log of processed receipts
	cosmetics: { [string]: boolean }, -- granted cosmetics (spit style ids)
	spitSeen: { [string]: boolean }, -- spit styles whose "unlocked" notice the player has seen (ASK-54)
}

export type ShotRejection =
	"rate_limited" | "out_of_pad" | "no_character" | "busy" | "cooldown" | "not_charging"
	| "bad_timestamp" | "too_short" | "timeout" | "no_profile" | "run_active" | "storage_full"

export type ShotResult = {
	userId: number,
	ok: boolean,
	reason: ShotRejection?,
	tier: TierName?,
	meter: number?,
	distance: number?,
	origin: Vector3?,
	impact: Vector3?,
	flightTime: number?,
	personalBest: number?,
	newBest: boolean?,
	risk: RiskLabel?,
	rarity: RarityName?,
	style: string?, -- the shooter's equipped spit style id (cosmetic only)
	powerLevel: number?, -- 10 x the shooter's spit platform tier at release (SpitAudio's 0-200 scale), for sound selection
	power: number?, -- the shooter's spit level (Power) at release, for the release volume (ASK-54)
}

export type RunPhase = "Idle" | "Charging" | "Flight" | "Reveal" | "Countdown" | "Escape" | "Resolved"

export type RunOutcome = "success" | "captured" | "aborted"

-- Server -> client run description. Fields not relevant to a phase are nil.
export type RunState = {
	userId: number,
	runId: number,
	phase: RunPhase,
	creature: string?,
	rarity: RarityName?,
	mutation: string?,
	jackpot: boolean?, -- Luck lifted the find one rarity
	wallRarity: RarityName?, -- the zone rarity the wall belongs to
	income: number?,
	wallName: string?,
	landing: number?,
	impact: Vector3?,
	wallStart: number?,
	wallSpeed: number?,
	runnerSpeed: number?,
	startedAt: number?, -- GetServerTimeNow() when RUN happens (Countdown: when it will happen)
	outcome: RunOutcome?,
	itemId: string?,
	suggestion: string?,
	spare: number?,
}

export type RunSync = {
	runId: number,
	serverTime: number,
	wallS: number,
	runnerS: number,
}

export type PadSpec = {
	position: Vector3,
	halfX: number, -- across the hallway
	halfZ: number, -- along it
}

return {}
