--!strict
-- Shared type contracts. No runtime logic.

export type TierName = "Weak" | "Good" | "Great" | "Perfect" | "SuperPerfect"

export type RiskLabel = "comfortable" | "close" | "dangerous" | "upgrade"

export type RarityName = string

export type Settings = {
	reducedCameraMotion: boolean,
}

export type Profile = {
	version: number,
	money: number,
	power: number,
	speedLevel: number,
	bestDistance: number,
	settings: Settings,
	lastLogout: number,
}

export type ShotRejection =
	"rate_limited" | "out_of_pad" | "no_character" | "busy" | "cooldown" | "not_charging"
	| "bad_timestamp" | "too_short" | "timeout" | "no_profile"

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
}

export type PadSpec = {
	position: Vector3,
	radius: number,
}

return {}
