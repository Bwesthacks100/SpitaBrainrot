--!strict
-- World data: the creature roster (with model recipes), the 12 zones, spit styles and the
-- compressed-travel mapping from logical distance to the physical alley. Pure data and maths; no
-- Instances, so tests/node/mirror.js mirrors it and CreatureModel/WorldBuilder consume it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local WorldData = {}

export type Recipe = {
	body: string, -- Ball | Block | Cylinder
	bodyScale: number, -- 1..4
	head: string, -- Ball | Block | Cylinder
	feature: string, -- none | horns | ears | antenna | fins | crown
	legs: string, -- two | four | wheels
	tail: boolean,
	hue: number, -- 0..1
	sat: number,
	val: number,
}

export type Entry = {
	id: string,
	name: string,
	rarity: string,
	tier: number,
	index: number, -- 1-based position in the whole roster
	income: number,
	sale: number,
	recipe: Recipe,
	signature: string, -- unique per distinct model
	idle: string, -- key of WorldData.idles; client CreatureAnimator implements every key procedurally
	carry: string, -- key of WorldData.carryScales (size of the carried model)
	sound: string, -- key of WorldData.sounds; client CreatureAudio plays it at the reveal
	icon: string, -- "viewport:<id>"; CreatureModel.icon renders it from the model
	exclusive: boolean?, -- granted by progression only, never rolled from a zone
}

export type SpitStyle = {
	id: string,
	name: string,
	color: Color3,
	accent: Color3,
	trail: string, -- aura/trail kind (client SpitStyle.LOOKS)
	impact: string, -- impact effect name
	paid: boolean?, -- store style: unlocked only by profile.cosmetics (an entitlement), never by distance
}

export type Zone = {
	index: number,
	rarity: string,
	theme: string,
	wall: string,
	lower: number, -- logical studs, exclusive lower bound
	upper: number, -- logical studs, inclusive upper bound (math.huge for the last)
	localLo: number, -- physical studs from the home line where the segment starts
	localHi: number,
	color: Color3,
}

local BODY = { "Ball", "Block", "Cylinder" }
local HEAD = { "Ball", "Block", "Cylinder" }
local FEATURE = { "none", "horns", "ears", "antenna", "fins", "crown" }
local LEGS = { "two", "four", "wheels" }
local SCALES = { 1, 2, 3, 4 }
-- Mixed-radix digits: body(3) x scale(4) x head(3) x feature(6) x legs(3) x tail(2) = 1296 recipes.
local RADIX = { #BODY, #SCALES, #HEAD, #FEATURE, #LEGS, 2 }

local function slug(name: string): string
	local s = string.lower(name):gsub("[^%w]+", "_")
	return (s:gsub("^_+", ""):gsub("_+$", ""))
end
WorldData.slug = slug

-- Deterministic recipe for roster position `n` (0-based): distinct n gives distinct digits.
function WorldData.recipeFor(n: number, tier: number): Recipe
	local rest = n
	local d = {}
	for _, r in RADIX do
		table.insert(d, rest % r)
		rest = rest // r
	end
	local hue = (n * 0.61803398875) % 1
	return {
		body = BODY[d[1] + 1],
		bodyScale = SCALES[d[2] + 1],
		head = HEAD[d[3] + 1],
		feature = FEATURE[d[4] + 1],
		legs = LEGS[d[5] + 1],
		tail = d[6] == 1,
		hue = hue,
		sat = 0.45 + 0.04 * tier,
		val = 0.95 - 0.015 * tier,
	}
end

function WorldData.signature(r: Recipe): string
	return ("%s%d.%s.%s.%s.%s"):format(r.body, r.bodyScale, r.head, r.feature, r.legs, if r.tail then "T" else "-")
end

-- Catalog behaviours. Every key below has a procedural implementation (no uploaded assets):
-- idles -> client/CreatureAnimator, carryScales -> ChaseService.makeCarry, sounds -> client/CreatureAudio
-- (built-in rbxasset sounds), icons -> CreatureModel.icon (a ViewportFrame of the model).
WorldData.idles = { "bob", "sway", "hop", "spin", "pulse", "wobble" }
WorldData.carryKeys = { "small", "normal", "big" }
WorldData.carryScales = { small = 0.45, normal = 0.6, big = 0.8 }
WorldData.soundKeys = { "ping", "snap", "splash", "jump", "thud" }
WorldData.sounds = {
	ping = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 },
	snap = { id = "rbxasset://sounds/snap.mp3", volume = 0.6 },
	splash = { id = "rbxasset://sounds/impact_water.mp3", volume = 0.6 },
	jump = { id = "rbxasset://sounds/action_jump.mp3", volume = 0.6 },
	thud = { id = "rbxasset://sounds/uuhhh.mp3", volume = 0.5 },
}

