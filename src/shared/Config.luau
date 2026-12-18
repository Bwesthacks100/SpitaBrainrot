--!strict
-- All tuning lives here (balance.md). Keep one `Key = value,` per line:
-- tests/node/mirror.js parses this file to detect drift.

local Config = {}

Config.Balance = {
	StartPower = 10,
	StartSpeedLevel = 0,
	BaseDistance = 40,
	PowerReference = 10,
	PowerExponent = 1.15,
	WallBase = 12,
	WallPerDistance = 0.08,
	RunnerBase = 20,
	RunnerPerLevel = 2,
	LeadMin = 25,
	LeadFraction = 0.12,
}

-- Charge multiplier per tier; Meter is the minimum meter value (0..1) for the tier.
Config.Tiers = {
	Order = { "Weak", "Good", "Great", "Perfect", "SuperPerfect" },
	Weak = { Multiplier = 0.70, Meter = 0.00, Label = "Weak", Color = Color3.fromRGB(235, 64, 52) },
	Good = { Multiplier = 0.90, Meter = 0.55, Label = "Good", Color = Color3.fromRGB(245, 150, 40) },
	Great = { Multiplier = 1.00, Meter = 0.78, Label = "Great", Color = Color3.fromRGB(245, 220, 50) },
	Perfect = { Multiplier = 1.20, Meter = 0.90, Label = "Perfect", Color = Color3.fromRGB(70, 210, 90) },
	SuperPerfect = { Multiplier = 1.35, Meter = 0.96, Label = "Super Perfect", Color = Color3.fromRGB(200, 120, 255) },
}

-- Predicted spare seconds thresholds.
Config.Risk = {
	ComfortableSpare = 4,
	CloseSpare = 1.5,
	DangerousSpare = 0,
}

-- Rarity upper bounds in logical studs; first matching inclusive bound wins.
Config.Rarity = {
	{ Bound = 100, Name = "Common" },
	{ Bound = 250, Name = "Uncommon" },
	{ Bound = 500, Name = "Rare" },
	{ Bound = 1000, Name = "Epic" },
	{ Bound = 2000, Name = "Legendary" },
	{ Bound = 4000, Name = "Mythic" },
	{ Bound = 7500, Name = "Godly" },
	{ Bound = 12500, Name = "Secret" },
	{ Bound = 20000, Name = "Divine" },
	{ Bound = 35000, Name = "Cosmic" },
	{ Bound = 50000, Name = "Eternal" },
	{ Bound = math.huge, Name = "Transcendent" },
}

Config.Shot = {
	MeterPeriod = 2.0, -- seconds for meter to go 0 -> 1 -> 0
	MinHoldSeconds = 0.12, -- shorter holds are treated as accidental taps
	MaxChargeSeconds = 10,
	TimestampTolerance = 1.0, -- allowed |client claim - server measurement|
	CooldownSeconds = 1.0, -- after flight lands
	MaxDistance = 5000, -- clamps launch distance (physical alley is shorter)
	PadRadius = 6,
	PadSlack = 3, -- extra studs of lag tolerance for the server check
	RateLimitCount = 12,
	RateLimitWindow = 2,
}

Config.Flight = {
	MinTime = 1.2,
	MaxTime = 4.0,
	TimePerStud = 0.01, -- flightTime = clamp(MinTime + D * this)
	ApexFraction = 0.25, -- apex height as a fraction of distance
	ApexMin = 8,
	ApexMax = 120,
	BallSize = 3,
	StretchMax = 2.2,
	FieldOfView = 70,
	FovBoost = 16,
}

Config.World = {
	AlleyLength = 1200,
	AlleyWidth = 24,
	MarkerEvery = 25,
	PadPosition = Vector3.new(0, 1, 0),
	SpawnSlots = 8,
	MaxPlayers = 8,
}

Config.Data = {
	Version = 1,
	StoreName = "SpitBrainrotProfiles",
	DevSuffix = "_Dev", -- Studio and unpublished places never touch production keys
	KeyPrefix = "player_",
	LoadRetries = 3,
	RetryDelay = 1,
	AutosaveSeconds = 60,
	LockSeconds = 120,
}

Config.Input = {
	ToggleReducedMotionKey = Enum.KeyCode.R,
	CancelKey = Enum.KeyCode.X,
}

return Config
