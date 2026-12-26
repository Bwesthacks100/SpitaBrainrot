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

-- Physical chase WalkSpeed soft cap (ASK-47, LaunchMath.walkSpeed). The logical speed level (0-2400) still sets the
-- runner speed 20 + 2 * level that the chase is balanced on; the physical WalkSpeed on the compressed hallway is that
-- speed times the zone compression, then put on this curve: exact between WalkMin and WalkKnee, easing toward WalkMax
-- above it (1,200 studs at 120 studs/s is a 10 s run), and raised to WalkMin below it. ChaseMath.runPlan scales the
-- wall by the same factor, so who wins never changes; only the seconds stretch or shrink.
Config.WalkCap = {
	-- ASK-54: the normal (out-of-chase) WalkSpeed in the lobby, camps and on the way to the pad: Roblox's default 16
	-- plus 35%. The chase runner's WalkSpeed below is set by ChaseMath.runPlan and does not use it. Training (PR #15)
	-- grows the logical speed level only, so the treadmill never multiplies this value.
	BaseWalkSpeed = 21.6,
	WalkMin = 20, -- the level-0 runner on the 1:1 zones
	WalkKnee = 60,
	WalkMax = 120,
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
	MaxDistance = 100000, -- clamps launch distance (logical studs; WorldData.localDistance maps it onto the alley)
	-- The launch pad is a rectangle across the hallway (ASK-54, was a 6-stud-radius circle): it stops PadWallGap studs
	-- short of each wall, so its width follows Config.World.AlleyWidth (LaunchMath.padSpec), and is PadDepth long.
	-- 2 studs keeps it clear of the Grassland vine panels, which stand about 1.3 studs proud of each wall face (ASK-52).
	PadWallGap = 2,
	PadDepth = 12,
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
	AlleyWidth = 32, -- the chase hallway's inner width (ASK-52: was 24); the walls, floors, chase wall, effects and dressing follow it
	MarkerEvery = 25,
	PadPosition = Vector3.new(0, 1, 0),
	SafeLineZ = 12, -- the visible safe line (lobby side of the pad): the one finish line for runner and wall
	SpawnSlots = 8,
	MaxPlayers = 8,
	PadColumns = 8, -- pads per row on a base; rows = ceil(slots / PadColumns) (configurable)
	PadSpacing = 7,
	IdleAnimateDistance = 140, -- creatures farther than this from the camera are not animated
	PlazaCenter = Vector3.new(0, 0, 260), -- lobby plaza with the spit fountain; bases ring around it
	PlazaRadius = 60,
	BaseRingRadius = 175,
	BaseRingOffsetDegrees = 22.5,
	Forward = Vector3.new(0, 0, -1), -- alley direction away from home (server and client agree)
}
-- Half the hallway's width. Effect and dressing widths across the alley are written as a share of it or an offset from
-- it (the wall's inner face is at HALF, its outer face at HALF + 2), so World.AlleyWidth alone resizes them (ASK-52).
-- Keep these expressions to plain arithmetic without commas: tests/node/mirror.js evaluates them.
local HALF = Config.World.AlleyWidth / 2

-- Shop workers (Creator Store rigs behind each counter) pace locally on each client; see ShopIdleMath.
Config.ShopWorker = {
	BoxHalfWidth = 3, -- studs the worker may move either side of its standing spot (along the counter)
	BoxHalfDepth = 0.5, -- studs toward and away from the counter
	PaceSeconds = 9, -- one full back-and-forth along the counter
	SwayDegrees = 10, -- yaw sway toward the walking direction
	AnimateDistance = 140, -- workers farther than this from the camera stay still
}

-- Placement of the Creator Store shop models (WorldBuilder.buildShops). Width is the target building width in
-- studs, WorkerScale the rig scale, Spot the worker's standing spot in the source model's own coordinates.
Config.ShopModels = {
	Power = {
		Width = 12.5,
		WorkerScale = 1.2,
		Spot = Vector3.new(24.2, 1.25, -53.94),
	},
	Speed = {
		Width = 16,
		WorkerScale = 1.2,
		Spot = Vector3.new(-27.6, 0.45, 8.77),
	},
}

-- Camp station chests (ASK-46): four chests from Creator Store asset 104611776904932 "SALE Stud Chest Value Pack
-- [120 Chest]" by handgun1514 (bought by agent_reco; rights unverified, docs/ZONE-ASSET-AUDIT.md), cleaned by
-- tools/rbxm_to_rbxmx.py --rig into assets/station-chests. The named station part keeps its name, prompt and label and
-- becomes an invisible collider around its chest (a child model "Visual"), scaled to Width and turned to face the pads.
-- The lid turns about the source's LidHinge weld (read by the server into attributes); the client opens it by
-- OpenAngle while the station's prompt is shown. The cleaner drops the source's emitters and lights, so the client
-- rebuilds them from Stations (values read in Studio; sizes, speeds, rise and light range are multiplied by the
-- chest's scale), only for the camp nearest the player within Distance. Rates are per graphics level (1, 2, 3).
-- Reduced motion keeps the lids shut and the particles off; the lights are static and stay.
Config.StationChests = {
	Source = "104611776904932",
	Width = 6, -- the old 6x4x4 box's width; Storage cannot be wider (Spawn<slot> starts at its edge)
	OpenAngle = 100, -- the source's OpenAngle attribute (the same on all 120 chests)
	OpenTime = 0.35,
	LabelGap = 1.5, -- studs between the open lid's top and the station label's centre
	Distance = 70, -- only the nearest camp within this many studs of the player shows effects
	LightFrom = 2, -- lowest graphics level with chest lights
	Budget = 110, -- peak live particles for one camp at graphics 3 (ceil(rate * longest life) + 1 per emitter)
	Stations = {
		SellStation = {
			Theme = "Inferno",
			Chest = "Blaze Chest [Rare]",
			Light = {
				Attachment = "EggLightPoint",
				Brightness = 1.5,
				Range = 14,
				Color = Color3.fromRGB(255, 90, 30),
			},
			Emitters = {
				{
					Name = "Fire",
					Attachment = "Fire",
					Texture = "rbxasset://textures/particles/fire_main.dds",
					Rates = { 0, 5, 10 }, -- source 10
					Life = { 0.45, 0.8 },
					Speed = { 2, 4 },
					Spread = 14,
					Rise = 7,
					Drag = 1,
					Size = { { 0, 1 }, { 0.4, 1.9 }, { 1, 0.2 } },
					Transparency = { { 0, 1 }, { 0.15, 0.2 }, { 0.7, 0.5 }, { 1, 1 } },
					Color = { { 0, Color3.fromRGB(255, 90, 30) }, { 1, Color3.fromRGB(255, 200, 60) } },
					Squash = 0,
					LightEmission = 0.85,
					RotSpeed = { -90, 90 },
				},
			},
		},
		CollectAll = {
			Theme = "Jungle",
			Chest = "Emerald Idol Chest [Mythic]",
			Light = {
				Attachment = "EggLightPoint",
				Brightness = 1.5,
				Range = 14,
				Color = Color3.fromRGB(60, 230, 120),
			},
			Emitters = {
				{
					Name = "FX1",
					Attachment = "FX1",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Rates = { 0, 5, 10 }, -- source 10
					Life = { 1.2, 2.2 },
					Speed = { 1, 3 },
					Spread = 180,
					Rise = 1.5,
					Drag = 2,
					Size = { { 0, 0.08 }, { 0.3, 0.45 }, { 1, 0 } },
					Transparency = { { 0, 1 }, { 0.15, 0.05 }, { 0.8, 0.3 }, { 1, 1 } },
					Color = { { 0, Color3.fromRGB(60, 230, 120) }, { 1, Color3.fromRGB(60, 230, 120) } },
					Squash = 0,
					LightEmission = 1,
					RotSpeed = { -90, 90 },
				},
				{
					Name = "FX2",
					Attachment = "FX2",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Rates = { 0, 5, 10 }, -- source 10
					Life = { 2, 3 },
					Speed = { 0.5, 1.5 },
					Spread = 180,
					Rise = 0.6,
					Drag = 1,
					Size = { { 0, 0.1 }, { 0.25, 0.4 }, { 1, 0.05 } },
					Transparency = { { 0, 1 }, { 0.15, 0.1 }, { 0.85, 0.3 }, { 1, 1 } },
					Color = { { 0, Color3.fromRGB(80, 180, 70) }, { 1, Color3.fromRGB(80, 180, 70) } },
					Squash = 0.5,
					LightEmission = 0.7,
					RotSpeed = { -180, 180 },
				},
			},
		},
		Chest = {
			Theme = "Treasure",
			Chest = "Golden Chest [Epic]",
			Light = {
				Attachment = "EggLightPoint",
				Brightness = 1,
				Range = 10,
				Color = Color3.fromRGB(255, 200, 40),
			},
			Emitters = {
				{
					Name = "Sparkle",
					Attachment = "Sparkle",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Rates = { 0, 4, 8 }, -- source 8
					Life = { 1.2, 2.2 },
					Speed = { 1, 3 },
					Spread = 180,
					Rise = 1.5,
					Drag = 2,
					Size = { { 0, 0.08 }, { 0.3, 0.45 }, { 1, 0 } },
					Transparency = { { 0, 1 }, { 0.15, 0.05 }, { 0.8, 0.3 }, { 1, 1 } },
					Color = { { 0, Color3.fromRGB(255, 232, 130) }, { 1, Color3.fromRGB(255, 255, 255) } },
					Squash = 0,
					LightEmission = 1,
					RotSpeed = { -90, 90 },
				},
			},
		},
		Storage = {
			Theme = "Frost",
			Chest = "Glacier Chest [Epic]",
			Light = {
				Attachment = "EggLightPoint",
				Brightness = 1.5,
				Range = 14,
				Color = Color3.fromRGB(130, 230, 255),
			},
			Emitters = {
				{
					Name = "FX1",
					Attachment = "FX1",
					Texture = "rbxasset://textures/particles/sparkles_main.dds",
					Rates = { 0, 5, 10 }, -- source 10
					Life = { 1.2, 2.2 },
					Speed = { 1, 3 },
					Spread = 180,
					Rise = 1.5,
					Drag = 2,
					Size = { { 0, 0.08 }, { 0.3, 0.45 }, { 1, 0 } },
					Transparency = { { 0, 1 }, { 0.15, 0.05 }, { 0.8, 0.3 }, { 1, 1 } },
					Color = { { 0, Color3.fromRGB(220, 245, 255) }, { 1, Color3.fromRGB(220, 245, 255) } },
					Squash = 0,
					LightEmission = 1,
					RotSpeed = { -90, 90 },
				},
			},
		},
	},
}

Config.Chase = {
	CountdownSeconds = 3,
	RevealSeconds = 2.5,
	CinematicSeconds = 1.2, -- client camera move to the impact point (inside RevealSeconds)
	WallSpawnOffset = 0, -- extra studs behind the balance lead (LaunchMath.lead); 0 keeps balance.md exact
	WallWidth = Config.World.AlleyWidth, -- spans the hallway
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
}

-- Fixed creature list per rarity; the server picks one at random on impact (collection.md).
-- Nine per tier (108 total). WorldData derives the roster and the model recipes from these names.
Config.Creatures = {
	Common = { "Toasty Toado", "Banana Bandito", "Waffle Walrus", "Pickle Pigeon", "Muffin Mole", "Cheddar Chinchilla", "Noodle Newt", "Biscuit Badger", "Radish Raccoon" },
	Uncommon = { "Espresso Gecko", "Burrito Burrito", "Microwave Moose", "Pretzel Penguin", "Kettle Koala", "Sprinkle Sloth", "Dumpling Dingo", "Cocoa Cassowary", "Mango Mantis" },
	Rare = { "Turbo Turtello", "Croissant Commander", "Flamingo Fridge", "Waffle Wombat", "Skateboard Salmon", "Ramen Rhino", "Blender Beagle", "Cupcake Cobra", "Hoverboard Hamster" },
	Epic = { "Pancake Panther", "Blender Bison", "Taco Tortoise", "Toaster Tiger", "Sushi Stallion", "Pizza Pelican", "Doughnut Dolphin", "Fridge Ferret", "Lemon Locomotive" },
	Legendary = { "Sir Splattington", "Lasagna Lynx", "Jukebox Jaguar", "Gelato Gorilla", "Pepper Pterodactyl", "Waffle Warthog", "Truffle Triceratops", "Oven Otter", "Samosa Stegosaurus" },
	Mythic = { "Frostbite Fridgeon", "Popsicle Pangolin", "Igloo Iguana", "Snowcone Sealion", "Glacier Gazelle", "Sorbet Salamander", "Yeti Yogurt", "Icicle Ibis", "Frozen Forklift" },
	Godly = { "Nimbus Noodle", "Thunder Toaster", "Cumulus Cobra", "Zeus Zebra", "Stormcloud Stroopwafel", "Rainbow Radiator", "Lightning Llama", "Skyscraper Squid", "Breeze Biscuit" },
	Secret = { "Astro Avocado", "Meteor Macaron", "Orbit Octopus", "Comet Cheeseburger", "Rocket Raccoon Roll", "Satellite Shrimp", "Lunar Lasagna", "Moonbase Mule", "Void Vending Machine" },
	Divine = { "Halo Hotdog", "Seraph Sundae", "Angel Anchovy", "Cherub Cheesecake", "Aura Antelope", "Heaven Hamburger", "Blessed Blender", "Sunbeam Sparrow", "Temple Tuna" },
	Cosmic = { "Galactic Guacamole", "Nebula Nacho", "Quasar Quokka", "Supernova Spaghetti", "Pulsar Pizza", "Eclipse Eel", "Starfall Stapler", "Cosmo Croissant", "Black Hole Burrito" },
	Eternal = { "Chrono Chowder", "Epoch Eclair", "Forever Falafel", "Timeless Toastmaster", "Hourglass Hippo", "Perpetual Pancake", "Ageless Armadillo", "Dimension Donut", "Glitch Gnocchi" },
	Transcendent = { "The Infinite Pickle", "Omega Omelette", "Paradox Pretzel", "Infinity Iguana", "Singularity Soup", "Eternity Espresso", "Boundless Burrito", "Apex Avocado Toast", "Final Form Fridge" },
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

-- Overhead creature labels (client CreatureLabels, ASK-53). Sizes are in studs (BillboardGui Scale),
-- so a label shrinks with distance instead of covering the camp signs. Pads stand 7 studs apart.
Config.CreatureLabel = {
	MaxDistance = 30, -- studs from the camera; farther labels are hidden
	ExpandDistance = 12, -- studs from the player's character; the nearest such pad (and the hovered one) shows the full card
	CompactHeight = 0.8, -- studs
	CompactCharWidth = 0.34, -- studs of pill per character of "$429.7K/s"
	CompactPad = 0.7, -- studs of pill around the text
	CompactMaxWidth = 4.2, -- studs; stays inside the 7-stud pad spacing
	CarryMaxWidth = 6, -- studs; the carried creature's name tag during a chase run
	ExpandedWidth = 4.4, -- studs
	ExpandedHeight = 2.1, -- studs
	Gap = 0.7, -- studs between the creature's top and the label
	BackgroundColor = Color3.fromRGB(16, 16, 26),
	BackgroundTransparency = 0.35,
	StrokeTransparency = 0.45,
	MinLuminance = 0.45, -- darker rarity colours (Secret) are lifted toward white for the text
	MaxTextSize = 34, -- pixels; caps the text when the camera is right next to a pad
	HoverInterval = 0.1, -- seconds between proximity and hover checks
}

-- Zone segments: logical distance bounds live in Config.Rarity; each zone also owns a local
-- stretch of the physical alley (Local studs; the sum equals World.AlleyLength). The first three
-- are 1:1 with logical distance; later zones are compressed (WorldData.localDistance).
Config.Zones = {
	{ Name = "Common", Theme = "Grassland", Local = 100 },
	{ Name = "Uncommon", Theme = "Candy Valley", Local = 150 },
	{ Name = "Rare", Theme = "Crystal Caves", Local = 250 },
	{ Name = "Epic", Theme = "Lava Canyon", Local = 90 },
	{ Name = "Legendary", Theme = "Golden Kingdom", Local = 80 },
	{ Name = "Mythic", Theme = "Frozen Wasteland", Local = 80 },
	{ Name = "Godly", Theme = "Cloud Kingdom", Local = 70 },
	{ Name = "Secret", Theme = "Outer Space", Local = 70 },
	{ Name = "Divine", Theme = "Celestial Realm", Local = 70 },
	{ Name = "Cosmic", Theme = "Black Hole", Local = 70 },
	{ Name = "Eternal", Theme = "Dimensional Rift", Local = 70 },
	{ Name = "Transcendent", Theme = "Infinity Realm", Local = 100 },
}

-- Mutation income factors (collection.md).
Config.Mutations = {
	Normal = 1,
	Golden = 2,
	Diamond = 3,
	Frozen = 4,
	Toxic = 5,
	Electric = 6,
	Lava = 8,
	Rainbow = 10,
	Galaxy = 15,
	Glitched = 25,
	Celestial = 50,
}

Config.Economy = {
	Slots = { 8, 12, 16, 24, 32, 48, 64 }, -- display slots per base level (level 1 = 8)
	OfflineRate = 0.25, -- fraction of the rate earned while away (before the offline upgrade)
	OfflineCapHours = 12,
	PadStoreSeconds = 600, -- a pad stores at most this many seconds of its income until collected
	MaxTickSeconds = 10, -- longest span one accrual tick may credit
	StartStorage = 20,
	LuckCap = 0.5, -- most a Luck upgrade can lift the chance of a one-tier rarity jackpot
	BaseMutationChance = 0.02, -- chance a creature is born mutated (before the Mutation upgrade)
	MutationCap = 0.5,
	PowerCurve = 0.1, -- quadratic part of the Power effect; max Power 4410 shoots past 50,000 logical studs
	SpeedCurve = 0.1, -- quadratic part of the Speed effect; max speed level 2400 outruns the late-game walls
	ShopRange = 30, -- studs from a stand to buy an upgrade
	StationRange = 60,
	WalkRateCount = 4, -- walk-over collections allowed per player ...
	WalkRateWindow = 1, -- ... per this many seconds -- studs from a base station to use it
	RateLimitCount = 12,
	RateLimitWindow = 2,
	BulkSteps = { 1, 5, 10, 25 }, -- "MAX" is the fifth option
	Sell = {
		Common = 5,
		Uncommon = 25,
		Rare = 125,
		Epic = 625,
		Legendary = 3125,
		Mythic = 15625,
		Godly = 78125,
		Secret = 390625,
		Divine = 1953125,
		Cosmic = 9765625,
		Eternal = 48828125,
		Transcendent = 244140625,
	},
}

-- Upgrade kinds: cost(level) = floor(Base * Growth ^ level); Step is the effect per level.
-- Power and Speed are retired shop upgrades (ASK-47: the spit platform and the treadmill raise those stats). Their rows
-- stay so saved levels still read (EconomyMath.powerFor / speedFor); EconomyMath.kinds() no longer sells them.
-- Power: +Step spit power plus PowerCurve * level^2 (so max level reaches Transcendent distances).
-- Speed: +Step speed level plus SpeedCurve * level^2 (runner 20 + 2 * speed level studs/s). Luck/Mutation: +Step chance. Offline: +Step of
-- the offline rate. Storage: +Step inventory slots. Base: base level (cost indexed by level - 1).
-- Luck: +Step chance that a find is one rarity higher. Mutation: +Step chance of a mutated creature.
-- Assist: +Step added to the charge meter before the tier is chosen (charge forgiveness). Income: +Step multiplier on the base total.
Config.Upgrades = {
	Power = { Base = 50, Growth = 1.1, MaxLevel = 200, Step = 2 },
	Speed = { Base = 50, Growth = 1.12, MaxLevel = 150, Step = 1 },
	Luck = { Base = 500, Growth = 1.6, MaxLevel = 25, Step = 0.02 },
	Offline = { Base = 1000, Growth = 1.8, MaxLevel = 15, Step = 0.05 },
	Storage = { Base = 300, Growth = 1.5, MaxLevel = 40, Step = 5 },
	Base = { Base = 5000, Growth = 4, MaxLevel = 6, Step = 1 },
	Mutation = { Base = 2000, Growth = 1.7, MaxLevel = 40, Step = 0.005 },
	Assist = { Base = 800, Growth = 1.7, MaxLevel = 20, Step = 0.005 },
	Income = { Base = 1500, Growth = 1.9, MaxLevel = 60, Step = 0.1 },
}

-- Progression (08). Rebirth n (0-based count already done) needs RebirthMoneyBase * RebirthMoneyGrowth^n
-- cash (never less than RebirthPaceSeconds of your best creatures' income) AND a creature caught in zone
-- RebirthZone (ASK-47). A rebirth resets cash, power, speed, both training tiers and every creature except the
-- exclusives (ProgressionLogic). tests/node/run.js simulates a run against these numbers; change them together.
Config.Progression = {
	RebirthMoneyBase = 500000,
	RebirthMoneyGrowth = 6,
	RebirthMaxCount = 30,
	RebirthPaceSeconds = 120, -- minimum cash goal in seconds of potential income
	IncomePerRebirth = 0.25, -- permanent income multiplier: 1 + this * rebirths
	TrainingPerRebirth = 0.25, -- permanent treadmill and spit platform gain multiplier: 1 + this * rebirths
	RebirthZone = 12, -- a rebirth needs a creature caught in this zone (Infinity Realm) plus the cash goal
	LuckLevelsPerRebirth = 1, -- permanent Luck levels (same scale as the Luck upgrade)
	ShardsBase = 2, -- rebirth currency granted: ShardsBase + ShardsPerRebirth * rebirths done
	ShardsPerRebirth = 1,
	ConfirmSeconds = 60, -- a preview stays confirmable this long
	FuseCount = 3, -- identical creatures consumed by one fusion
	MachineCostFactor = 4, -- mutation machine price = factor * the creature's sale price
	MachineMinCost = 250,
	MachineFailChance = 0.25, -- chance the machine does nothing (the price is still paid)
	PrestigeEnabled = 1, -- 0 turns advanced prestige off
	PrestigeRebirths = 10, -- rebirths needed to ascend
	PrestigeIncomePerLevel = 0.5, -- permanent income multiplier per prestige level
	PrestigeShardBonus = 10, -- shards you hold right after ascending (they replace the old balance)
	PlazaRange = 60, -- studs from a plaza station to use the mutation machine or fusion
	RequestRateCount = 10,
	RequestRateWindow = 3,
}

-- Training (ASK-47, the "3-lane economy"): Cash buys tiers, pads and upgrades; the treadmill raises the speed level;
-- the spit platform raises spit power. The two stats only grow by training (the old Power and Speed shop upgrades
-- are retired; their saved levels stay readable). Every base has one treadmill and one spit platform behind its back
-- fence (WorldBuilder.buildTraining); only the owner trains on them. The server polls positions (TrainingService):
-- standing on your treadmill adds SpeedGainPerTick every TrainTickSeconds; a charge released on your platform adds
-- PowerGainPerHit times the charge tier's multiplier (a Super Perfect also times SuperPerfectBonus, and the tier's
-- SuperWindow widens the Super Perfect band for platform hits only). Gains are times 1 + TrainingPerRebirth * rebirths.
-- A tier is bought with cash and needs the stat to have reached its Min*Requirement first (from the starting stat up
-- to 70% of the cap on a 2.5-power curve, so trained stats gate the next tier). Costs grow x3.2 from
-- $1,000 and gains x1.13 per tier (tests/node/run.js checks the rows and simulates the pacing). Look (1-4) picks the
-- model and Grade (1-5) its effects: the Treadmill System 138368737963225 by SleeplessDev has four treadmill looks;
-- the spit platform 88287668295893 (agent_reco's own) has one, tinted per look. Both are geometry only, cleaned by
-- tools/rbxm_to_rbxmx.py into assets/training; the pack's scripts, remotes, GUI and DataStore are not used.
Config.Training = {
	TrainTickSeconds = 1, -- the pack's treadmill cooldown
	TrainPollSeconds = 0.2, -- how often the server checks who stands on a station
	HitCooldownSeconds = 0.5, -- after a platform hit
	HitMaxHoldSeconds = 10, -- a longer hold is dropped
	SuperPerfectBonus = 1.5,
	MaxSpeedLevel = 2400,
	MaxPower = 4410,
	TrainRange = 30, -- studs from your own station (or the matching lobby shop) to buy its next tier
	TrainRateCount = 12,
	TrainRateWindow = 2,
	PopupSeconds = 1, -- the "+N" popup
	RunAnimation = 913376220, -- the pack's treadmill run (played by the client)
	AnimationSpeed = 1.5,
	FxDistance = 80, -- stations farther than this from the camera show no belt motion or particles
	-- Placement behind the back fence, in the base's own frame (x across, z away from the plaza).
	BackGap = 4, -- studs from the back fence to the stations' near edge
	SlabDepth = 24, -- the floor slab behind the base (from the last pad row's floor edge) the stations stand on
	PlatformYaw = 0, -- degrees: turns the platform so its target board is at the far end
	PlatformDeck = 0.6, -- studs above the slab of the platform lane's walkable top (an invisible collider)
	TreadmillX = -14,
	PlatformX = 14,
	TreadmillLength = 12.8, -- the source treadmill's length (its frame and belt run along X)
	PlatformLength = 16, -- the platform mesh (6 studs long in the source) is scaled to this length
	HitboxHeight = 7, -- studs above the deck a standing player still counts as on the station
	BeltTexture = "rbxassetid://4733841640", -- the source's belt beam
	BeltSpeed = 2, -- texture scroll; look 4 runs at twice this
	-- The four looks (ASK-51): basic grey/white, icy blue with swirling wisps, lavender with a glowing outline and
	-- floating sparkles, gold with a shine aura, a light and a decorated pad. These are the treadmill's only; the spit
	-- platform keeps its ASK-47 look in PlatformLooks below. Glow tints the treadmill's screen. Frame / Trim / Material
	-- repaint the treadmill (Frame on its lightest parts: posts and crossbar; Trim on the rails, base and console).
	-- IconColor colours the bolt on the treadmill's sign. Emitters are rebuilt on the client at graphics 1/2/3
	-- (graphics 1 shows none) times GradeRate[Grade]; Orbit emitters ride points circling the footprint, so their
	-- wisps leave a rising spiral. Highlight (look 3), Light (look 4) and Pad (look 4). Mobile budget: at most
	-- 3 emitters, 1 Highlight and 1 light per station, about 20 particles a second at full rate, only within FxDistance.
	GradeRate = { 0.6, 0.7, 0.8, 0.9, 1 },
	Looks = {
		{
			Name = "Basic",
			Glow = Color3.fromRGB(85, 132, 219),
			Frame = Color3.fromRGB(232, 234, 238),
			Trim = Color3.fromRGB(176, 180, 188),
			Material = Enum.Material.SmoothPlastic,
			IconColor = Color3.fromRGB(230, 232, 238),
			Emitters = {},
		},
		{
			Name = "Frost",
			Glow = Color3.fromRGB(146, 240, 255),
			Frame = Color3.fromRGB(205, 242, 255),
			Trim = Color3.fromRGB(120, 200, 245),
			Material = Enum.Material.Ice,
			IconColor = Color3.fromRGB(120, 225, 255),
			Emitters = {
				{ Texture = "rbxassetid://16664715772", Flipbook = true, Orbit = { Points = 2, Speed = 1.6, Margin = 0.6 }, Rates = { 0, 3, 6 }, Life = { 1.4, 1.8 }, Speed = { 1.2, 1.6 }, Size = 1.6, Color = Color3.fromRGB(180, 240, 255), LightEmission = 0.4 },
				{ Texture = "rbxassetid://10598374841", Rates = { 0, 3, 6 }, Life = { 1, 1.6 }, Speed = { 0.4, 1 }, Size = 0.45, Color = Color3.fromRGB(210, 248, 255), LightEmission = 1 },
			},
		},
		{
			Name = "Aura",
			Glow = Color3.fromRGB(205, 170, 255),
			Frame = Color3.fromRGB(205, 185, 255),
			Trim = Color3.fromRGB(150, 115, 240),
			Material = Enum.Material.SmoothPlastic,
			IconColor = Color3.fromRGB(190, 140, 255),
			Emitters = {
				{ Texture = "rbxassetid://10598374841", Rates = { 0, 4, 8 }, Life = { 1.5, 2.2 }, Speed = { 0.5, 1 }, Size = 0.8, Color = Color3.fromRGB(225, 200, 255), LightEmission = 1 },
				{ Texture = "rbxassetid://1075864321", Rates = { 0, 1, 2 }, Life = { 1.5, 1.5 }, Speed = { 0, 0 }, Size = 4, Color = Color3.fromRGB(175, 130, 255), LightEmission = 1 },
			},
			Highlight = { Fill = Color3.fromRGB(170, 120, 255), FillTransparency = 0.7, Outline = Color3.fromRGB(175, 95, 255), OutlineTransparency = 0 },
		},
		{
			Name = "Blaze",
			Glow = Color3.fromRGB(255, 193, 49),
			Frame = Color3.fromRGB(255, 214, 92),
			Trim = Color3.fromRGB(235, 165, 30),
			Material = Enum.Material.Foil,
			IconColor = Color3.fromRGB(255, 200, 40),
			Emitters = {
				{ Texture = "rbxassetid://1075864321", Rates = { 0, 2, 3 }, Life = { 1.2, 1.6 }, Speed = { 0, 0 }, Size = 5, Color = Color3.fromRGB(255, 220, 120), LightEmission = 1 },
				{ Texture = "rbxassetid://10598374841", Rates = { 0, 5, 10 }, Life = { 1, 2 }, Speed = { 2, 3 }, Size = 0.6, Color = Color3.fromRGB(255, 210, 70), LightEmission = 1 },
			},
			Light = { Color = Color3.fromRGB(255, 205, 90), Brightness = 1.2, Range = 14 },
			-- A plum plate inside a gold rim with a gold stud on each corner, under the whole treadmill (built by the server).
			Pad = { Margin = 1.6, Height = 0.3, Rim = 0.7, Plate = Color3.fromRGB(70, 30, 70), RimColor = Color3.fromRGB(255, 196, 60), Stud = 1.1 },
		},
	},
	-- The treadmill's floating sign (WorldBuilder): a bolt in the look's IconColor, "X{n} SPEED" (n = the tier's
	-- SpeedGainPerTick relative to tier 1) and "Requirement: N" (the tier's MinSpeedRequirement, the gate TrainingLogic
	-- checks before selling it). The size is in studs, so it shrinks with distance like the rest of the station.
	Sign = { Width = 8, Height = 3.4, Lift = 1, MaxDistance = 60, Bolt = "ϟ" },
	-- The spit platform's looks, unchanged from ASK-47: Glow tints its glow trim, and the source emitters (look 1 has
	-- none) run at graphics 1/2/3 times PlatformGradeRate[Grade] (Grade / 5).
	PlatformGradeRate = { 0.2, 0.4, 0.6, 0.8, 1 },
	PlatformLooks = {
		{ Name = "Basic", Glow = Color3.fromRGB(85, 132, 219), Emitters = {} },
		{
			Name = "Frost",
			Glow = Color3.fromRGB(146, 240, 255),
			Emitters = {
				{ Texture = "rbxassetid://16664715772", Rates = { 0, 10, 20 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 0.9, Color = Color3.fromRGB(146, 240, 255), LightEmission = 0.3 },
			},
		},
		{
			Name = "Aura",
			Glow = Color3.fromRGB(255, 255, 255),
			Emitters = {
				{ Texture = "rbxassetid://1851669703", Rates = { 0, 2, 4 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 2, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },
				{ Texture = "rbxassetid://1075864321", Rates = { 0, 1, 2 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 4.5, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },
			},
		},
		{
			Name = "Blaze",
			Glow = Color3.fromRGB(255, 193, 49),
			Emitters = {
				{ Texture = "rbxassetid://1075864321", Rates = { 0, 3, 6 }, Life = { 1, 1 }, Speed = { 0, 0 }, Size = 3, Color = Color3.fromRGB(255, 255, 255), LightEmission = 1 },
				{ Texture = "rbxassetid://10598374841", Rates = { 0, 4, 8 }, Life = { 1, 2 }, Speed = { 2.5, 2.5 }, Size = 0.75, Color = Color3.fromRGB(255, 193, 49), LightEmission = 1 },
			},
		},
	},
}

Config.Treadmill = {
	Source = "138368737963225",
	Tiers = {
		{ Tier = 1, CashCost = 0, MinSpeedRequirement = 0, SpeedGainPerTick = 1, Look = 1, Grade = 1 },
		{ Tier = 2, CashCost = 1000, MinSpeedRequirement = 1, SpeedGainPerTick = 1.1, Look = 1, Grade = 2 },
		{ Tier = 3, CashCost = 3200, MinSpeedRequirement = 6, SpeedGainPerTick = 1.3, Look = 1, Grade = 3 },
		{ Tier = 4, CashCost = 10240, MinSpeedRequirement = 17, SpeedGainPerTick = 1.4, Look = 1, Grade = 4 },
		{ Tier = 5, CashCost = 32768, MinSpeedRequirement = 34, SpeedGainPerTick = 1.6, Look = 1, Grade = 5 },
		{ Tier = 6, CashCost = 104857, MinSpeedRequirement = 60, SpeedGainPerTick = 1.8, Look = 2, Grade = 1 },
		{ Tier = 7, CashCost = 335544, MinSpeedRequirement = 94, SpeedGainPerTick = 2.1, Look = 2, Grade = 2 },
		{ Tier = 8, CashCost = 1073741, MinSpeedRequirement = 138, SpeedGainPerTick = 2.4, Look = 2, Grade = 3 },
		{ Tier = 9, CashCost = 3435973, MinSpeedRequirement = 193, SpeedGainPerTick = 2.7, Look = 2, Grade = 4 },
		{ Tier = 10, CashCost = 10995116, MinSpeedRequirement = 259, SpeedGainPerTick = 3, Look = 2, Grade = 5 },
		{ Tier = 11, CashCost = 35184372, MinSpeedRequirement = 338, SpeedGainPerTick = 3.4, Look = 3, Grade = 1 },
		{ Tier = 12, CashCost = 112589990, MinSpeedRequirement = 428, SpeedGainPerTick = 3.8, Look = 3, Grade = 2 },
		{ Tier = 13, CashCost = 360287970, MinSpeedRequirement = 533, SpeedGainPerTick = 4.3, Look = 3, Grade = 3 },
		{ Tier = 14, CashCost = 1152921504, MinSpeedRequirement = 651, SpeedGainPerTick = 4.9, Look = 3, Grade = 4 },
		{ Tier = 15, CashCost = 3689348814, MinSpeedRequirement = 783, SpeedGainPerTick = 5.5, Look = 3, Grade = 5 },
		{ Tier = 16, CashCost = 11805916207, MinSpeedRequirement = 930, SpeedGainPerTick = 6.3, Look = 4, Grade = 1 },
		{ Tier = 17, CashCost = 37778931862, MinSpeedRequirement = 1093, SpeedGainPerTick = 7.1, Look = 4, Grade = 2 },
		{ Tier = 18, CashCost = 120892581961, MinSpeedRequirement = 1272, SpeedGainPerTick = 8, Look = 4, Grade = 3 },
		{ Tier = 19, CashCost = 386856262276, MinSpeedRequirement = 1468, SpeedGainPerTick = 9, Look = 4, Grade = 4 },
		{ Tier = 20, CashCost = 1237940039285, MinSpeedRequirement = 1680, SpeedGainPerTick = 10.2, Look = 4, Grade = 5 },
	},
}

Config.SpitPlatform = {
	Source = "88287668295893",
	Tiers = {
		{ Tier = 1, CashCost = 0, MinPowerRequirement = 0, PowerGainPerHit = 2, SuperWindow = 0, Look = 1, Grade = 1 },
		{ Tier = 2, CashCost = 1000, MinPowerRequirement = 12, PowerGainPerHit = 2.3, SuperWindow = 0.0015, Look = 1, Grade = 2 },
		{ Tier = 3, CashCost = 3200, MinPowerRequirement = 21, PowerGainPerHit = 2.6, SuperWindow = 0.003, Look = 1, Grade = 3 },
		{ Tier = 4, CashCost = 10240, MinPowerRequirement = 41, PowerGainPerHit = 2.9, SuperWindow = 0.0045, Look = 1, Grade = 4 },
		{ Tier = 5, CashCost = 32768, MinPowerRequirement = 73, PowerGainPerHit = 3.3, SuperWindow = 0.006, Look = 1, Grade = 5 },
		{ Tier = 6, CashCost = 104857, MinPowerRequirement = 119, PowerGainPerHit = 3.7, SuperWindow = 0.0075, Look = 2, Grade = 1 },
		{ Tier = 7, CashCost = 335544, MinPowerRequirement = 183, PowerGainPerHit = 4.2, SuperWindow = 0.009, Look = 2, Grade = 2 },
		{ Tier = 8, CashCost = 1073741, MinPowerRequirement = 264, PowerGainPerHit = 4.7, SuperWindow = 0.0105, Look = 2, Grade = 3 },
		{ Tier = 9, CashCost = 3435973, MinPowerRequirement = 364, PowerGainPerHit = 5.3, SuperWindow = 0.012, Look = 2, Grade = 4 },
		{ Tier = 10, CashCost = 10995116, MinPowerRequirement = 486, PowerGainPerHit = 6, SuperWindow = 0.0135, Look = 2, Grade = 5 },
		{ Tier = 11, CashCost = 35184372, MinPowerRequirement = 629, PowerGainPerHit = 6.8, SuperWindow = 0.015, Look = 3, Grade = 1 },
		{ Tier = 12, CashCost = 112589990, MinPowerRequirement = 796, PowerGainPerHit = 7.7, SuperWindow = 0.0165, Look = 3, Grade = 2 },
		{ Tier = 13, CashCost = 360287970, MinPowerRequirement = 986, PowerGainPerHit = 8.7, SuperWindow = 0.018, Look = 3, Grade = 3 },
		{ Tier = 14, CashCost = 1152921504, MinPowerRequirement = 1203, PowerGainPerHit = 9.8, SuperWindow = 0.0195, Look = 3, Grade = 4 },
		{ Tier = 15, CashCost = 3689348814, MinPowerRequirement = 1445, PowerGainPerHit = 11.1, SuperWindow = 0.021, Look = 3, Grade = 5 },
		{ Tier = 16, CashCost = 11805916207, MinPowerRequirement = 1716, PowerGainPerHit = 12.5, SuperWindow = 0.0225, Look = 4, Grade = 1 },
		{ Tier = 17, CashCost = 37778931862, MinPowerRequirement = 2014, PowerGainPerHit = 14.1, SuperWindow = 0.024, Look = 4, Grade = 2 },
		{ Tier = 18, CashCost = 120892581961, MinPowerRequirement = 2342, PowerGainPerHit = 16, SuperWindow = 0.0255, Look = 4, Grade = 3 },
		{ Tier = 19, CashCost = 386856262276, MinPowerRequirement = 2701, PowerGainPerHit = 18, SuperWindow = 0.027, Look = 4, Grade = 4 },
		{ Tier = 20, CashCost = 1237940039285, MinPowerRequirement = 3090, PowerGainPerHit = 20.4, SuperWindow = 0.0285, Look = 4, Grade = 5 },
	},
}

-- Rebirth shop: bought with shards, kept through every rebirth. cost(level) = floor(Cost * Growth^level).
Config.Perks = {
	StartCash = { Cost = 2, Growth = 2, MaxLevel = 6, Step = 250000 },
	Lucky = { Cost = 3, Growth = 2, MaxLevel = 5, Step = 2 },
}

-- Titles, special effects and exclusive creatures unlock from the best rebirth count ever reached and
-- the prestige level (both are kept when you ascend).
Config.Titles = {
	{ Name = "Rookie Spitter", Rebirths = 0, Prestige = 0 },
	{ Name = "Reborn", Rebirths = 1, Prestige = 0 },
	{ Name = "Wall Dodger", Rebirths = 3, Prestige = 0 },
	{ Name = "Brainrot Baron", Rebirths = 6, Prestige = 0 },
	{ Name = "Spit Legend", Rebirths = 10, Prestige = 0 },
	{ Name = "Ascendant", Rebirths = 0, Prestige = 1 },
	{ Name = "Eternal Spitter", Rebirths = 0, Prestige = 3 },
}
Config.RebirthEffects = {
	{ Id = "Sparks", Rebirths = 1, Prestige = 0 },
	{ Id = "Flames", Rebirths = 3, Prestige = 0 },
	{ Id = "Galaxy", Rebirths = 6, Prestige = 0 },
	{ Id = "Halo", Rebirths = 0, Prestige = 1 },
}
-- Particle look of each rebirth effect (client/RebirthEffects); Id matches Config.RebirthEffects.
Config.RebirthEffectLooks = {
	Sparks = { Color = Color3.fromRGB(255, 240, 120), Rate = 6, Speed = 4, LifeMin = 0.8, LifeMax = 1.4, Size = 0.5 },
	Flames = { Color = Color3.fromRGB(255, 120, 40), Rate = 14, Speed = 6, LifeMin = 0.8, LifeMax = 1.4, Size = 0.6 },
	Galaxy = { Color = Color3.fromRGB(170, 110, 255), Rate = 16, Speed = 5, LifeMin = 0.8, LifeMax = 1.4, Size = 0.5 },
	Halo = { Color = Color3.fromRGB(255, 250, 220), Rate = 10, Speed = 3, LifeMin = 1, LifeMax = 1.6, Size = 0.5 },
}
Config.RebirthEffectTuning = {
	ReducedMotionRate = 0.4, -- fraction of the emission rate with reduced motion
	TitleHeight = 2.6, -- studs above the head
	TitleDistance = 60, -- studs the title tag stays visible
}
-- A mutation's look (collection.md: each mutation looks distinct): the creature's colours blend toward
-- Color by Mix, its parts take Material, and Rate > 0 adds a particle shimmer. Normal has no entry.
Config.MutationLooks = {
	Golden = { Color = Color3.fromRGB(255, 200, 40), Mix = 0.75, Material = Enum.Material.Metal, Rate = 0 },
	Diamond = { Color = Color3.fromRGB(140, 230, 255), Mix = 0.7, Material = Enum.Material.Glass, Rate = 3 },
	Frozen = { Color = Color3.fromRGB(190, 235, 255), Mix = 0.7, Material = Enum.Material.Ice, Rate = 2 },
	Toxic = { Color = Color3.fromRGB(120, 255, 60), Mix = 0.65, Material = Enum.Material.Slate, Rate = 4 },
	Electric = { Color = Color3.fromRGB(255, 245, 90), Mix = 0.6, Material = Enum.Material.Neon, Rate = 5 },
	Lava = { Color = Color3.fromRGB(255, 90, 20), Mix = 0.75, Material = Enum.Material.CrackedLava, Rate = 6 },
	Rainbow = { Color = Color3.fromRGB(255, 120, 200), Mix = 0.6, Material = Enum.Material.Neon, Rate = 6 },
	Galaxy = { Color = Color3.fromRGB(110, 60, 200), Mix = 0.8, Material = Enum.Material.Foil, Rate = 8 },
	Glitched = { Color = Color3.fromRGB(0, 255, 200), Mix = 0.8, Material = Enum.Material.ForceField, Rate = 10 },
	Celestial = { Color = Color3.fromRGB(255, 250, 230), Mix = 0.85, Material = Enum.Material.Neon, Rate = 12 },
}
Config.MutationShimmer = { LifeMin = 0.6, LifeMax = 1.2, SpeedMin = 1, SpeedMax = 3, Size = 0.35 }
-- Rarity auras (ASK-62, client/RarityAuras): a glow, soft particles and an optional outline around creatures of a rarity,
-- keyed off the model's Rarity attribute (not its mutation: the Celestial mutation is not the Divine rarity). Each client
-- draws them on a hidden part sized to the model's bounding box, so they fit any model (today's part creatures and
-- imported meshes alike) and never change the creature's own colours or materials. Intensity (rises with tier) multiplies
-- Brightness and Rate; Range, Size and Speed are per stud of the model's largest side (Range about 1 keeps the light on
-- its own pad, 7 studs apart, so it does not tint the neighbours). Highlight adds an outline only (no fill) with
-- OutlineTransparency Outline. Switch a tier on or off with Enabled. Values tuned on the base pads in a Studio playtest.
Config.RarityAura = {
	Common = { Enabled = false, Color = Config.RarityStyle.Common.Color, Intensity = 0.2, Brightness = 1, Range = 0.9, Rate = 8, Size = 0.25, Speed = 0.1, Highlight = false, Outline = 0.6 },
	Uncommon = { Enabled = false, Color = Config.RarityStyle.Uncommon.Color, Intensity = 0.27, Brightness = 1, Range = 0.9, Rate = 8, Size = 0.25, Speed = 0.1, Highlight = false, Outline = 0.55 },
	Rare = { Enabled = false, Color = Config.RarityStyle.Rare.Color, Intensity = 0.34, Brightness = 1.2, Range = 0.95, Rate = 10, Size = 0.27, Speed = 0.1, Highlight = false, Outline = 0.5 },
	Epic = { Enabled = false, Color = Config.RarityStyle.Epic.Color, Intensity = 0.41, Brightness = 1.4, Range = 0.95, Rate = 12, Size = 0.29, Speed = 0.1, Highlight = false, Outline = 0.4 },
	Legendary = { Enabled = false, Color = Config.RarityStyle.Legendary.Color, Intensity = 0.48, Brightness = 1.6, Range = 1, Rate = 14, Size = 0.32, Speed = 0.11, Highlight = false, Outline = 0.3 },
	Mythic = { Enabled = false, Color = Config.RarityStyle.Mythic.Color, Intensity = 0.55, Brightness = 1.8, Range = 1.05, Rate = 16, Size = 0.35, Speed = 0.11, Highlight = false, Outline = 0.2 },
	Godly = { Enabled = true, Color = Config.RarityStyle.Godly.Color, Intensity = 0.62, Brightness = 2, Range = 1.1, Rate = 18, Size = 0.38, Speed = 0.12, Highlight = true, Outline = 0.1 },
	Secret = { Enabled = true, Color = Config.RarityStyle.Secret.Color, Intensity = 0.69, Brightness = 2.1, Range = 1.12, Rate = 19, Size = 0.39, Speed = 0.12, Highlight = true, Outline = 0.08 }, -- on (Godly and above); its dark purple is the faintest glow of the set
	Divine = { Enabled = true, Color = Config.RarityStyle.Divine.Color, Intensity = 0.76, Brightness = 2.2, Range = 1.15, Rate = 20, Size = 0.4, Speed = 0.12, Highlight = true, Outline = 0.05 },
	Cosmic = { Enabled = true, Color = Config.RarityStyle.Cosmic.Color, Intensity = 0.84, Brightness = 2.4, Range = 1.2, Rate = 22, Size = 0.42, Speed = 0.13, Highlight = true, Outline = 0.04 },
	Eternal = { Enabled = true, Color = Config.RarityStyle.Eternal.Color, Intensity = 0.92, Brightness = 2.6, Range = 1.25, Rate = 24, Size = 0.44, Speed = 0.13, Highlight = true, Outline = 0.02 },
	Transcendent = { Enabled = true, Color = Config.RarityStyle.Transcendent.Color, Intensity = 1, Brightness = 2.8, Range = 1.3, Rate = 26, Size = 0.46, Speed = 0.14, Highlight = true, Outline = 0 },
}
-- Rarity aura budget (client/RarityAuras): only the AuraMaxCount nearest creatures within AuraMaxDistance studs of the
-- camera wear one (the creature carried on your own head counts as distance 0). Below AuraLightGraphics there is no aura
-- at all; at graphics 2 the particle rate is scaled by AuraLowGraphicsRate and the outline needs AuraOutlineGraphics.
-- Reduced motion keeps the glow and outline and scales the particles' rate and speed. Roblox draws at most 31 Highlights.
Config.RarityAuraTuning = {
	AuraMaxDistance = 90, -- studs from the camera
	AuraKeepMargin = 10, -- studs past AuraMaxDistance a shown aura stays, so it does not flicker at the edge
	AuraMaxCount = 12,
	AuraInterval = 0.25, -- seconds between range checks
	AuraLightGraphics = 2, -- lowest graphics level with any aura (graphics 1: none)
	AuraParticleGraphics = 2, -- lowest graphics level with particles
	AuraOutlineGraphics = 2, -- lowest graphics level with the Highlight outline
	AuraFullGraphics = 3, -- graphics level with the full particle rate (below it: AuraLowGraphicsRate)
	AuraLowGraphicsRate = 0.4, -- fraction of the particle rate at graphics 2
	AuraReducedMotionRate = 0.3, -- fraction of the particle rate with reduced motion
	AuraReducedMotionSpeed = 0, -- fraction of the particle speed with reduced motion (0: they twinkle in place)
	AuraFill = 0.9, -- the hidden aura part is this share of the model's bounding box (stays inside it)
	AuraMaxRange = 40, -- studs; caps the light on very large models (PointLight allows 60)
	AuraLifeMin = 0.8, -- seconds a particle lives
	AuraLifeMax = 1.6,
	AuraPeakAt = 0.3, -- share of a particle's life when it is biggest and most visible (it fades in and out around it)
	AuraPeakTransparency = 0.35, -- particle transparency at that peak
}
-- Fusion reveal card and mutation machine spin (client/ProgressionClient).
Config.Reveal = { PopSeconds = 0.55, HoldSeconds = 3, CardWidth = 220, CardHeight = 240, SpinSteps = 12, SpinStep = 0.1 }
-- Spit release sound (client/SpitAudio): gain and playback start in seconds. The 0.5 s offset is provisional until heard.
-- The offset is capped at ReleaseOffsetMaxShare of the clip's loaded TimeLength; an unknown length plays from the start.
-- Spit style bonuses (ASK-54): small perks for some EARNED styles, applied by the server to the equipped style only
-- (EconomyLogic.styleBonus). OFF until the owner sets SpitBonusEnabled = 1. Styles without a row (Galaxy, the pass
-- style, among them) stay cosmetic. Distance multiplies the shot, WallSlow slows the chase wall, Mutation and Luck add
-- that chance to the catch roll. A new style is announced once (Config.Ui.NoticeSeconds) and the reminder repeats at
-- the launch pad or spit platform at most once per session until a non-basic style is equipped.
Config.SpitStyleBonus = {
	SpitBonusEnabled = 0,
	Styles = {
		fire = { Distance = 0.05, WallSlow = 0, Mutation = 0, Luck = 0, Text = "+5% spit distance" },
		ice = { Distance = 0, WallSlow = 0.05, Mutation = 0, Luck = 0, Text = "the wall runs 5% slower" },
		toxic = { Distance = 0, WallSlow = 0, Mutation = 0.05, Luck = 0, Text = "+5% mutation chance" },
		rainbow = { Distance = 0, WallSlow = 0, Mutation = 0, Luck = 0.03, Text = "+3% luck" },
	},
}

Config.SpitAudio = {
	ReleaseVolume = 0.7,
	-- ASK-54: the release is 20% quieter for a shooter whose spit level (the Power stat on the HUD) is above 400.
	QuietAbovePower = 400,
	QuietVolumeScale = 0.8,
	ReleaseOffsetSeconds = 0.5,
	ReleaseOffsetMaxShare = 0.4,
}
-- ASK-50 signage (server/WorldBuilder): campsite PLAYER_DISPLAY and the first alley gate's MAIN_ENTRANCE.
-- Heights are the scaled model's height in studs; the carrier keeps its live SurfaceGuis and goes invisible.
Config.Signage = {
	CampModelId = "127389812355991",
	GateModelId = "133655695525445",
	SignCampY = 19.5, -- centre of the text carrier, on the display's inner panel
	SignCampTextSize = Vector3.new(21, 7, 1), -- the display's inner panel; the live labels fit inside it
	SignCampHeight = 20,
	SignCampDrop = -1.5, -- display centre relative to the carrier (model spans Y8-28, legs end at Y8)
	SignCampOutset = 9, -- studs the dressed sign stands outside the camp's entrance edge, clear of the front fence
	SignCampLegShare = 0.36, -- leg centres at +-share x model width (measured on the mesh)
	SignCampPillarSize = 3.5,
	-- The gate sign scales with the alley (ASK-52): its totems stand on the walls' inner faces (+-HALF), as they did at 24 wide.
	SignGateSize = Vector3.new(HALF * 2, HALF / 4, HALF * 4 / 3),
	SignGateRaise = HALF * 5 / 12,
	SignGateHeight = HALF * 2,
	SignGateDrop = -HALF * 5 / 12,
	SignGateLegShare = 0.365, -- totem centres at +-share x model width (measured on the mesh)
	SignGatePillarSize = HALF * 5 / 12,
	SignPillarColor = Color3.fromRGB(105, 64, 38), -- brown pillars from each leg down into the ground
	SignFrontOffset = 2,
}
-- Cosmetic training shot (server/TrainingService broadcasts, client/TrainingFx draws).
Config.TrainingShot = {
	ShotSeconds = 0.4,
	ShotRiseY = 1.5,
	ShotArc = 4,
	ShotViewDistance = 160,
	ShotBallSize = 0.7,
	ShotImpactSize = 1.5,
	ShotImpactSeconds = 0.12,
	ShotColor = Color3.fromRGB(110, 235, 110),
	ShotPowerPerTier = 10,
	ShotPowerMax = 200,
	ShotTargetHeightShare = 0.7, -- height of the aim point on the platform mesh's far-end board, as a share of the mesh height
	ShotTargetInset = 0.5, -- studs in from the mesh's far end
}
-- Supplied by agent_reco; rights and access for the eventual experience remain unverified.
Config.BackgroundMusic = { AssetId = "rbxassetid://1837465295", Volume = 0.4 }
-- Zone dressing from cleaned Creator Store models (src/server/ZoneAssetParts, docs/ZONE-ASSET-AUDIT.md).
-- Standing copies sit on the ground: Size is the largest dimension, Side -1 west / 1 east, Gap the studs
-- from the alley edge to the visible centre (negative is inside the chase path), At the fraction along the
-- zone from its start, Yaw in degrees, and optional Height flattens the copy to at most that many studs.
-- Anything inside the hallway stays low and outside the clear centre lane, except WalkThrough copies, which
-- stand in the path, and Overhang copies, whose trunks stand outside but whose canopies may hang over
-- the walls; like everything here they are noninteractive, so players walk straight through.
-- FloorSnow lays FloorSnowTiles tiles of that model over the walking floor, FloorSnowHeight studs deep.
-- WallModel skins the zone's chase walls; FloorModel becomes its floor overlay.
-- Candy Valley's keys (Stand*, WallTop*, BrickFloor*, WallSkin*, Cloud*, Sky*) and Grassland's (Vine*,
-- GrassFloor*, Tiki*, Torch*, Palms, ReplacesScenery) are described in their entries.
Config.ZoneDressing = {
	-- The first zone (Common), from the safe line to 100 studs down the alley.
	["Grassland"] = {
		-- Vine wall trellis panels (wooden posts, green vine slats on the model's -X face) on both faces of every
		-- chase wall, vines facing away from the wall: scaled evenly to VineHeight from VineBottom (below the floor)
		-- so they keep their depth, whole panels along each wall, stretched only along it to fit.
		VineModel = "92105242",
		VineHeight = 14,
		VineBottom = 0,
		-- The Texture Pack's baseplate (GrassFloorPart) as the walking floor, its Top image tiled every
		-- GrassFloorTile studs (the walkway's width, so the image's darker edges meet under the vine walls rather
		-- than down the middle); its dirt side images are dropped.
		GrassFloorModel = "90969435372168",
		GrassFloorPart = "Baseplate",
		GrassFloorTile = Config.World.AlleyWidth,
		-- Two Tiki Idols at the front, one against each wall, facing the walkway: TikiHeight tall, the face's
		-- front TikiInner studs from the centre, centred TikiAt studs past the gate. ASK-54: the launch pad now
		-- spans the first 18 studs past the gate (to z -6), so the idols stand just beyond its far edge, not on it.
		TikiModel = "134817609305868",
		TikiHeight = 6,
		TikiInner = HALF - 3.8,
		TikiAt = 20,
		-- Tiki Torches lining both walls behind the idols: TorchCount per side from TorchFrom to TorchTo studs
		-- past the gate, TorchHeight tall, inner edge TorchInner studs from the centre. Their flames are
		-- Config.ZoneTorchFire (client); the source's emitters, light and sound are dropped by the cleaner.
		TorchModel = "660798597",
		TorchHeight = 7,
		TorchInner = HALF - 3.4,
		TorchFrom = 27, -- ASK-54: the same 7 studs behind the idols as before, so none stands on the launch pad
		TorchTo = 95,
		TorchCount = 9,
		-- Palms outside the walls and in front of the gate. Height in studs; Inner the studs from the centre to
		-- the copy's nearest point (outside the walls, so no canopy reaches over the walkway and the sky above
		-- it stays open); At the studs past the gate to its centre (negative: in front of the gate, lobby side);
		-- Variant names one tree of a multi-tree pack. Big Palm Tree 94670173895645 (4 per side) with
		-- Realistic Palm Trees 99808919561383 mixed in.
		Palms = {
			{ Id = "94670173895645", Height = 54, Side = -1, Inner = HALF + 1, At = 16, Yaw = 0 },
			{ Id = "94670173895645", Height = 62, Side = -1, Inner = HALF + 1, At = 39, Yaw = 140 },
			{ Id = "94670173895645", Height = 56, Side = -1, Inner = HALF + 1, At = 62, Yaw = 250 },
			{ Id = "94670173895645", Height = 60, Side = -1, Inner = HALF + 1, At = 84, Yaw = 70 },
			{ Id = "94670173895645", Height = 60, Side = 1, Inner = HALF + 1, At = 16, Yaw = 200 },
			{ Id = "94670173895645", Height = 54, Side = 1, Inner = HALF + 1, At = 39, Yaw = 310 },
			{ Id = "94670173895645", Height = 62, Side = 1, Inner = HALF + 1, At = 62, Yaw = 30 },
			{ Id = "94670173895645", Height = 56, Side = 1, Inner = HALF + 1, At = 84, Yaw = 110 },
			{ Id = "99808919561383", Variant = "Palm tree 7", Height = 34, Side = -1, Inner = HALF + 10, At = 28, Yaw = 90 },
			{ Id = "99808919561383", Variant = "Trimmed Palm Tree 8", Height = 30, Side = -1, Inner = HALF + 10, At = 73, Yaw = 200 },
			{ Id = "99808919561383", Variant = "Trimmed Palm Tree 8", Height = 30, Side = 1, Inner = HALF + 10, At = 28, Yaw = 20 },
			{ Id = "99808919561383", Variant = "Palm tree 3", Height = 38, Side = 1, Inner = HALF + 10, At = 73, Yaw = 300 },
			-- In front of the gate, either side of the way in: outside the gate posts and the sign, past the safe
			-- line and short of the shops.
			{ Id = "99808919561383", Variant = "Palm tree 7", Height = 16, Side = -1, Inner = HALF * 17 / 12, At = -10, Yaw = 270 },
			{ Id = "99808919561383", Variant = "Trimmed Palm Tree 8", Height = 16, Side = 1, Inner = HALF * 17 / 12, At = -10, Yaw = 90 },
		},
		-- A palm beside the zone is kept within its length; one in front of the gate keeps PalmFrontClear studs
		-- past it, so it stands off the safe line (z 11 to 13).
		PalmFrontClear = 2,
		-- The Realistic Palm Trees stand on tall splayed roots; each tree sinks this fraction of its height below the
		-- ground so the roots are buried up to the trunk's flare (measured in Studio against a ruler: the flare tops
		-- out at about 0.21, 0.22 and 0.15 of the height).
		PalmRootSink = { ["Palm tree 7"] = 0.22, ["Trimmed Palm Tree 8"] = 0.23, ["Palm tree 3"] = 0.16 },
		-- The old placeholder blob trees (WorldBuilder Scenery) give way to the palms.
		ReplacesScenery = true,
		LaneHalfWidth = HALF - 4, -- studs either side of the alley centre kept clear of decorations
	},
	["Candy Valley"] = {
		-- Two Cotton Candy Stands frame the entrance outside the walls, past the wall-top pads and the
		-- sign's ends: StandHeight tall, inner edge StandInner studs from the centre, StandAt studs past the gate.
		StandModel = "1912827351",
		StandHeight = 26,
		StandInner = HALF + 11,
		StandAt = 2,
		-- Cotton candy pads along both wall tops, scaled evenly by WallTopScale and sitting on the rim
		-- (WallTopBase). Their inner edge reaches at most WallTopReach studs past the walls over the walkway.
		WallTopModel = "5665068710",
		WallTopScale = 1.8,
		WallTopBase = 14.6,
		WallTopReach = 2,
		-- Candy floor bricks, scaled evenly by BrickFloorScale, flattened onto the walking floor and cut to it.
		BrickFloorModel = "423398288",
		BrickFloorScale = 2,
		-- The sprinkle plate's decal as a WallSkinTile-stud tiled skin on both faces of every chase wall,
		-- keeping the plate's own thickness.
		WallSkinModel = "1262979664",
		WallSkinTile = 14,
		-- Candy clouds floating over the walkway: CloudSize studs at their largest, bottom at CloudBottom.
		-- The source is an accessory mesh on a 1-stud handle; CloudMeshSize is its published mesh size.
		CloudModel = "14450337905",
		CloudMeshSize = Vector3.new(2.544, 3.788, 2.317),
		CloudSize = 22,
		CloudBottom = 34,
		CloudAt = { 0.2, 0.5, 0.8 },
		CloudX = { -3, 3, -3 },
		CloudYaw = { 20, 200, 110 },
		-- The Cotton Candy Clouds skybox's one image, as a canopy SkyHeight studs up over this zone only,
		-- SkyWidth across and the zone's length, one image stretched over each face.
		SkySource = "142465452",
		SkyTexture = "rbxassetid://140877448",
		SkyHeight = 150,
		SkyWidth = 180,
	},
	["Cloud Kingdom"] = {
		PanelModel = "9371680959",
		FloorModel = "101651862787665",
	},
	["Frozen Wasteland"] = {
		Standing = {
			-- Outside the walls: four giant Snow trees, turned so their narrower side faces the hallway; the
			-- widest, lowest branches stop at the ice walls and the canopies may hang over the walls (Overhang).
			{
				Id = "15508125361",
				Size = 120,
				Side = -1,
				Gap = 35.5,
				At = 0.25,
				Yaw = 90,
				Overhang = true,
			},
			{
				Id = "15508125361",
				Size = 120,
				Side = -1,
				Gap = 35.5,
				At = 0.75,
				Yaw = 90,
				Overhang = true,
			},
			{
				Id = "15508125361",
				Size = 120,
				Side = 1,
				Gap = 35.5,
				At = 0.25,
				Yaw = 270,
				Overhang = true,
			},
			{
				Id = "15508125361",
				Size = 120,
				Side = 1,
				Gap = 35.5,
				At = 0.75,
				Yaw = 270,
				Overhang = true,
			},
			-- Outside the walls: Ice Crystals, snow mounds, ground patches under the trees and drifts.
			{
				Id = "132757970707421",
				Size = 20,
				Side = 1,
				Gap = 15,
				At = 0.1,
				Yaw = 0,
			},
			{
				Id = "132757970707421",
				Size = 20,
				Side = -1,
				Gap = 15,
				At = 0.62,
				Yaw = 160,
			},
			{
				Id = "15353654638",
				Size = 14,
				Side = -1,
				Gap = 12,
				At = 0.12,
				Yaw = 0,
			},
			{
				Id = "15353654638",
				Size = 14,
				Side = 1,
				Gap = 12,
				At = 0.3,
				Yaw = 90,
			},
			{
				Id = "15353654638",
				Size = 14,
				Side = -1,
				Gap = 12,
				At = 0.5,
				Yaw = 200,
			},
			{
				Id = "15353654638",
				Size = 14,
				Side = 1,
				Gap = 12,
				At = 0.7,
				Yaw = 300,
			},
			{
				Id = "15353654638",
				Size = 14,
				Side = -1,
				Gap = 12,
				At = 0.92,
				Yaw = 45,
			},
			{
				Id = "16164235601",
				Size = 40,
				Side = -1,
				Gap = 35.5,
				At = 0.25,
				Yaw = 0,
			},
			{
				Id = "16164235601",
				Size = 40,
				Side = -1,
				Gap = 35.5,
				At = 0.75,
				Yaw = 30,
			},
			{
				Id = "16164235601",
				Size = 40,
				Side = 1,
				Gap = 35.5,
				At = 0.25,
				Yaw = 60,
			},
			{
				Id = "16164235601",
				Size = 40,
				Side = 1,
				Gap = 35.5,
				At = 0.75,
				Yaw = 90,
			},
			{
				Id = "16069327423",
				Size = 10,
				Side = 1,
				Gap = 8,
				At = 0.42,
				Yaw = 0,
			},
			{
				Id = "16069327423",
				Size = 10,
				Side = -1,
				Gap = 8,
				At = 0.72,
				Yaw = 90,
			},
			-- Inside the hallway: walk-through Snow trees (a quarter of the asset's 42.7 studs) in the walking path.
			{
				Id = "15508125361",
				Size = 10.675,
				Side = -1,
				Gap = -7,
				At = 0.25,
				Yaw = 40,
				WalkThrough = true,
			},
			{
				Id = "15508125361",
				Size = 10.675,
				Side = -1,
				Gap = -5.5,
				At = 0.5,
				Yaw = 160,
				WalkThrough = true,
			},
			{
				Id = "15508125361",
				Size = 10.675,
				Side = 1,
				Gap = -7,
				At = 0.75,
				Yaw = 280,
				WalkThrough = true,
			},
			-- Inside along the base of both walls, outside the clear centre lane (|x| < LaneHalfWidth).
			{
				Id = "132757970707421",
				Size = 4.5,
				Side = -1,
				Gap = -2.3,
				At = 0.3,
				Yaw = 0,
			},
			{
				Id = "132757970707421",
				Size = 4.5,
				Side = 1,
				Gap = -2.3,
				At = 0.45,
				Yaw = 120,
			},
			{
				Id = "132757970707421",
				Size = 4.5,
				Side = -1,
				Gap = -2.3,
				At = 0.7,
				Yaw = 240,
			},
			{
				Id = "132757970707421",
				Size = 4.5,
				Side = 1,
				Gap = -2.3,
				At = 0.9,
				Yaw = 60,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = -1,
				Gap = -1.5,
				At = 0.08,
				Yaw = 90,
				Height = 0.6,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = -1,
				Gap = -1.5,
				At = 0.5,
				Yaw = 90,
				Height = 0.6,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = -1,
				Gap = -1.5,
				At = 0.92,
				Yaw = 90,
				Height = 0.6,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = 1,
				Gap = -1.5,
				At = 0.15,
				Yaw = 90,
				Height = 0.6,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = 1,
				Gap = -1.5,
				At = 0.55,
				Yaw = 90,
				Height = 0.6,
			},
			{
				Id = "16069327423",
				Size = 6,
				Side = 1,
				Gap = -1.5,
				At = 0.75,
				Yaw = 90,
				Height = 0.6,
			},
		},
		LaneHalfWidth = HALF - 4, -- studs either side of the alley centre kept clear of decorations
		WallModel = "5533397292",
		FloorModel = "11687409605",
		FloorSnow = "16164235601",
		FloorSnowTiles = 3,
		FloorSnowHeight = 0.4,
	},
	-- MovingWallRecipe: the zone's moving water/gold floor recipe (3049278531) shells both faces of each
	-- chase wall; client/WaterMotion scrolls its texture like the floor's.
	-- Scatter: Count copies spread along the zone and anywhere across the walking floor (seeded, so every
	-- server builds the same layout); they are WalkThrough and noninteractive.
	["Golden Kingdom"] = {
		MovingWallRecipe = "3049278531",
		Scatter = {
			{
				Id = "25638529",
				Count = 10,
				Size = 6,
				Seed = 11,
			},
		},
	},
	-- RockWallModel: rows of that model, scaled evenly (its own depth-to-height ratio) and centred on each
	-- side's chase walls, so the 3D rock covers both faces, reaches below the ground and above the wall
	-- top, and stands a few studs into the hallway; collision stays with the unchanged walls.
	-- TreeLaneHalfWidth: walk-through trees keep this many studs either side of the centre line clear.
	["Lava Canyon"] = {
		Standing = {
			-- Inside the hallway: eight walk-through Lava Trees, alternating sides of the clear centre.
			{
				Id = "144047304",
				Size = 10,
				Side = -1,
				Gap = -HALF * 0.4,
				At = 0.08,
				Yaw = 0,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = 1,
				Gap = -HALF * 0.4,
				At = 0.2,
				Yaw = 45,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = -1,
				Gap = -HALF * 0.4,
				At = 0.32,
				Yaw = 90,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = 1,
				Gap = -HALF * 0.4,
				At = 0.44,
				Yaw = 135,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = -1,
				Gap = -HALF * 0.4,
				At = 0.56,
				Yaw = 180,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = 1,
				Gap = -HALF * 0.4,
				At = 0.68,
				Yaw = 225,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = -1,
				Gap = -HALF * 0.4,
				At = 0.8,
				Yaw = 270,
				WalkThrough = true,
			},
			{
				Id = "144047304",
				Size = 10,
				Side = 1,
				Gap = -HALF * 0.4,
				At = 0.92,
				Yaw = 315,
				WalkThrough = true,
			},
		},
		LaneHalfWidth = HALF - 4,
		TreeLaneHalfWidth = HALF / 6,
		RockWallModel = "3108354047",
		RockSink = 0.5, -- studs the lowest rock reaches below the ground
		RockAbove = 0.2, -- studs the lowest rock top stands above the wall top
		FloorModel = "11687402067",
	},
	-- One continuous ice cave tunnel: overlapping copies of Ice Cave Entrance (TunnelModel), entrance toward
	-- the start sign, walls and roof from the zone's start (its sign) to its end; the end copies are trimmed
	-- so nothing reaches further than TunnelOverrun into the gates. Each copy loses the groups that would fill
	-- the walkway (TunnelSkip); TunnelFloor sets the cave's floor level before it goes. The lofts of the two
	-- side walls (TunnelWalls) facing the walkway are moved out flush with the widest one, and the copies are
	-- scaled evenly so that face stands TunnelInset studs in front of the collision walls' inner faces; the
	-- walkway between stays clear up to the roof. Copies overlap on the stretch the walls and the roof
	-- (TunnelRoof) share, so neither has a gap. The ice faces slope back, so the collision walls render
	-- invisible (TunnelHidesWalls) rather than show between them; their collision is unchanged.
	["Crystal Caves"] = {
		TunnelModel = "108938727946471",
		TunnelSkip = { "CaveFloor", "CavernBack", "EntranceIceRubble" }, -- floor, closed back wall and floor rubble
		TunnelFloor = "CaveFloor",
		TunnelWalls = { "LeftGlacierWall", "RightGlacierWall" },
		TunnelRoof = "VaultedRoof",
		TunnelInset = 0, -- studs the ice wall's nearest face stands in front of each collision wall's inner face
		TunnelHidesWalls = true, -- the zone's collision walls render invisible; size, position and collision unchanged
		TunnelOverlap = 0.15, -- at least this fraction of the walls' and roof's shared length overlaps the next copy
		TunnelOverrun = 0.3, -- studs both ends reach into the zone's gates (2 deep), so walls and roof cover the zone end to end
		TunnelClearHeight = 15, -- studs above the floor kept clear across the walkway (running and jumping)
		-- Ice wall (FloorTileModel) tiles over the whole walking floor, modelled face up: its relief squashed to
		-- FloorTileRelief studs on the zone floor, FloorTileWidth across (its jagged edge under the ice walls),
		-- whole tiles end to end in the mesh's own length-to-width ratio. Players walk on the real floor beneath.
		FloorTileModel = "5533397292",
		FloorTileWidth = Config.World.AlleyWidth + 4,
		FloorTileRelief = 0.3,
	},
	-- The Celestial Realm zone (Divine, wall Celestial Wave): all white. Light (wall) 1211457946, a white Neon
	-- block (its PointLight is dropped), covers the whole walking floor (a thin overlay over the real floor, like
	-- SuppliedFloor) and both faces and the top of every chase wall, full height from the ground, LightDepth
	-- (the published 0.59) thick. LightFloorColor / LightWallColor tint the Neon (published 237, 234, 234): checked in
	-- Play under the normal sky, Neon at about 136 or more clips to flat white (the walls lose their edges and the
	-- stars vanish) and 120 turns light grey, so the walls sit at 130 (bright white, not clipped) and the floor a
	-- shade lower (124) so the path's edge shows. World events that tint the screen make it a little darker.
	-- Three Celestial Circles 137388531247424 lie flat on the walkway, spread evenly along the zone, their
	-- underside CircleLift studs over the floor overlay's top (1.075). CircleSize is the published part size
	-- (the drawing in X-Y, Z the thickness); each copy scales evenly to CircleDiameter. All of it is anchored with
	-- collision, touch and query off: collision stays with the unchanged walls and floor. The client spins the
	-- circles and adds the flying stars (Config.ZoneCelestial). Visual only.
	["Celestial Realm"] = {
		LightModel = "1211457946",
		LightDepth = 0.59,
		LightFloorColor = Color3.fromRGB(124, 124, 129),
		LightWallColor = Color3.fromRGB(130, 130, 133),
		CircleModel = "137388531247424",
		CircleSize = Vector3.new(50.067, 50.080, 0.356),
		CircleCount = 3,
		CircleDiameter = 20, -- set by the zone's length, not its width: three circles share 70 studs (each slot 23.3)
		CircleLift = 1,
	},
	-- The Black Hole zone (Cosmic): a swirling black hole lying flat in the middle of the walkway (the middle of the
	-- zone lengthwise, the alley centre across) with a grey, see-through pillar of the same diameter straight up
	-- from it. The model is a 9 x 0.2 x 9 part carrying the swirl as a decal on its top face (a SpawnLocation in
	-- the source, rebuilt as a plain Part for export); the disc is scaled up to BlackHoleDiameter and sits with
	-- its underside BlackHoleBottom studs up, just over the floor (1.04), thin and without collision, so players
	-- walk straight over it. The pillar is built here, not from a model: a Cylinder part PillarHeight tall starting
	-- on the disc's top. Spin, flow and distance gating: Config.ZoneBlackHole (client). Visual only.
	["Black Hole"] = {
		BlackHoleModel = "118326031",
		BlackHoleDiameter = HALF,
		BlackHoleBottom = 1.1,
		PillarHeight = 1500,
		PillarColor = Color3.fromRGB(150, 150, 158),
		PillarTransparency = 0.85,
		PillarMaterial = Enum.Material.Neon,
	},
	-- The Dimensional Rift zone (Eternal, wall Reality Glitch): everything glitches. A dark skin SkinDepth thick on both
	-- faces of every chase wall (full height from the ground) and a cap over its top carries two tiled layers: the pixel
	-- blocks of Glitch Effect 10947935377 (texture 10216168173, the 3-stud tiles on its figures) and the colour-split
	-- streaks of ERROR_GLITCH 13233898728 (its emitter's texture 6214195404). A thin floor overlay over the whole walking
	-- floor carries both layers, fainter. The client (client/GlitchMotion) scrolls the layers. Tints keep the patterns mid-
	-- tone on the dark base, so the large surfaces never read as high-contrast stripes. In the air: Neon slices
	-- (WallSlices along the inner skins, from SliceBottom to SliceTop, standing SliceGap studs proud of the skin;
	-- FloorSlices flat on the floor overlay) and colour-split panels (PanelCount pixel panels facing along the alley,
	-- each with a red and a cyan ghost PanelSplit to either side: invisible parts carrying only the pixel layer in that
	-- colour, so only sparse pixels split apart) high over the outer walkway, between PanelBottom and
	-- PanelTop and within PanelReach of the centre, so the centre and head height stay open. Everything is placed from
	-- Seed, anchored with collision, touch and query off; collision stays with the unchanged walls and floor. The Glitch
	-- Effect figures stay outside the walls (ZoneAssetParts fullModels). Visual only.
	["Dimensional Rift"] = {
		SkinSource = "10947935377",
		SkinDepth = 0.2,
		SkinColor = Color3.fromRGB(24, 16, 40),
		PixelTexture = "rbxassetid://10216168173",
		PixelTile = 6,
		PixelTint = Color3.fromRGB(150, 110, 235),
		PixelTransparency = 0.25,
		StreakSource = "13233898728",
		StreakTexture = "rbxassetid://6214195404",
		StreakTile = 14,
		StreakTint = Color3.fromRGB(200, 170, 255),
		StreakTransparency = 0.4,
		FloorColor = Color3.fromRGB(20, 14, 34),
		FloorTile = 8,
		FloorTint = Color3.fromRGB(120, 90, 200),
		FloorTransparency = 0.45,
		FloorStreakTransparency = 0.55,
		WallSlices = 24,
		FloorSlices = 8,
		SliceBottom = 1.6,
		SliceTop = 13.4,
		SliceGap = { 0.08, 0.6 },
		SliceLength = { 2, 7 },
		SliceHeight = { 0.15, 0.5 },
		FloorSliceWidth = { 3, 9 },
		FloorSliceLength = { 0.3, 1 },
		SliceTransparency = 0.3,
		SliceColors = {
			Color3.fromRGB(40, 220, 255),
			Color3.fromRGB(255, 60, 200),
			Color3.fromRGB(90, 255, 140),
			Color3.fromRGB(255, 210, 60),
			Color3.fromRGB(150, 90, 255),
		},
		PanelCount = 6,
		PanelSize = Vector3.new(4, 1.6, 0.05),
		PanelBottom = 8.8,
		PanelTop = 13.2,
		PanelInner = HALF * 5 / 12,
		PanelReach = HALF - 1.4,
		PanelSplit = 0.25,
		PanelTransparency = 0.6,
		PanelTint = Color3.fromRGB(255, 255, 255),
		GhostTransparency = 0.15,
		GhostColors = { Color3.fromRGB(255, 50, 80), Color3.fromRGB(40, 230, 255) },
		Seed = 43,
	},
	-- The Infinity Realm zone (Transcendent, wall Dimensional Collapse), the last before the INFINITY gate: a black void
	-- inside the Neon Dimension skybox box (Config.ZoneSkybox). Black Fade Wall Big 105836608538550 is seven
	-- stacked black slabs, opaque at one end and fading to see-through at the other (its recipe is in ZoneAssetParts).
	-- The whole stack, scaled evenly to the chase walls' height so it keeps its depth, runs along both faces of each
	-- side's walls from their base on the ground to their top, the opaque slab against the wall and the fade toward the
	-- walkway (or the outside). The opaque slab's look is a flat overlay over the whole walking floor (FloorReflectance;
	-- inside the walkway the skybox box's sides and floor face now cover the fade). Golden Of The Void 11399290832 copies float high over the walkway (Voids): Size is the
	-- largest drawn dimension (its halo), Bottom the lowest drawn point above the ground (over the walls and the chase
	-- camera), At the fraction along the zone. Its parts are FileMesh parts that draw at the mesh's own size x Scale,
	-- whatever the part size, so MeshSizes (measured in Studio with AssetService:CreateMeshPartAsync) give the drawn
	-- size. Its separate Sky part was excluded at export. All anchored with collision, touch and query off; collision
	-- stays with the unchanged walls and floor. Spin: Config.ZoneVoid (client). Visual only.
	["Infinity Realm"] = {
		FadeRecipe = "105836608538550",
		FloorReflectance = 0.25,
		VoidModel = "11399290832",
		MeshSizes = {
			["1185246"] = Vector3.new(0.6963, 0.6967, 0.7),
			["9982590"] = Vector3.new(4.7502, 4.7316, 4.7775),
		},
		Voids = {
			{ Size = 94, Bottom = 26, At = 0.5 },
		},
		-- The zone's six placeholder white Neon blocks outside the walls glare against the sky; they go.
		ReplacesScenery = true,
		LaneHalfWidth = HALF - 4,
	},
}
-- Cloud Kingdom only. One shared pulse drives every lightning surface and the sky bolt.
-- Rates are low, medium, high. Never catch up missed pulses or flash the camera.
Config.ZoneLightning = {
	Theme = "Cloud Kingdom",
	Surface = "8306030089",
	ArcTexture = "rbxassetid://569507523",
	Strike = "16138018021",
	ImpactTexture = "rbxassetid://11492870634",
	GlowTexture = "rbxassetid://243660373",
	Fog = "12833834270",
	FogTexture = "rbxassetid://6956634044",
	FogRates = { 4, 8, 12 },
	SurfaceCounts = { 3, 6, 10 }, -- per face, per pulse
	Intervals = { 1.25, 0.85, 0.6 }, -- minimum seconds, plus up to 0.25 s jitter
	MinInterval = 0.6,
	Height = 68,
	Distance = 140,
}
-- Gold stars (gold star mesh 13600935004) floating above a zone's walkway, made and spun on the client
-- (client/ZoneEffects): still under reduced motion or below graphics level 2, animated only nearby, and
-- never collidable, touchable or queryable. Height is studs above the ground; Spin is degrees per second.
Config.ZoneStars = {
	Theme = "Golden Kingdom",
	Id = "13600935004",
	Count = 20,
	Size = 3,
	HeightMin = 20,
	HeightMax = 28,
	HalfWidth = HALF * 0.75, -- stars stay within this many studs of the alley centre
	Spin = 90,
	Seed = 5,
}
-- Black hole (Config.ZoneDressing["Black Hole"]) motion, made on the client (client/ZoneEffects): the disc turns
-- about the vertical Spin[graphics] degrees per second and a faint stream of motes rises up the pillar at
-- Flow[graphics] per second. Both stop under reduced motion (the disc holds its angle, the motes clear) and
-- only run while the player is within Distance studs. Noninteractive, no pull of any kind.
Config.ZoneBlackHole = {
	Theme = "Black Hole",
	Distance = 220,
	Spin = { 8, 16, 28 },
	Flow = { 2, 6, 12 },
	FlowTexture = "rbxassetid://99851851", -- the soft round flake of Snow Particles (Realistic) 243533538; the smoke puff drew squares
	FlowSource = "243533538",
	FlowSpeed = { 30, 45 },
	FlowLife = 8,
	FlowSize = 1.6,
	FlowTransparency = 0.35,
}
-- Infinity Realm centrepieces (Config.ZoneDressing["Infinity Realm"].Voids) turn slowly about the vertical through
-- their drawn centre, Spin[graphics] degrees per second (still at graphics 1), only while the player is within
-- Distance studs; they hold their angle under reduced motion. Local only.
-- Its gold is light rays: the source's three Rays_Thin emitters (read in Studio: texture 1084961641, 2.5 a second
-- each, life 0.5-3 s, 250 studs on a 104-stud part, i.e. about 2.4 times the orb's part, spinning up to 50 degrees a
-- second, yellow, full light emission, locked to the orb; dropped by the cleaner) are rebuilt as one emitter at each
-- copy's centre: RaySize studs across (inside the halo, above Bottom), RayRates[graphics] a second, fading in over a
-- quarter of their life instead of popping in. Reduced motion keeps RayCalm of the rate and stops the spin.
Config.ZoneVoid = {
	Theme = "Infinity Realm",
	Distance = 320,
	Spin = { 0, 3, 5 },
	RaySource = "11399290832",
	RayTexture = "rbxassetid://1084961641",
	RaySize = 56,
	RayRates = { 2, 4, 7.5 },
	RayLife = { 0.5, 3 },
	RaySpin = 50,
	RayColor = Color3.fromRGB(255, 220, 60),
	RayCalm = 0.5,
}
-- The Infinity Realm's sky as a box (server: ZoneAssetParts; client: client/ZoneSkybox). Neon Dimension Skybox
-- 122988610792524 (Liquse) is one Sky with these six faces (read in Studio; the converter drops Sky objects, so only the
-- ids are kept here). The real sky is never touched: the faces are shrunk into a box around the zone's walkway instead.
-- Left and Right line the two walls (flush with the inner end of the Black Fade Wall stacks), Up is the ceiling
-- CeilingAbove studs over the wall top, Dn the floor FloorLift studs above the zone's floor, and Ft / Bk are the two
-- ends (Ft ahead, at the zone's far end; Bk behind, at its start). The ends stay open: Ft and Bk show only above a
-- DoorHeight-stud opening the full width of the walkway, as if the doorway were cut out of the face. Each face is a
-- Thickness-stud anchored black part with an unlit SurfaceGui (LightInfluence 0) on its inward side, drawn at
-- PixelsPerStud, the image tiled in squares TileSize studs across so it isn't stretched; the sides stand Inset studs in
-- front of the fade stacks' inner ends. The floor face's top stays under the distance marker strips (1.1), so
-- they still show. Glow[graphics] is the SurfaceGui Brightness, set on the client. Collision, touch and query are off,
-- so players, spits and the camera pass through. A SurfaceGui draws only on its front, so from behind a face is a black
-- panel: the client hides a face locally while the camera is behind it (Margin studs of slack before it counts as back
-- inside). Above the ceiling, the ceiling fades out over FadeTime seconds (at once under reduced motion or graphics 1)
-- and back in when the camera comes down; a side (camera between it and its chase wall) or an end (camera outside the
-- zone) switches at once. Local only.
Config.ZoneSkybox = {
	Theme = "Infinity Realm",
	Source = "122988610792524",
	Up = "rbxassetid://136071993579760",
	Dn = "rbxassetid://71338459040195",
	Ft = "rbxassetid://100399867879564",
	Bk = "rbxassetid://95326668766504",
	Lf = "rbxassetid://80800073451994",
	Rt = "rbxassetid://114788781015895",
	CeilingAbove = 2,
	FloorLift = 0.05,
	DoorHeight = 12,
	Thickness = 0.05,
	Inset = 0.01,
	PixelsPerStud = 20,
	TileSize = 15,
	Glow = { 1, 1.5, 2 },
	Margin = 1,
	FadeTime = 0.3,
}
-- Celestial Realm motion, made on the client (client/ZoneEffects). The circles (Config.ZoneDressing["Celestial
-- Realm"]) turn about the vertical at CircleSpin degrees per second, neighbours in opposite directions.
-- Flying stars recreated from Celestial Body 10208390271, read in Studio: its 4 star carriers (invisible, on
-- motor constraints at 1.2 and 2.4 rad/s) each carry a glow (texture 10195338040, rate 25, life 0.25 s, speed 0,
-- size 0 -> 1.69, transparency 1 -> 0.51 -> 1, white) and a sparkle trail (same texture, rate 5, life 1 s,
-- speed 2, size 0.37 -> 0, spread 360, rotation and spin 0-360). Its halo ring (7142136429) sits under the
-- wearer's feet and is not used. Here each star is a small Neon ball with those two emitters (sizes x Scale,
-- trail speed TrailSpeed), tinted Color and unlit (white stars vanish against the white walls), flying a closed
-- oval over the walkway: across within Lane x HalfWidth of the centre (Lane at most 1), along within EndMargin of
-- the zone's ends, up and down between Bottom and Top (ball centres) at BobRate, moved UpdateHz times a second. With the
-- emitters' reach (Scale x 1.69 / 2 for the glow, TrailSpeed x 1 s + the sparkle's radius for the trail)
-- everything stays above HeadHeight and below WallTop. Counts and rates per graphics level 1, 2, 3; live
-- particles at most Counts x (CoreRates x 0.25 + TrailRates x 1): 12 / 60 / 135. Reduced motion: the stars hold
-- still, emitters off and cleared, circles stop. Beyond Distance studs everything pauses. Noninteractive.
Config.ZoneCelestial = {
	Theme = "Celestial Realm",
	Distance = 220,
	CircleSpin = 6,
	Source = "10208390271",
	Texture = "rbxassetid://10195338040",
	Counts = { 4, 8, 12 },
	CoreRates = { 12, 18, 25 },
	TrailRates = { 0, 3, 5 },
	Scale = 1.5,
	TrailSpeed = 1,
	BallSize = 0.5,
	BallColor = Color3.fromRGB(120, 150, 255),
	Color = Color3.fromRGB(110, 140, 255),
	HeadHeight = 7,
	WallTop = 14,
	Bottom = 8.5,
	Top = 11.5,
	HalfWidth = HALF * 2 / 3,
	EndMargin = 4,
	Speed = { 6, 10 }, -- studs per second along the oval
	Lane = { 0.4, 1 }, -- share of HalfWidth each star's oval reaches across
	BobRate = { 0.3, 0.6 }, -- radians per second of each star's rise and fall
	UpdateHz = 30, -- how often the stars and circles are moved
	Seed = 9,
}
-- Dimensional Rift glitch motion and particles, made on the client. client/GlitchMotion scrolls the skins' and floor's
-- layers (studs per second), jitters the slices (each jumps at most JitterAlong / JitterAcross / JitterUp from its
-- base every SliceEvery seconds, staying inside the bounds the server placed it in) and the panels' colour-split
-- ghosts (within PanelSplit), and blinks a share of the slices (BlinkShare of the events, off for BlinkOff seconds).
-- Photosensitivity: a slice coming back and a pixel burst are the only sudden bright changes, and together they are
-- held to FlashCap per rolling second across the zone (GlitchMotion.tryFlash; slices may only fill FlashCap -
-- BurstReserve of it, and a refused burst asks again next frame); nothing is white or full-screen, the
-- streaks fade in and out over at least a tenth of a second, and the big surfaces only scroll, never flash.
-- client/ZoneEffects recreates the emitters: Streaks from ERROR_GLITCH 13233898728 (read in Studio: one box emitter,
-- texture 6214195404, rate 1000, life 0.05 s, speed 5, size 1, squash 0 -> -3, white, FacingCameraWorldUp), slowed to
-- StreakRates with StreakLife and a fade (camera-facing with world up, so the squash only widens a streak: it
-- reaches StreakSize / 2 up and down and StreakSize x (1 + |StreakSquash|) / 2 sideways); Noise along both inner skins from Glitch Effect 10947935377's 36 emitters
-- (texture 10216044269, rate 5-13.8, life 0.2-0.3 s, speed 0, size 2); Pixels from Glitch Particles 13435646872
-- (nine box emitters on a 6.5-stud invisible part, square texture 5352896021, rate 1000 each, life 0.2 s, speed 100,
-- spread 180, size 0.2 (drawn at PixelSize here), one colour each: cyan, orange, yellow, white, red, pink, green, blue, black), fired as bursts
-- of BurstSize[graphics] (two colours each; white and black dropped) BurstRates[graphics] times a second, with drag so
-- they stay within 2 studs of where they burst. Per graphics level 1, 2, 3: SliceShown / FloorSliceShown /
-- PanelShown of the server's parts show, and the rates scale. Peak live particles (ZoneEffects.glitchPeak), counted
-- conservatively: each continuous emitter at most ceil(rate x longest life) + 1 alive (one more for emission timing),
-- and bursts at least 1 / BurstRates apart (the client's timer only adds real time), so at most
-- floor(PixelLife[2] x BurstRates) + 1 bursts overlap, each BurstSize pixels at once: 18 / 31 / 65. A burst the
-- flash cap refuses never fires, so the live count only falls short of it.
-- Reduced motion: no scrolling, jitter, blinking or particles; every shown slice and ghost holds its base place (a
-- calm, static glitch look). Beyond Distance studs everything pauses. Noninteractive.
Config.ZoneGlitch = {
	Theme = "Dimensional Rift",
	Distance = 220,
	UpdateHz = 15,
	FlashCap = 3,
	BurstReserve = 1, -- slots of FlashCap a blinking slice may never take, so the bursts are not starved
	PixelScroll = 1.2,
	StreakScroll = 2.5,
	FloorScroll = 0.8,
	SliceShown = { 8, 16, 24 },
	FloorSliceShown = { 2, 5, 8 },
	PanelShown = { 2, 4, 6 },
	SliceEvery = { 0.4, 1.4 },
	JitterAlong = 1.5,
	JitterUp = 0.3,
	FloorJitter = 3, -- floor strips across the walkway
	FloorJitterAlong = 0.5, -- floor strips along it
	BlinkShare = 0.3,
	BlinkOff = { 0.08, 0.2 },
	BlinkRetry = 0.25, -- seconds before a blinked slice asks the flash limiter again
	GhostEvery = { 0.3, 0.9 },
	GhostShift = { 0.3, 1 }, -- share of PanelSplit a ghost moves to its own side of the panel
	StreakSource = "13233898728",
	StreakTexture = "rbxassetid://6214195404",
	StreakRates = { 10, 20, 40 },
	StreakLife = { 0.4, 0.8 },
	StreakSize = 4,
	StreakSquash = -1,
	StreakColor = Color3.fromRGB(235, 220, 255),
	StreakTransparency = { { 0, 1 }, { 0.25, 0.35 }, { 0.75, 0.35 }, { 1, 1 } }, -- fades over a quarter of the life each way
	StreakLightEmission = 0.3,
	StreakBottom = 3.2,
	StreakTop = 11.8,
	StreakHalfWidth = HALF * 0.625,
	NoiseSource = "10947935377",
	NoiseTexture = "rbxassetid://10216044269",
	NoiseRates = { 2, 4, 6 },
	NoiseLife = { 0.3, 0.5 },
	NoiseSize = 2,
	NoiseX = HALF - 1.6,
	NoiseDepth = 0.4, -- the boxes' thickness across the alley
	NoiseColor = Color3.fromRGB(220, 200, 255),
	NoiseTransparency = { { 0, 1 }, { 0.2, 0.3 }, { 0.8, 0.3 }, { 1, 1 } },
	NoiseLightEmission = 0.2,
	PixelSource = "13435646872",
	PixelTexture = "rbxassetid://5352896021",
	PixelColors = {
		Color3.fromRGB(0, 255, 255),
		Color3.fromRGB(255, 100, 0),
		Color3.fromRGB(255, 255, 0),
		Color3.fromRGB(255, 0, 0),
		Color3.fromRGB(255, 0, 255),
		Color3.fromRGB(0, 255, 0),
		Color3.fromRGB(0, 0, 255),
	},
	BurstRates = { 1, 1.5, 2 },
	BurstSize = { 5, 8, 12 },
	PixelLife = { 0.35, 0.6 },
	PixelSpeed = { 6, 10 },
	PixelDrag = 8,
	PixelSize = 0.4,
	PixelTransparency = { { 0, 0.1 }, { 0.7, 0.1 }, { 1, 1 } },
	PixelLightEmission = 0.4,
	BurstBottom = 3.5,
	BurstTop = 11.5,
	BurstHalfWidth = HALF * 2 / 3,
	Seed = 43,
}
-- Zone-only snow recreated from Snow Particles (Realistic) 243533538 (client/ZoneEffects). One box over the
-- zone; flakes spread only across the alley (SpreadAcross) and never along it, and nothing accelerates
-- them, so a flake keeps the Z it spawned at and cannot drift into the next zone.
Config.ZoneSnow = {
	Theme = "Frozen Wasteland",
	Source = "243533538",
	Texture = "rbxassetid://99851851",
	Rates = { 12, 24, 48 }, -- per graphics level 1, 2, 3 (tripled at agent_reco's request); off with reduced motion
	Width = 64,
	Height = 30,
	SpeedMin = 2, -- source 30: slowed so the flakes drift instead of falling 150-300 studs
	SpeedMax = 4,
	LifeMin = 5,
	LifeMax = 10,
	SpreadAcross = 50, -- source spread, kept across the alley only
	SizeStart = 0.33,
	SizeMid = 0.4,
	LightEmission = 0.5,
}
-- Zone-only fire over Lava Canyon (client/ZoneEffects), rebuilt from three Creator Store fire assets whose
-- emitters the converter drops; the source settings were read in Studio (docs/ZONE-ASSET-AUDIT.md).
-- Rates are per box at graphics level 1, 2, 3; reduced motion turns every emitter off and clears it. Boxes
-- are unrotated and emit up: Columns boxes stand over each side's chase walls (that many per side), the
-- rest is one box over the walkway kept Inset studs from both zone ends (0: the box spans the zone exactly).
-- Nothing spreads or accelerates along the alley (SpreadAngle.X is world Z here), so particles keep the Z
-- they spawned at, inside the zone; only a sprite's own edge (at most half its size) passes the end. Life, Speed,
-- Rotation and RotSpeed are {min, max}; Size, Transparency and Color are {time, value} keypoints. Purely
-- visual: no damage, touch or collision.
Config.ZoneFire = {
	Theme = "Lava Canyon",
	Emitters = {
		-- fire 10383034781 "Particles": tall columns rising from above the walls into the sky.
		{
			Name = "SkyFire",
			Source = "10383034781",
			Texture = "rbxassetid://1038411245",
			Rates = { 3, 7, 12 },
			Columns = 3,
			Width = 3,
			Height = 1,
			Bottom = 18,
			Distance = 320, -- the columns show from farther away than the walkway effects
			Life = { 4, 5 }, -- source 0-1 s at 5-7 studs/s: lengthened and sped up to climb ~200 studs
			Speed = { 36, 44 },
			SpreadAcross = 8, -- source 20 both ways; across the alley only
			Rise = 0, -- source Acceleration (0, 0, 2) pushed along the alley
			Drag = 0, -- source -0.1
			Size = { { 0, 6.76 }, { 0.13, 8.76 }, { 0.18, 7 }, { 0.23, 5.48 }, { 0.27, 10.24 }, { 0.39, 8.24 }, { 0.58, 3 }, { 0.74, 7 }, { 0.9, 1.76 }, { 1, 0.48 } }, -- source x4
			Transparency = { { 0, 0 }, { 0.13, 0.54 }, { 0.32, 0.74 }, { 0.39, 0 }, { 0.47, 0.73 }, { 0.52, 0.46 }, { 0.62, 0.64 }, { 0.64, 0 }, { 0.74, 0.52 }, { 1, 0 } },
			Color = { { 0, Color3.fromRGB(161, 94, 0) }, { 1, Color3.fromRGB(63, 0, 0) } },
			LightEmission = 0.86,
			LightInfluence = 0,
			Rotation = { 4, 12 },
			RotSpeed = { 5, 13 },
			Orientation = "FacingCamera",
		},
		-- fire 10383034781 "Smoke": a grey plume climbing with each column.
		{
			Name = "SkySmoke",
			Source = "10383034781",
			Texture = "rbxassetid://624634365",
			Rates = { 0, 2, 4 },
			Columns = 3,
			Width = 3,
			Height = 1,
			Bottom = 18,
			Distance = 320,
			Life = { 5, 5 },
			Speed = { 36, 44 }, -- source 5: matched to the flames so the plume rises with them
			SpreadAcross = 10,
			Rise = 0,
			Drag = 0,
			Size = { { 0, 4 }, { 1, 12 } }, -- source 1-3, x4
			Transparency = { { 0, 0.4 }, { 0.16, 0.8 }, { 1, 1 } }, -- source 0, 0.75, 1: lighter
			Color = { { 0, Color3.fromRGB(111, 111, 111) }, { 1, Color3.fromRGB(111, 111, 111) } },
			LightEmission = 0,
			LightInfluence = 1,
			Rotation = { 0, 0 },
			RotSpeed = { -30, 30 },
			Orientation = "FacingCamera",
		},
		-- Realistic Fire 8615444063 "Fire": a dense layer high above the walkway, over players and the camera.
		{
			Name = "OverFire",
			Source = "8615444063",
			Texture = "rbxassetid://248625108",
			Rates = { 15, 40, 80 },
			Width = Config.World.AlleyWidth - 4,
			Height = 3,
			Bottom = 26,
			Inset = 3,
			Distance = 180,
			Life = { 1, 2.5 }, -- source 0-3
			Speed = { 3, 5 },
			SpreadAcross = 28,
			Rise = 6, -- source Acceleration (8, 6, 6): the sideways parts dropped
			Drag = 0,
			Size = { { 0, 4.97 }, { 0.12, 4.22 }, { 0.18, 4.04 }, { 0.27, 3.84 }, { 0.43, 3.47 }, { 0.58, 3.29 }, { 0.74, 2.63 }, { 0.9, 0.66 }, { 1, 0.18 } }, -- source x1.5
			Transparency = { { 0, 0 }, { 0.13, 0.54 }, { 0.32, 0.74 }, { 0.39, 0 }, { 0.47, 0.73 }, { 0.52, 0.46 }, { 0.62, 0.64 }, { 0.64, 0 }, { 0.74, 0.52 }, { 1, 0 } },
			Color = { { 0, Color3.fromRGB(255, 85, 0) }, { 1, Color3.fromRGB(93, 0, 0) } },
			LightEmission = 0.86,
			LightInfluence = 0,
			Rotation = { 4, 9 },
			RotSpeed = { 5, 9 },
			Orientation = "FacingCamera",
		},
		-- fire effect 6888930318 "ParticleEmitter": faint flames over the whole walking floor.
		{
			Name = "FloorFire",
			Source = "6888930318",
			Texture = "rbxassetid://2683896539",
			Rates = { 30, 60, 120 }, -- source 999 on an 8 x 8 plate
			Width = Config.World.AlleyWidth,
			Height = 0.5,
			Bottom = 1.1,
			Inset = 0, -- the whole walking floor, end to end
			Distance = 180,
			Life = { 0.5, 0.8 }, -- source 0.5
			Speed = { 0, 1 },
			SpreadAcross = 180,
			Rise = 50,
			Drag = 10,
			Size = { { 0, 1.7 }, { 1, 5 } }, -- source 1-3
			Transparency = { { 0, 1 }, { 0.2, 0.85 }, { 1, 1 } }, -- source 1, 0.5, 1: low opacity
			Color = { { 0, Color3.fromRGB(255, 255, 255) }, { 0.25, Color3.fromRGB(255, 170, 127) }, { 1, Color3.fromRGB(255, 85, 0) } },
			LightEmission = 1,
			LightInfluence = 1,
			Rotation = { 0, 360 },
			RotSpeed = { -90, 90 },
			Orientation = "VelocityParallel",
		},
		-- fire effect 6888930318 "ParticleEmitter3": embers rising from the floor flames.
		{
			Name = "FloorEmbers",
			Source = "6888930318",
			Texture = "rbxassetid://1233990104",
			Rates = { 0, 10, 20 }, -- source 200
			Width = Config.World.AlleyWidth,
			Height = 0.5,
			Bottom = 1.1,
			Inset = 0, -- the whole walking floor, end to end
			Distance = 180,
			Life = { 1, 2 },
			Speed = { -10, 10 },
			SpreadAcross = 180,
			Rise = 10,
			Drag = 1.5,
			Size = { { 0, 0 }, { 0.25, 1 }, { 1, 0 } },
			Transparency = { { 0, 1 }, { 0.5, 0.5 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(255, 170, 127) }, { 0.25, Color3.fromRGB(255, 85, 0) }, { 1, Color3.fromRGB(255, 0, 0) } },
			LightEmission = 1,
			LightInfluence = 1,
			Rotation = { 0, 360 },
			RotSpeed = { -360, 360 },
			Orientation = "FacingCameraWorldUp",
		},
	},
}
-- Grassland's tiki torch flames (client/ZoneEffects), rebuilt from Tiki Torch 660798597, whose two emitters and
-- PointLight the converter drops; the source settings were read in Studio (docs/ZONE-ASSET-AUDIT.md). One small
-- box sits on each torch's bowl (the server marks it with the FlameAt attribute). Rates are per torch at
-- graphics level 1, 2, 3; with reduced motion an emitter with a Calm fraction keeps that share of its rate and
-- stops spinning, and one without (the smoke) turns off. Lights: a PointLight on every LightEvery[graphics]-th
-- torch per side (0: none), shadows off, so at most 6 lights for the 18 torches. Purely visual.
Config.ZoneTorchFire = {
	Theme = "Grassland",
	Source = "660798597",
	Distance = 160,
	LightEvery = { 0, 4, 3 }, -- graphics 1: none; 2: torches 2 and 6 per side (4 lights); 3: 2, 5 and 8 (6 lights)
	LightRange = 7, -- source 7
	LightBrightness = 2, -- source 5, softened for daylight on the vine walls
	LightColor = Color3.fromRGB(255, 183, 0), -- source
	Emitters = {
		-- "ParticleEmitter": the flame.
		{
			Name = "Flame",
			Texture = "rbxassetid://290556384",
			Rates = { 12, 24, 35 }, -- source 50, lowered for 18 torches
			Calm = 0.4,
			Life = { 0.5, 1 },
			Speed = { 3, 3 },
			Size = { { 0, 0.25 }, { 0.1, 0.31 }, { 1, 0 } },
			Transparency = { { 0, 0 }, { 1, 0 } },
			Color = { { 0, Color3.fromRGB(255, 170, 0) }, { 1, Color3.fromRGB(255, 0, 0) } },
			LightEmission = 0.5,
			Rotation = { 0, 0 },
			RotSpeed = { 500, 500 },
		},
		-- "smoke": a thin grey wisp above the flame.
		{
			Name = "Smoke",
			Texture = "rbxassetid://290911066",
			Rates = { 0, 3, 6 }, -- source 14
			Life = { 3, 3 },
			Speed = { 3, 3 },
			Size = { { 0, 0.25 }, { 0.1, 0.31 }, { 1, 0 } },
			Transparency = { { 0, 0.7 }, { 1, 0.7 } },
			Color = { { 0, Color3.fromRGB(0, 0, 0) }, { 1, Color3.fromRGB(80, 80, 80) } },
			LightEmission = 0.3,
			Rotation = { 20, 20 },
			RotSpeed = { 50, 50 },
		},
	},
}
-- A spit whose arc crosses the Crystal Caves tunnel roof blows a hole there (server/TunnelBreach decides and
-- hides the roof pieces; client/TunnelBreachFx plays the burst). Purely visual: spits never touch the cave
-- (their flight is computed, and every cave part is CanCollide/CanQuery/CanTouch off). Roof pieces whose
-- bounds come within HoleRadius of the crossing point hide, and show again after HealSeconds; at most
-- MaxHoles are open at once (a new hole heals the oldest early). The burst recreates Explosion 10248927232
-- with our own emitters: Counts per graphics level 1, 2, 3; Reduced is the count with reduced motion (no
-- fire, no shockwave, no light: a quiet puff of ice dust and falling chunks). Each emitter bursts once.
Config.TunnelBreach = {
	Theme = "Crystal Caves",
	Source = "10248927232",
	HoleRadius = 9,
	HealSeconds = 12,
	MaxHoles = 4,
	Step = 0.5, -- studs between the samples along a spit's arc
	Distance = 800, -- clients farther than this from the burst skip it
	Light = {
		Brightness = 10,
		Range = 60,
		Color = Color3.fromRGB(255, 183, 38),
		Seconds = 0.35,
	},
	Emitters = {
		-- Explosion "Blast": the fireball (source speed 100, so the fireball would spread about 40 studs).
		{
			Name = "Blast",
			Texture = "rbxassetid://275750829",
			Counts = { 6, 12, 20 },
			Reduced = 0,
			Direction = "Top",
			Life = { 0.6, 0.8 },
			Speed = { 30, 40 },
			Spread = { 50, 50 },
			Rise = -2,
			Drag = 2,
			Size = { { 0, 4.94 }, { 0.57, 6.38 }, { 1, 4.56 } },
			Transparency = { { 0, 0 }, { 0.8, 0.5 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(255, 195, 55) }, { 1, Color3.fromRGB(255, 195, 55) } },
			LightEmission = 1,
			LightInfluence = 0,
			RotSpeed = { 0, 0 },
		},
		-- Explosion "ShockwaveBlast": a fast orange ring.
		{
			Name = "ShockwaveBlast",
			Texture = "rbxassetid://275750829",
			Counts = { 0, 6, 10 },
			Reduced = 0,
			Direction = "Left",
			Life = { 0.25, 0.25 },
			Speed = { 80, 80 },
			Spread = { 0, 200 },
			Rise = -1,
			Drag = 1,
			Size = { { 0, 6.62 }, { 1, 2.5 } },
			Transparency = { { 0, 0 }, { 0.8, 0.5 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(235, 140, 56) }, { 1, Color3.fromRGB(235, 140, 56) } },
			LightEmission = 1,
			LightInfluence = 0,
			RotSpeed = { 0, 0 },
		},
		-- Explosion "Shockwave": the source's dark grey ring, as pale ice dust.
		{
			Name = "Shockwave",
			Texture = "rbxassetid://688705835",
			Counts = { 0, 4, 8 },
			Reduced = 0,
			Direction = "Left",
			Life = { 0.5, 0.5 },
			Speed = { 80, 80 },
			Spread = { 0, 200 },
			Rise = -1,
			Drag = 3,
			Size = { { 0, 10 }, { 1, 10 } },
			Transparency = { { 0, 0.2 }, { 0.8, 0.6 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(215, 232, 245) }, { 1, Color3.fromRGB(215, 232, 245) } },
			LightEmission = 0,
			LightInfluence = 1,
			RotSpeed = { 0, 0 },
		},
		-- Explosion "Smoke": the source's dark smoke, as a pale puff of ice dust (dark smoke would darken the cave).
		{
			Name = "Smoke",
			Texture = "rbxassetid://688705835",
			Counts = { 3, 6, 10 },
			Reduced = 5,
			Direction = "Top",
			Life = { 1, 2 },
			Speed = { 15, 25 },
			Spread = { 50, 50 },
			Rise = 0,
			Drag = 2,
			Size = { { 0, 4.94 }, { 0.57, 6.38 }, { 1, 4.56 } },
			Transparency = { { 0, 0.2 }, { 0.8, 0.6 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(215, 232, 245) }, { 1, Color3.fromRGB(215, 232, 245) } },
			LightEmission = 0,
			LightInfluence = 1,
			RotSpeed = { 0, 0 },
		},
		-- Explosion "Shrapnel": spinning debris, tinted as ice chunks, thrown out and falling back into the tunnel.
		{
			Name = "Shrapnel",
			Texture = "rbxassetid://7250560778",
			Counts = { 6, 14, 24 },
			Reduced = 6,
			Direction = "Top",
			Life = { 1.2, 1.6 },
			Speed = { 20, 35 },
			Spread = { 180, 180 },
			Rise = -50,
			Drag = 0.5,
			Size = { { 0, 1.5 }, { 1, 1.5 } },
			Transparency = { { 0, 0 }, { 0.58, 0.41 }, { 1, 1 } },
			Color = { { 0, Color3.fromRGB(190, 230, 255) }, { 1, Color3.fromRGB(190, 230, 255) } },
			LightEmission = 0,
			LightInfluence = 1,
			RotSpeed = { 300, 1000 },
		},
	},
}

-- Interface sounds (built-in rbxasset sounds until the art pass); they play through the Effects volume.
Config.Audio = {
	Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5, Pitch = 1 },
	Open = { Id = "rbxasset://sounds/switch.wav", Volume = 0.5, Pitch = 1.1 },
	Close = { Id = "rbxasset://sounds/switch.wav", Volume = 0.4, Pitch = 0.85 },
	Purchase = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = 1.4 },
	Rebirth = { Id = "rbxasset://sounds/victory.wav", Volume = 0.7, Pitch = 1 },
	Fusion = { Id = "rbxasset://sounds/snap.mp3", Volume = 0.7, Pitch = 0.8 },
	Mutation = { Id = "rbxasset://sounds/action_jump.mp3", Volume = 0.7, Pitch = 1.6 },
	Denied = { Id = "rbxasset://sounds/uuhhh.mp3", Volume = 0.4, Pitch = 1.2 },
}
-- Exclusive creatures: granted once, never rolled from a zone (WorldData.exclusive, not the roster).
Config.Exclusive = {
	{ Name = "Rebirth Rooster", Rarity = "Legendary", Rebirths = 1, Prestige = 0 },
	{ Name = "Phoenix Pancake", Rarity = "Godly", Rebirths = 3, Prestige = 0 },
	{ Name = "Cosmic Cheddar", Rarity = "Cosmic", Rebirths = 6, Prestige = 0 },
	{ Name = "Ascended Avocado", Rarity = "Transcendent", Rebirths = 0, Prestige = 1 },
	{ Name = "Calendar Cupcake", Rarity = "Mythic", Rebirths = 9999, Prestige = 0 }, -- granted only by the event calendar (day 21); no rebirth count reaches 9999
}

-- Interface (07). Layout is computed in "design pixels" (a 1280x720 canvas scaled to the viewport);
-- shared/UiLayout is the one place that turns these into rectangles, tests/node/uimirror.js mirrors it.
Config.Ui = {
	DesignWidth = 1280,
	DesignHeight = 720,
	ScaleMin = 0.6,
	ScaleMax = 1.25,
	PhoneBoost = 1.15, -- phones are viewed close up: scale the canvas up a little
	PhoneShortSide = 500, -- touch devices with a shorter side (px) than this are phones, the rest tablets
	TouchMinPixels = 44, -- smallest button side after scaling (touch target)
	TextMinPixels = 12, -- smallest label text after scaling (readable on phones)
	MarginDesktop = 12,
	MarginTouch = 16,
	MarginConsole = 48, -- TV safe area
	RailButton = 56, -- design px; grows on small screens so it stays >= TouchMinPixels after scaling
	RailGap = 8,
	StatsWidth = 300,
	StatsHeight = 112,
	StatsCompactHeight = 36, -- touch devices: a one-line strip at the top instead of a bottom-left panel
	BannerHeight = 56,
	BannerMaxWidth = 480,
	BottomReserve = 150, -- kept free at the bottom: charge meter, hotbar, touch thumbstick and jump button
	CenterReserve = 360, -- width kept free at the bottom centre for the charge meter and hotbar
	ChatReserveTop = 190, -- kept free at the top-left of keyboard devices (chat window)
	LeaderboardReserve = 300, -- kept free at the top-right of keyboard devices (player list)
	IndexCellWidth = 140, -- Index cells are wide enough for the longest creature name at the readable minimum
	IndexCellHeight = 150,
	HeaderMinHeight = 52, -- menu header (title + close button); grows with the scaled close button
	PanelMaxWidth = 560,
	PanelMaxHeight = 640,
	NoticeSeconds = 4,
}

-- First-run guide (07): the steps are TutorialLogic.steps; arrows are drawn by client/TutorialClient.
Config.Tutorial = {
	ArrowBobHeight = 2.5,
	MarchRate = 2, -- chevrons travel this many spacings per second
	HighlightRate = 4, -- lit chevron steps per second
	BobRate = 4, -- radians per second of the marker bob
	ArrowSpacing = 9, -- studs between the chevrons that lead the way
	ArrowCount = 6,
	ArrowHeight = 0.4,
	StepRateCount = 6,
	StepRateWindow = 5,
	AdvancePollSeconds = 0.5, -- how often the guide checks whether to ask for the next stage (<= StepRetrySeconds)
	PadPollSeconds = 0.2, -- how often it checks whether you stand on the launch pad
	StepRetrySeconds = 2, -- a stage request without an answer is repeated after this long
}

-- Player settings (07): defaults and limits; SettingsLogic validates every write.
Config.Settings = {
	MusicDefault = 0.6,
	EffectsDefault = 0.8,
	GraphicsDefault = 3,
	GraphicsMin = 1,
	GraphicsMax = 3,
	WriteRateCount = 12,
	WriteRateWindow = 2,
}

-- Social (09). Trades need two opt-ins, two approvals on the same revision and a final countdown; a
-- transfer is written as a recovery record on both profiles before anything moves (SocialLogic).
-- Every Boards entry is ranked by SocialMath.boardScore(Stat); keep one `Key = value,` per line.
Config.Social = {
	SocialRateCount = 14, -- requests per player ...
	SocialRateWindow = 3, -- ... per this many seconds
	InviteSeconds = 30, -- an invitation is answered within this long
	TradeIdleSeconds = 180, -- an open trade nobody touches closes
	TradeCountdownSeconds = 5, -- both approved: the last chance to cancel
	MaxOffer = 5, -- creatures one side can put in a trade
	TransferTimeoutSeconds = 300, -- a recovery record older than this may be rolled back when the partner never committed
	MailboxMax = 50,
	GiftCooldownSeconds = 8,
	TradeLogMax = 40, -- finished trades kept for display
	DoneKeepSeconds = 7776000, -- applied transaction ids are kept this long (90 days): a partner still holding a prepared record needs them as proof; nothing else evicts them
	VisitCooldownSeconds = 20,
	VisitStandoff = 18, -- studs in front of the visited base the visitor arrives
	FriendsLuckPerFriend = 0.01, -- extra chance of a one-rarity jackpot per friend in the server
	FriendsLuckCap = 0.05,
	AlertServerRarity = "Legendary", -- finds at or above this are announced to the server
	AlertGlobalRarity = "Divine", -- ... and at or above this to every server (MessagingService)
	AnnounceSeconds = 6,
	AnnounceMax = 20, -- lines the alert list remembers
	GlobalTopic = "SpitRareFinds",
	SessionPollSeconds = 0.5, -- how often open trades are ticked (countdown, expiry, commit)
	SweepSeconds = 15, -- how often transfers are reconciled and achievements checked
	BoardTop = 100, -- ASK-54: a real top 100 (one GetSortedAsync page of 100 per board per refresh)
	BoardRefreshSeconds = 60,
	HeadlineBoards = 4, -- the first this many Boards lead the panel and rotate on the Rankings board in the plaza
	BoardDisplaySeconds = 12, -- the plaza Rankings board shows each headline board this long
	BoardStoreName = "SpitBrainrotBoards",
	BoardScoreMax = 9007199254740991, -- OrderedDataStore values are integers
	-- Headline boards first (ASK-54): the achievements players compete on. Power and Speed are inputs, so they follow.
	Boards = {
		{ Id = "spit", Name = "Longest spit", Stat = "longestSpit" },
		{ Id = "rebirths", Name = "Rebirths", Stat = "rebirths" },
		{ Id = "money", Name = "Lifetime money", Stat = "lifetimeMoney" },
		{ Id = "income", Name = "Income / s", Stat = "income" },
		{ Id = "power", Name = "Power", Stat = "power" },
		{ Id = "speed", Name = "Speed", Stat = "speed" },
		{ Id = "discoveries", Name = "Discoveries", Stat = "discoveries" },
		{ Id = "escapes", Name = "Escapes", Stat = "escapes" },
		{ Id = "streak", Name = "Win streak", Stat = "bestStreak" },
	},
	-- The player list (leaderstats, ASK-54): these stats show beside every name in the server.
	Leaderstats = {
		{ Label = "Longest Spit", Stat = "longestSpit" },
		{ Label = "Rebirths", Stat = "rebirths" },
	},
}

-- The plaza Rankings board (ASK-54): a SurfaceGui panel behind the Rankings station, facing the fountain. The server
-- writes the current headline board's top 100; each client scrolls it slowly while it is in view (not under
-- reduced motion). Studs and pixels; one row per rank.
Config.RankingsBoard = {
	RankBoardRadius = 56, -- studs from the plaza centre (the stations stand at 46, the plaza edge is 60)
	RankBoardWidth = 16,
	RankBoardHeight = 20,
	RankBoardLift = 10, -- the panel stands on two posts this high, above the station's floating RANKINGS label
	RankBoardPixelsPerStud = 50,
	RankBoardTitlePx = 130,
	RankBoardRowPx = 46,
	RankBoardScrollPx = 40, -- minimum pixels per second, faster for long lists to finish before rotation
	RankBoardPauseSeconds = 2.5, -- held at the top before scrolling and at the bottom before starting over
	RankBoardViewDistance = 90, -- only a camera this close scrolls it
}

-- Achievements unlock once from a records stat reaching Goal; Reward is cash, Title (optional) becomes selectable.
Config.Achievements = {
	{ Id = "first_escape", Name = "First Escape", Stat = "escapes", Goal = 1, Reward = 250 },
	{ Id = "ten_escapes", Name = "Wall Dodger", Stat = "escapes", Goal = 10, Reward = 2500, Title = "Escape Artist" },
	{ Id = "hundred_escapes", Name = "Unstoppable", Stat = "escapes", Goal = 100, Reward = 50000, Title = "Unstoppable" },
	{ Id = "streak_5", Name = "On a Roll", Stat = "bestStreak", Goal = 5, Reward = 5000 },
	{ Id = "streak_20", Name = "Untouchable", Stat = "bestStreak", Goal = 20, Reward = 100000, Title = "Untouchable" },
	{ Id = "found_10", Name = "Collector", Stat = "discoveries", Goal = 10, Reward = 2000 },
	{ Id = "found_50", Name = "Curator", Stat = "discoveries", Goal = 50, Reward = 75000, Title = "Curator" },
	{ Id = "spit_1000", Name = "Long Hauler", Stat = "longestSpit", Goal = 1000, Reward = 10000 },
	{ Id = "rich_1m", Name = "Millionaire", Stat = "lifetimeMoney", Goal = 1000000, Reward = 25000, Title = "Millionaire" },
	{ Id = "trader", Name = "Fair Trader", Stat = "trades", Goal = 1, Reward = 1000, Title = "Trader" },
	{ Id = "generous", Name = "Generous", Stat = "gifts", Goal = 3, Reward = 1500 },
	{ Id = "host", Name = "Good Host", Stat = "visitsReceived", Goal = 5, Reward = 1500 },
}

-- Events (10). Everything runs on SERVER time (os.time, UTC days). Rewards are `Money` (a floor) or
-- `Seconds` of the player's own income, whichever is larger, plus optional Shards, Pack, Cosmetic,
-- Creature (+Mutation) and Exclusive. Nothing here is random and nothing is for sale.
Config.Events = {
	EventsRateCount = 12,
	EventsRateWindow = 3,
	DaySeconds = 86400,
	ChestSeconds = 14400, -- free chest every 4 hours
	ChestMoney = 500,
	ChestIncomeSeconds = 300,
	PlaytimeCreditMax = 30, -- most seconds one tick may add to the playtime clock
	CalendarDays = 21,
	CalendarRecoveryDays = 7, -- a missed day can be claimed this many days later
	ReturnDays = 7, -- away this long: a welcome-back reward
	ReturnMoney = 5000,
	ReturnIncomeSeconds = 1800,
	ReturnShards = 1,
	MissionDailyCount = 3,
	MissionWeeklyCount = 3,
	WorldPeriod = 1800, -- one scheduled event per slot of this many seconds
	WorldDuration = 300,
	WorldWarnSeconds = 60, -- "starting soon" announcement
	WorldMinSeconds = 30, -- time you must be present to earn the final reward
	WorldClaimedKeep = 20,
	TickSeconds = 1, -- world-event schedule and playtime tick
	SyncSeconds = 20, -- how often every player's Events snapshot is refreshed
	ExclusiveRepeatShards = 5, -- an exclusive already owned pays shards instead
}

Config.LoginRewards = {
	{ Day = 1, Money = 500, Seconds = 120 },
	{ Day = 2, Money = 800, Seconds = 180 },
	{ Day = 3, Money = 1200, Seconds = 300 },
	{ Day = 4, Money = 2000, Seconds = 420 },
	{ Day = 5, Money = 3000, Seconds = 600 },
	{ Day = 6, Money = 4500, Seconds = 900 },
	{ Day = 7, Money = 8000, Seconds = 1800, Shards = 2 },
}

Config.PlaytimeRewards = {
	{ Id = "p5", Minutes = 5, Money = 300, Seconds = 60 },
	{ Id = "p15", Minutes = 15, Money = 900, Seconds = 180 },
	{ Id = "p30", Minutes = 30, Money = 2000, Seconds = 400 },
	{ Id = "p60", Minutes = 60, Money = 5000, Seconds = 900, Shards = 1 },
}

-- Missions read the same records the leaderboards use (SocialMath.stats); progress is the gain since the mission was dealt.
Config.DailyMissions = {
	{ Id = "d_runs", Name = "Take 5 spits", Stat = "runs", Goal = 5, Money = 400, Seconds = 120 },
	{ Id = "d_escapes", Name = "Escape 3 times", Stat = "escapes", Goal = 3, Money = 600, Seconds = 180 },
	{ Id = "d_earn", Name = "Earn money", Stat = "lifetimeMoney", Goal = 5000, Money = 500, Seconds = 150 },
	{ Id = "d_find", Name = "Discover a new creature", Stat = "discoveries", Goal = 1, Money = 800, Seconds = 240 },
	{ Id = "d_visit", Name = "Visit a base", Stat = "visitsMade", Goal = 1, Money = 300, Seconds = 100 },
}

Config.WeeklyMissions = {
	{ Id = "w_runs", Name = "Take 50 spits", Stat = "runs", Goal = 50, Money = 5000, Seconds = 1200, Shards = 1 },
	{ Id = "w_escapes", Name = "Escape 25 times", Stat = "escapes", Goal = 25, Money = 6000, Seconds = 1500 },
	{ Id = "w_earn", Name = "Earn a fortune", Stat = "lifetimeMoney", Goal = 200000, Money = 8000, Seconds = 1800 },
	{ Id = "w_find", Name = "Discover 5 creatures", Stat = "discoveries", Goal = 5, Money = 7000, Seconds = 1500, Shards = 1 },
	{ Id = "w_trade", Name = "Trade or gift 3 times", Stat = "tradeActions", Goal = 3, Money = 4000, Seconds = 1000 },
}

-- Fixed contents, never random. Day 5 pack, day 7 cosmetic, day 14 mutated creature, day 21 exclusive creature.
Config.Packs = {
	{ Id = "starter", Name = "Brainrot Pack", Money = 2500, Seconds = 600, Shards = 3 },
}

Config.CalendarRewards = {
	{ Day = 1, Money = 300, Seconds = 60 },
	{ Day = 2, Money = 400, Seconds = 80 },
	{ Day = 3, Money = 600, Seconds = 120 },
	{ Day = 4, Money = 800, Seconds = 160 },
	{ Day = 5, Pack = "starter", Label = "Brainrot Pack" },
	{ Day = 6, Money = 1200, Seconds = 240 },
	{ Day = 7, Cosmetic = "bubblegum", Label = "Bubblegum spit style" },
	{ Day = 8, Money = 1500, Seconds = 300 },
	{ Day = 9, Money = 1800, Seconds = 360 },
	{ Day = 10, Money = 2200, Seconds = 420, Shards = 1 },
	{ Day = 11, Money = 2600, Seconds = 480 },
	{ Day = 12, Money = 3000, Seconds = 540 },
	{ Day = 13, Money = 3500, Seconds = 600 },
	{ Day = 14, Creature = "Pancake Panther", Mutation = "Golden", Label = "Golden Pancake Panther" },
	{ Day = 15, Money = 4000, Seconds = 700 },
	{ Day = 16, Money = 4500, Seconds = 800 },
	{ Day = 17, Money = 5000, Seconds = 900, Shards = 1 },
	{ Day = 18, Money = 6000, Seconds = 1000 },
	{ Day = 19, Money = 7000, Seconds = 1200 },
	{ Day = 20, Money = 8000, Seconds = 1400, Shards = 2 },
	{ Day = 21, Exclusive = "Calendar Cupcake", Label = "Calendar Cupcake (exclusive)" },
}

-- Seasons by date ("MM-DD", a window may wrap the new year). Easter moves every year: it is computed.
-- Income/Luck/Mutation are extra fractions while the season runs. The anniversary dates are a placeholder until launch.
Config.Seasons = {
	{ Id = "newyear", Name = "New Year", From = "12-31", To = "01-03", Income = 0.15, Luck = 0.01, Mutation = 0 },
	{ Id = "christmas", Name = "Christmas", From = "12-01", To = "12-30", Income = 0.1, Luck = 0.02, Mutation = 0 },
	{ Id = "valentine", Name = "Valentine", From = "02-10", To = "02-16", Income = 0.1, Luck = 0.02, Mutation = 0 },
	{ Id = "easter", Name = "Easter", Easter = 1, Before = 7, After = 1, Income = 0.1, Luck = 0, Mutation = 0.02 },
	{ Id = "anniversary", Name = "Anniversary", From = "04-01", To = "04-07", Income = 0.2, Luck = 0.02, Mutation = 0.02 },
	{ Id = "summer", Name = "Summer", From = "06-21", To = "08-31", Income = 0.05, Luck = 0, Mutation = 0.01 },
	{ Id = "halloween", Name = "Halloween", From = "10-24", To = "11-01", Income = 0.1, Luck = 0, Mutation = 0.03 },
}

-- On Saturday and Sunday one of these runs; it changes every week.
Config.WeekendRotation = {
	{ Id = "weekend_income", Name = "Weekend Cash", Income = 0.25, Luck = 0, Mutation = 0 },
	{ Id = "weekend_luck", Name = "Weekend Luck", Income = 0, Luck = 0.03, Mutation = 0 },
	{ Id = "weekend_mutation", Name = "Weekend Mutations", Income = 0, Luck = 0, Mutation = 0.03 },
}

-- Scheduled world events: Income multiplies pad income, Luck / Mutation add a chance while it lasts. Reward is paid once at the end.
Config.WorldEvents = {
	{ Id = "meteor", Name = "Meteor Shower", Income = 1, Luck = 0, Mutation = 0.05, Money = 1000, Seconds = 300, Shards = 0 },
	{ Id = "aurora", Name = "Aurora", Income = 1, Luck = 0.08, Mutation = 0, Money = 1000, Seconds = 300, Shards = 0 },
	{ Id = "goldenrain", Name = "Golden Rain", Income = 1.5, Luck = 0, Mutation = 0, Money = 1500, Seconds = 400, Shards = 0 },
	{ Id = "lightning", Name = "Lightning Storm", Income = 1.25, Luck = 0.02, Mutation = 0.02, Money = 1200, Seconds = 300, Shards = 0 },
	{ Id = "rainbow", Name = "Rainbow", Income = 1, Luck = 0.05, Mutation = 0.03, Money = 1200, Seconds = 300, Shards = 0 },
	{ Id = "alien", Name = "Alien Visit", Income = 1.25, Luck = 0.04, Mutation = 0, Money = 1500, Seconds = 400, Shards = 1 },
	{ Id = "volcano", Name = "Volcano", Income = 1, Luck = 0, Mutation = 0.1, Money = 1500, Seconds = 400, Shards = 0 },
	{ Id = "luck", Name = "Luck Hour", Income = 1, Luck = 0.15, Mutation = 0, Money = 1000, Seconds = 300, Shards = 0 },
	{ Id = "mutation", Name = "Mutation Hour", Income = 1, Luck = 0, Mutation = 0.15, Money = 1000, Seconds = 300, Shards = 0 },
	{ Id = "doubleincome", Name = "Double Income", Income = 2, Luck = 0, Mutation = 0, Money = 2000, Seconds = 600, Shards = 1 },
}

-- Client looks for the world events (tint of the sky and a particle shower); the server only sends the event id.
Config.WorldEventLooks = {
	meteor = { Tint = Color3.fromRGB(255, 190, 150), Particle = Color3.fromRGB(255, 140, 60), Rate = 14, Fall = 60 },
	aurora = { Tint = Color3.fromRGB(150, 255, 200), Particle = Color3.fromRGB(120, 255, 190), Rate = 8, Fall = 4 },
	goldenrain = { Tint = Color3.fromRGB(255, 235, 150), Particle = Color3.fromRGB(255, 215, 60), Rate = 30, Fall = 40 },
	lightning = { Tint = Color3.fromRGB(190, 200, 255), Particle = Color3.fromRGB(255, 255, 160), Rate = 6, Fall = 80 },
	rainbow = { Tint = Color3.fromRGB(255, 210, 255), Particle = Color3.fromRGB(255, 120, 200), Rate = 20, Fall = 20 },
	alien = { Tint = Color3.fromRGB(170, 255, 170), Particle = Color3.fromRGB(120, 255, 120), Rate = 10, Fall = -6 },
	volcano = { Tint = Color3.fromRGB(255, 150, 110), Particle = Color3.fromRGB(255, 90, 20), Rate = 18, Fall = -12 },
	luck = { Tint = Color3.fromRGB(190, 255, 190), Particle = Color3.fromRGB(80, 255, 120), Rate = 16, Fall = 10 },
	mutation = { Tint = Color3.fromRGB(230, 170, 255), Particle = Color3.fromRGB(190, 90, 255), Rate = 16, Fall = 10 },
	doubleincome = { Tint = Color3.fromRGB(255, 240, 160), Particle = Color3.fromRGB(255, 230, 80), Rate = 24, Fall = 30 },
}

-- World-event scenes at the plaza (client/WorldEventScenes, ASK-55), drawn on each client from the WorldEvent attribute.
-- Volcano: the spit fountain turns to lava and erupts. Alien: ship 93095867317942 lands beside it with a beam and
-- aliens 4709665913 wander under it (cleaned copies in ReplicatedStorage.Assets.WorldEvents). Rates and counts are
-- per graphics level { 1, 2, 3 }; reduced motion turns the shake off. Nothing collides, touches or is queryable.
Config.WorldEventScenes = {
	MaxParts = 200, -- budget: every BasePart a scene adds (the ship is 164)
	Volcano = {
		Vent = Vector3.new(0, 42, 0), -- from the plaza centre: the top of the fountain blob
		LavaColor = Color3.fromRGB(255, 96, 20),
		CrustColor = Color3.fromRGB(70, 30, 22),
		FountainLava = Color3.fromRGB(255, 120, 40), -- SpitBlob, Column and SpitPool while it erupts (restored after)
		RockColor = Color3.fromRGB(58, 44, 40),
		ConeRadii = { 15, 12, 9, 6 }, -- stepped basalt cone around the basin, bottom step first (one part each)
		ConeTop = 24, -- top of the cone above the plaza floor; the lava blob sits on it
		RiseSeconds = 3, -- the cone rises out of the floor when the event starts and sinks when it ends
		LavaTexture = "rbxassetid://243660373", -- the soft glow already used by the spit arc (Config GlowTexture)
		EmberTexture = "rbxasset://textures/particles/fire_main.dds",
		SmokeTexture = "rbxasset://textures/particles/smoke_main.dds",
		LavaRates = { 12, 22, 34 },
		SmokeRates = { 2, 4, 6 },
		EmberRates = { 6, 12, 20 },
		LavaSpeed = { 18, 30 },
		LavaLife = { 1.6, 2.4 },
		LavaSize = 4,
		LavaSpread = 55, -- wide, so the lava arcs out and falls around the blob instead of behind the title sign
		Gravity = -40,
		SmokeSpeed = { 6, 10 },
		SmokeLife = { 4, 6 },
		SmokeSize = 9,
		GlowBrightness = 4,
		GlowRange = 45,
		PulseSeconds = 9, -- an eruption burst this often
		PulseBurst = { 10, 20, 35 },
		PulseGlow = 9,
		ShakeStrength = 0.35, -- studs of camera offset at the vent, fading to 0 at ShakeRadius
		ShakeSeconds = 1,
		ShakeRadius = 140,
		FadeSeconds = 3, -- emitters stop, the glow fades, then the scene is destroyed
		RumbleId = "rbxasset://sounds/Rocket whoosh 01.wav",
		RumbleVolume = 0.5,
		RumblePitch = 0.35,
		BoomId = "rbxasset://sounds/impact_explosion_03.mp3",
		BoomVolume = 0.7,
		BoomPitch = 0.6,
		SoundRange = 220,
	},
	Alien = {
		Spot = Vector3.new(29, 0, 8), -- landing spot from the plaza centre: radius 30 at 105 degrees, between the Trade and Mutation pads
		HoverHeight = 22, -- ship base above the plaza floor while landed (station tags stay visible underneath)
		ShipScale = 1.6, -- 21 studs across in the asset, 34 here
		FlyFrom = Vector3.new(-260, 220, -160), -- arrives from here (relative to the spot) and leaves the opposite way
		ArriveSeconds = 6,
		LeaveSeconds = 5,
		SpinDegrees = 25, -- per second, the saucer turns slowly
		BobHeight = 0.8,
		BobSeconds = 3,
		BeamColor = Color3.fromRGB(120, 255, 140),
		BeamTransparency = 0.75,
		BeamWidth = 12,
		BeamLight = 3,
		BeamRange = 30,
		AlienCounts = { 1, 2, 3 },
		AlienScale = 1.5, -- 6.9 studs tall in the asset
		AlienYaw = 61, -- degrees that turn the asset's face (eyes) toward -Z, the way it walks
		WanderRadius = 10, -- stays inside the station ring (46) and clear of the basin (15)
		WalkSpeed = 4, -- studs per second
		IdleSeconds = { 1.5, 4 },
		HumId = "rbxasset://sounds/Rocket whoosh 01.wav",
		HumVolume = 0.35,
		HumPitch = 1.8,
		BeamId = "rbxasset://sounds/HalloweenGhost.wav",
		BeamVolume = 0.4,
		BeamPitch = 1.4,
		SoundRange = 200,
	},
}

-- Store (11). EVERY product ships disabled with Id = nil: no invented IDs, no live spend. A product becomes
-- purchasable only when ALL of these hold: RulesVerified = 1 (the owner checked it against the current
-- platform rules, including indirect paid randomness and eligibility), Enabled = true and Id is a real
-- Roblox id. Core progression stays free; nothing here is random or timed against the player. A bundle may cost less than its parts, but no text prints a "% off" number.
-- Kind "pass" = game pass (ownership is re-read from Roblox on the server); "product" = developer product (ProcessReceipt).
-- Effects: vip (income + title), money / power / speed (multiplier Value), autocollect, storage (+Value slots), slots (+Value pads),
-- offline (+Value of the offline rate), cosmetic (Value = spit style id), bundle (Styles = spit style ids, Includes = pass keys, Grants = one-time grants),
-- timedIncome / timedSpeed (Value x for Seconds), cash (Money).
-- Timer (optional, timed products): the name of the shared timer a product adds its Seconds to; default is its own Key. Income Hour and Income 3 Hours share Timer "income", so they add up on one clock under one cap and double income once, never 4x.
-- Bundle gating (optional): Needs = pass keys that must ALL be owned (directly or through another bundle) before the bundle can be bought,
-- Unless = pass keys that, when ALL are owned, hide the bundle. A bundle whose Includes are all owned is hidden too.
-- TargetPrice is the planned Robux price (owner reference prices); it is data only, a price is never shown or charged by this code.
Config.Store = {
	StoreRateCount = 6,
	StoreRateWindow = 5,
	PromptCooldownSeconds = 5,
	RulesVerified = 0, -- 0 until the owner has verified the catalog against current platform rules
	VipIncome = 0.1, -- extra income fraction for VIP
	TimedBoostMaxSeconds = 86400, -- stacked timed boosts never run past this far ahead
}

-- Desc may hold {value}; StoreLogic.describe fills in the entry's Value, so the text follows the config.
Config.Products = {
	{ Key = "quantum", Name = "Quantum Treadmill", Kind = "pass", Enabled = false, Id = nil, Effect = "quantum", Value = 2, TargetPrice = 1499, Desc = "Permanent. Auto-equipped. {value}x treadmill speed LEVEL gain, stacking with rebirth. Does not double running speed or spit power." },
	{ Key = "tier_1", Name = "+1 treadmill tier", Kind = "product", Enabled = false, Id = nil, Effect = "treadmillTier", Value = 1, TargetPrice = 149, Desc = "Bypasses cash and speed requirements. Applied tiers RESET on rebirth. Delayed overflow is saved for the next rebirth." },
	{ Key = "tier_3", Name = "+3 treadmill tiers", Kind = "product", Enabled = false, Id = nil, Effect = "treadmillTier", Value = 3, TargetPrice = 359, Desc = "Bypasses cash and speed requirements. Applied tiers RESET on rebirth. Delayed overflow is saved for the next rebirth." },
	{ Key = "tier_4", Name = "+4 treadmill tiers", Kind = "product", Enabled = false, Id = nil, Effect = "treadmillTier", Value = 4, TargetPrice = 449, Desc = "Bypasses cash and speed requirements. Applied tiers RESET on rebirth. Delayed overflow is saved for the next rebirth." },
	{ Key = "vip", Name = "VIP", Kind = "pass", Enabled = false, Id = nil, Effect = "vip", Value = 0.1, TargetPrice = 249, Desc = "A VIP title and +10% income." },
	{ Key = "double_money", Name = "Double Money", Kind = "pass", Enabled = false, Id = nil, Effect = "money", Value = 2, TargetPrice = 399, Desc = "Pads earn twice as much." },
	{ Key = "double_power", Name = "Double Power", Kind = "pass", Enabled = false, Id = nil, Effect = "power", Value = 2, TargetPrice = 299, Desc = "Your spits travel with twice the power." },
	{ Key = "double_speed", Name = "Double Speed", Kind = "pass", Enabled = false, Id = nil, Effect = "speed", Value = 2, TargetPrice = 299, Desc = "Your runner moves with twice the speed level." },
	{ Key = "auto_collect", Name = "Auto Collect", Kind = "pass", Enabled = false, Id = nil, Effect = "autocollect", Value = 1, TargetPrice = 199, Desc = "Pad cash is collected for you." },
	{ Key = "storage", Name = "Extra Storage", Kind = "pass", Enabled = false, Id = nil, Effect = "storage", Value = 25, TargetPrice = 149, Desc = "Room for 25 more creatures." },
	{ Key = "base_slots", Name = "Extra Pads", Kind = "pass", Enabled = false, Id = nil, Effect = "slots", Value = 4, TargetPrice = 149, Desc = "Four more display pads in your base." },
	{ Key = "galaxy_spit", Name = "Galaxy Spit", Kind = "pass", Enabled = false, Id = nil, Effect = "cosmetic", Value = "galaxy", TargetPrice = 149, Desc = "The Galaxy spit style." },
	{ Key = "neon_sunset", Name = "Neon Sunset", Kind = "pass", Enabled = false, Id = nil, Effect = "cosmetic", Value = "neon_sunset", TargetPrice = 99, Desc = "The Neon Sunset spit style." },
	{ Key = "pixel_pulse", Name = "Pixel Pulse", Kind = "pass", Enabled = false, Id = nil, Effect = "cosmetic", Value = "pixel_pulse", TargetPrice = 99, Desc = "The Pixel Pulse spit style." },
	{ Key = "cherry_blossom", Name = "Cherry Blossom", Kind = "pass", Enabled = false, Id = nil, Effect = "cosmetic", Value = "cherry_blossom", TargetPrice = 149, Desc = "The Cherry Blossom spit style." },
	{ Key = "trail_set", Name = "Trail Set", Kind = "pass", Enabled = false, Id = nil, Effect = "bundle", Styles = { "neon_sunset", "pixel_pulse", "cherry_blossom" }, TargetPrice = 249, Desc = "Three spit styles: Neon Sunset, Pixel Pulse and Cherry Blossom." },
	{ Key = "rookie_kit", Name = "Rookie Kit", Kind = "pass", Enabled = false, Id = nil, Effect = "bundle", Styles = { "candy_pop" }, Grants = { { Effect = "timedIncome", Key = "income_hour", Seconds = 3600 } }, TargetPrice = 49, Desc = "The Candy Pop spit style, sold only here, and one Income Hour: double income for one hour, once." },
	{ Key = "starter_pack", Name = "Starter Pack", Kind = "pass", Enabled = false, Id = nil, Effect = "bundle", Includes = { "auto_collect", "storage" }, Grants = { { Effect = "timedIncome", Key = "income_hour", Seconds = 3600 } }, TargetPrice = 329, Desc = "Auto Collect, Extra Storage and one Income Hour: double income for one hour, once." },
	{ Key = "value_bundle", Name = "Value Bundle", Kind = "pass", Enabled = false, Id = nil, Effect = "bundle", Includes = { "double_money", "vip", "auto_collect", "offline_boost", "storage", "base_slots", "galaxy_spit" }, Unless = { "auto_collect", "storage" }, TargetPrice = 999, Desc = "Double Money, VIP, Auto Collect, Offline Boost, Extra Storage, Extra Pads and the Galaxy spit style in one pack." },
	{ Key = "value_upgrade", Name = "Value Upgrade", Kind = "pass", Enabled = false, Id = nil, Effect = "bundle", Includes = { "double_money", "vip", "offline_boost", "base_slots", "galaxy_spit" }, Needs = { "auto_collect", "storage" }, TargetPrice = 749, Desc = "For Starter Pack owners: Double Money, VIP, Offline Boost, Extra Pads and the Galaxy spit style. Together with the Starter Pack it is the full Value Bundle." },
	{ Key = "offline_boost", Name = "Offline Boost", Kind = "pass", Enabled = false, Id = nil, Effect = "offline", Value = 0.25, TargetPrice = 199, Desc = "Earn 25% more while you are away." },
	{ Key = "income_hour", Name = "Income Hour", Kind = "product", Enabled = false, Id = nil, Effect = "timedIncome", Timer = "income", Value = 2, Seconds = 3600, TargetPrice = 79, Desc = "Double income for one hour." },
	{ Key = "income_3h", Name = "Income 3 Hours", Kind = "product", Enabled = false, Id = nil, Effect = "timedIncome", Timer = "income", Value = 2, Seconds = 10800, TargetPrice = 199, Desc = "Double income for three hours." },
	{ Key = "speed_hour", Name = "Speed Hour", Kind = "product", Enabled = false, Id = nil, Effect = "timedSpeed", Value = 2, Seconds = 3600, TargetPrice = 79, Desc = "Double speed level for one hour." },
	{ Key = "cash_pack", Name = "Cash Pack", Kind = "product", Enabled = false, Id = nil, Effect = "cash", Money = 25000, TargetPrice = 99, Desc = "A fixed $25,000. Always the same amount." },
}

Config.Data = {
	Version = 8, -- 8 (ASK-47): treadmillTier and spitPlatformTier
	StoreName = "SpitBrainrotProfiles",
	DevSuffix = "_Dev", -- Studio and unpublished places never touch production keys
	KeyPrefix = "player_",
	LoadRetries = 3,
	RetryDelay = 1,
	AutosaveSeconds = 60,
	LockSeconds = 120,
	ReceiptSaveWait = 20, -- ProcessReceipt waits at most this long for a save; a hung write is never abandoned
	CloseWait = 25, -- BindToClose gives all saves this long in total
}

-- Material upgrade (ASK-58): realistic textures from Creator Store asset 8222649062 "Realist Material Textures
-- (MaterialService)" by nootnootMM (flagged public domain, no scripts; docs/ASSET-INVENTORY.md). Only the MaterialVariant
-- data is kept, in assets/material-variants/SB_*.rbxmx. A variant named like its base material would override that
-- material for every part in the place, and the alley uses nearly all of them, so every variant is SB_-prefixed and
-- WorldBuilder.applyMaterialUpgrade names it on single parts instead. Collision, size, position and base Material of a
-- part never change; the alley (Frozen) is never touched.
Config.MaterialUpgrade = {
	Enabled = 1, -- 0 leaves every MaterialVariant name empty (the plain built-in materials)
	MinGraphics = 2, -- a client on graphics 1 clears the names locally, so it never requests the textures
	Tag = "SBMaterialVariant", -- every upgraded part carries this tag and the attribute below (the variant name)
	Attribute = "SBMaterialVariant",
	Roots = { "WorldBoundary", "Bases", "Shops", "Lobby" }, -- workspace children whose parts are upgraded (only the boundary has Grass or Brick today)
	Frozen = { "Alley", "SafeLine", "Lobby.LaunchPad" }, -- the spit alley and its entrance: never upgraded
	Variants = { -- base material name -> MaterialService variant
		Grass = "SB_Grass",
		Brick = "SB_Bricks",
	},
}

Config.Input = {
	ToggleReducedMotionKey = Enum.KeyCode.R,
	CancelKey = Enum.KeyCode.X,
}

return Config
