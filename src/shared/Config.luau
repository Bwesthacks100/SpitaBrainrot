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
	SafeLineZ = 12, -- the visible safe line (lobby side of the pad): the one finish line for runner and wall
	SpawnSlots = 8,
	MaxPlayers = 8,
	Forward = Vector3.new(0, 0, -1), -- alley direction away from home (server and client agree)
}

Config.Chase = {
	CountdownSeconds = 3,
	RevealSeconds = 2.5,
	CinematicSeconds = 1.2, -- client camera move to the impact point (inside RevealSeconds)
	WallSpawnOffset = 0, -- extra studs behind the balance lead (LaunchMath.lead); 0 keeps balance.md exact
	WallWidth = 24, -- equals World.AlleyWidth
	WallHeight = 30,
	WallThickness = 4,
	TieEpsilon = 0.0167, -- one frame at 60 Hz; a tie goes to the runner
	ProgressSlack = 4, -- flat jitter allowance (studs) added to the bank cap
	MaxStallSeconds = 1.0, -- longest replication stall an honest runner may catch up after (bank cap = slack + speed * this)
	SpeedTolerance = 1.0, -- budget refills at exactly the authorised WalkSpeed; extra speed is never funded
	RegionHalfWidth = 60, -- accepted |x| from home (the safe line is 120 wide)
	RegionMaxY = 60, -- accepted height above the floor
	PlaceRateCount = 4,
	PlaceRateWindow = 2,
	CaptureSeconds = 1.8, -- squash time before the retry teleport
	SyncInterval = 0.1, -- RunSync cadence to the runner
	ProximityDistance = 60, -- wall gap (studs) where the proximity sound starts
	ShakeDistance = 25, -- wall gap (studs) where optional shake starts
	ClaimRateCount = 6,
	ClaimRateWindow = 2,
	DissolveSeconds = 1.0,
	ResultSeconds = 6,
	DefaultWalkSpeed = 16, -- restored when the saved value is unavailable
}

-- Fixed creature list per rarity; the server picks one at random on impact (collection.md).
Config.Creatures = {
	Common = { "Toasty Toado", "Banana Bandito", "Waffle Walrus" },
	Uncommon = { "Espresso Gecko", "Burrito Burrito", "Microwave Moose" },
	Rare = { "Turbo Turtello", "Croissant Commander", "Flamingo Fridge" },
	Epic = { "Pancake Panther", "Blender Bison", "Taco Tortoise" },
	Legendary = { "Sir Splattington", "Lasagna Lynx", "Jukebox Jaguar" },
	Mythic = { "Frostbite Fridgeon", "Popsicle Pangolin", "Igloo Iguana" },
	Godly = { "Nimbus Noodle", "Thunder Toaster", "Cumulus Cobra" },
	Secret = { "Astro Avocado", "Meteor Macaron", "Orbit Octopus" },
	Divine = { "Halo Hotdog", "Seraph Sundae", "Angel Anchovy" },
	Cosmic = { "Galactic Guacamole", "Nebula Nacho", "Quasar Quokka" },
	Eternal = { "Chrono Chowder", "Epoch Eclair", "Forever Falafel" },
	Transcendent = { "The Infinite Pickle", "Omega Omelette", "Paradox Pretzel" },
}

-- Income per second example per rarity (balance.md).
Config.Income = {
	Common = 1,
	Uncommon = 5,
	Rare = 25,
	Epic = 125,
	Legendary = 625,
	Mythic = 3125,
	Godly = 15625,
	Secret = 78125,
	Divine = 390625,
	Cosmic = 1953125,
	Eternal = 9765625,
	Transcendent = 48828125,
}

-- Wall name per rarity (balance.md) and the colour used for reveal and wall.
Config.RarityStyle = {
	Common = { Wall = "Angry Slime", Color = Color3.fromRGB(120, 220, 90) },
	Uncommon = { Wall = "Foam Roller", Color = Color3.fromRGB(255, 150, 200) },
	Rare = { Wall = "Tsunami", Color = Color3.fromRGB(80, 200, 255) },
	Epic = { Wall = "Lava", Color = Color3.fromRGB(255, 110, 40) },
	Legendary = { Wall = "Golden Crusher", Color = Color3.fromRGB(255, 205, 60) },
	Mythic = { Wall = "Avalanche", Color = Color3.fromRGB(190, 235, 255) },
	Godly = { Wall = "Lightning", Color = Color3.fromRGB(255, 245, 120) },
	Secret = { Wall = "Shadow Monster", Color = Color3.fromRGB(90, 60, 140) },
	Divine = { Wall = "Celestial Wave", Color = Color3.fromRGB(255, 240, 220) },
	Cosmic = { Wall = "Gravity Wall", Color = Color3.fromRGB(170, 110, 255) },
	Eternal = { Wall = "Reality Glitch", Color = Color3.fromRGB(60, 255, 200) },
	Transcendent = { Wall = "Dimensional Collapse", Color = Color3.fromRGB(255, 255, 255) },
}

Config.Data = {
	Version = 2,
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