-- Sound to play for an entry: the keyed built-in sound pitched up with the tier.
function WorldData.soundSpec(e: { sound: string, tier: number }): (string, number, number)
	local s = (WorldData.sounds :: any)[e.sound]
	return s.id, s.volume, 0.8 + 0.05 * e.tier
end

local roster: { Entry } = {}
local byId: { [string]: Entry } = {}
do
	local n = 0
	for tier, rule in Config.Rarity do
		local names = (Config.Creatures :: any)[rule.Name]
		for _, name in names do
			local recipe = WorldData.recipeFor(n, tier)
			local e: Entry = {
				id = slug(name),
				name = name,
				rarity = rule.Name,
				tier = tier,
				index = n + 1,
				income = (Config.Income :: any)[rule.Name],
				sale = (Config.Economy.Sell :: any)[rule.Name],
				recipe = recipe,
				signature = WorldData.signature(recipe),
				idle = WorldData.idles[n % #WorldData.idles + 1],
				carry = WorldData.carryKeys[n % #WorldData.carryKeys + 1],
				sound = WorldData.soundKeys[(tier - 1) % #WorldData.soundKeys + 1],
				icon = "viewport:" .. slug(name),
			}
			table.insert(roster, e)
			byId[e.id] = e
			n += 1
		end
	end
end
WorldData.roster = roster

-- Exclusive creatures (Config.Exclusive): same model/catalog fields, positions after the roster,
-- findable through entry() but not part of the roster the zones roll from.
local exclusive: { Entry } = {}
do
	local n = #roster
	for _, ex in Config.Exclusive do
		local tier = 0
		for i, rule in Config.Rarity do
			if rule.Name == ex.Rarity then
				tier = i
			end
		end
		local recipe = WorldData.recipeFor(n, tier)
		local e: Entry = {
			id = slug(ex.Name), name = ex.Name, rarity = ex.Rarity, tier = tier, index = n + 1,
			income = (Config.Income :: any)[ex.Rarity], sale = (Config.Economy.Sell :: any)[ex.Rarity],
			recipe = recipe, signature = WorldData.signature(recipe),
			idle = WorldData.idles[n % #WorldData.idles + 1], carry = WorldData.carryKeys[n % #WorldData.carryKeys + 1],
			sound = WorldData.soundKeys[(tier - 1) % #WorldData.soundKeys + 1], icon = "viewport:" .. slug(ex.Name), exclusive = true,
		}
		table.insert(exclusive, e)
		byId[e.id] = e
		n += 1
	end
end
WorldData.exclusive = exclusive

function WorldData.entry(idOrName: string): Entry?
	return byId[idOrName] or byId[slug(idOrName)]
end

-- Zones: one per rarity, logical bounds from Config.Rarity, physical stretch from Config.Zones.
local zones: { Zone } = {}
do
	local lower, localLo = 0, 0
	for i, rule in Config.Rarity do
		local z = Config.Zones[i]
		local style = (Config.RarityStyle :: any)[rule.Name]
		table.insert(zones, {
			index = i, rarity = rule.Name, theme = z.Theme, wall = style.Wall,
			lower = lower, upper = rule.Bound, localLo = localLo, localHi = localLo + z.Local, color = style.Color,
		})
		lower = rule.Bound
		localLo += z.Local
	end
end
WorldData.zones = zones

-- First matching inclusive bound with unrounded distance (balance.md).
function WorldData.zoneFor(logical: number): Zone
	for _, z in zones do
		if logical <= z.upper then
			return z
		end
	end
	return zones[#zones]
end

-- Compressed travel: logical distance from the home line -> physical distance along the alley.
-- Inside a zone the map is linear; the last zone has no upper bound so it approaches its end
-- asymptotically, which keeps every landing on real floor (this is the floor past AlleyLength).
function WorldData.localDistance(logical: number): number
	if logical ~= logical or logical <= 0 then
		return 0
	end
	local z = WorldData.zoneFor(logical)
	local span = z.localHi - z.localLo
	local frac: number
	if z.upper == math.huge then
		local k = (logical - z.lower) / z.lower
		frac = 1 - 1 / (1 + k)
	else
		frac = (logical - z.lower) / (z.upper - z.lower)
	end
	return z.localLo + span * frac
end

-- Physical segment (zone) holding a logical distance, and the offset into that segment.
function WorldData.segmentFor(logical: number): (Zone, number)
	local z = WorldData.zoneFor(logical)
	return z, WorldData.localDistance(logical) - z.localLo
end

WorldData.spitStyles = ({
	{ id = "basic", name = "Basic", color = Color3.fromRGB(230, 240, 255), accent = Color3.fromRGB(180, 200, 230), trail = "plain", impact = "ring" },
	{ id = "slime", name = "Slime", color = Color3.fromRGB(120, 220, 90), accent = Color3.fromRGB(70, 170, 60), trail = "drip", impact = "splat" },
	{ id = "bubblegum", name = "Bubblegum", color = Color3.fromRGB(255, 140, 200), accent = Color3.fromRGB(255, 200, 230), trail = "bubbles", impact = "pop" },
	{ id = "fire", name = "Fire", color = Color3.fromRGB(255, 130, 40), accent = Color3.fromRGB(255, 220, 80), trail = "flame", impact = "burst" },
	{ id = "ice", name = "Ice", color = Color3.fromRGB(170, 230, 255), accent = Color3.fromRGB(255, 255, 255), trail = "frost", impact = "shatter" },
	{ id = "electric", name = "Electric", color = Color3.fromRGB(255, 245, 90), accent = Color3.fromRGB(120, 200, 255), trail = "sparks", impact = "zap" },
	{ id = "toxic", name = "Toxic", color = Color3.fromRGB(150, 255, 60), accent = Color3.fromRGB(90, 60, 140), trail = "fumes", impact = "cloud" },
	{ id = "golden", name = "Golden", color = Color3.fromRGB(255, 205, 60), accent = Color3.fromRGB(255, 245, 190), trail = "glitter", impact = "coins" },
	{ id = "rainbow", name = "Rainbow", color = Color3.fromRGB(255, 120, 200), accent = Color3.fromRGB(120, 255, 200), trail = "ribbon", impact = "confetti" },
	{ id = "galaxy", name = "Galaxy", color = Color3.fromRGB(120, 90, 220), accent = Color3.fromRGB(255, 160, 255), trail = "stars", impact = "nova" },
	{ id = "blackhole", name = "Black Hole", color = Color3.fromRGB(25, 15, 45), accent = Color3.fromRGB(190, 120, 255), trail = "swirl", impact = "implode" },
	{ id = "cosmic", name = "Cosmic", color = Color3.fromRGB(255, 255, 255), accent = Color3.fromRGB(255, 120, 255), trail = "aurora", impact = "supernova" },
	-- Store styles (paid = true), appended after the earned ones so indices never move.
	{ id = "neon_sunset", name = "Neon Sunset", color = Color3.fromRGB(255, 140, 70), accent = Color3.fromRGB(255, 90, 170), trail = "comet", impact = "burst", paid = true },
	{ id = "pixel_pulse", name = "Pixel Pulse", color = Color3.fromRGB(90, 255, 160), accent = Color3.fromRGB(60, 140, 255), trail = "pixel", impact = "zap", paid = true },
	{ id = "cherry_blossom", name = "Cherry Blossom", color = Color3.fromRGB(255, 170, 200), accent = Color3.fromRGB(255, 235, 240), trail = "petals", impact = "pop", paid = true },
	{ id = "candy_pop", name = "Candy Pop", color = Color3.fromRGB(255, 190, 225), accent = Color3.fromRGB(170, 235, 255), trail = "candy", impact = "pop", paid = true },
} :: { SpitStyle })

-- Base layout: pad position in a base's local frame (x across, z toward the entrance). Rows are
-- derived from the slot count and Config.World.PadColumns, so extra rows need no code change.
function WorldData.padLocal(index: number, slots: number): Vector3
	local cols = Config.World.PadColumns
	local row, col = (index - 1) // cols, (index - 1) % cols
	local rowsTotal = math.ceil(slots / cols)
	local sp = Config.World.PadSpacing
	return Vector3.new((col - (cols - 1) / 2) * sp, 0, (row - (rowsTotal - 1) / 2) * sp)
end

function WorldData.baseRows(slots: number): number
	return math.ceil(slots / Config.World.PadColumns)
end

-- Base centre on the ring around the plaza (slot 1..SpawnSlots), and its facing yaw (toward plaza).
function WorldData.baseCenter(slot: number): (Vector3, number)
	local W = Config.World
	local a = math.rad(W.BaseRingOffsetDegrees + (slot - 1) * 360 / W.SpawnSlots)
	local c = W.PlazaCenter
	local pos = Vector3.new(c.X + math.sin(a) * W.BaseRingRadius, 0, c.Z - math.cos(a) * W.BaseRingRadius)
	return pos, a
end

return WorldData
