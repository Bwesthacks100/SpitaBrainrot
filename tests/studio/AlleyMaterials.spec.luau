--!strict
-- The spit alley must look exactly as it did before the material upgrade (ASK-58). Run after the world is built
-- (live server): require(game.ServerScriptService.AlleyMaterialsSpec) -> number of checks, or an error naming the first
-- failure. A failure that prints new digests means the alley (or the physical world) really changed: look at the diff
-- before copying them into BASELINE.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local MaterialUpgrade = require(Shared:WaitForChild("MaterialUpgrade"))
local U = Config.MaterialUpgrade

-- Recorded from the world built by main before the upgrade (docs/screenshots/ask-58, state/TESTS.md T-076).
local BASELINE = {
	-- Alley, SafeLine, Lobby.LaunchPad and Lighting: every part's path, class, Material, MaterialVariant, colour, size,
	-- CFrame, transparency, reflectance and collision flags.
	Alley = { lines = 6632, h1 = 745529404, h2 = 1842546050 },
	-- Everything else that is physical (Lobby, Bases, Shops, WorldBoundary; not the runtime-built Training and Display
	-- folders): all of the above except MaterialVariant.
	World = { lines = 2708, h1 = 585403012, h2 = 1747462248 },
}

local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end

local function r(n: number): string
	return string.format("%.3f", math.round(n * 1000) / 1000 + 0)
end

local function describe(d: Instance, withVariant: boolean): string
	local line = d:GetFullName() .. "|" .. d.ClassName
	if d:IsA("BasePart") then
		local comps = {}
		for i, v in { d.CFrame:GetComponents() } do
			comps[i] = r(v)
		end
		line ..= ("|%s|%s|%s|%s|%s|T%s|R%s|C%s%s%s%s"):format(d.Material.Name, if withVariant then d.MaterialVariant else "", d.Color:ToHex(), r(d.Size.X) .. "," .. r(d.Size.Y) .. "," .. r(d.Size.Z), table.concat(comps, ","), r(d.Transparency), r(d.Reflectance), tostring(d.CanCollide), tostring(d.CanQuery), tostring(d.CanTouch), tostring(d.Anchored))
	end
	return line
end

local function digest(lines: { string }): (number, number, number)
	table.sort(lines)
	local h1, h2 = 7, 11
	for _, line in lines do
		for i = 1, #line do
			local b = string.byte(line, i)
			h1 = (h1 * 131 + b) % 2147483629
			h2 = (h2 * 137 + b) % 2147483587
		end
		h1 = (h1 * 131 + 10) % 2147483629
		h2 = (h2 * 137 + 10) % 2147483587
	end
	return #lines, h1, h2
end

-- Training stations (tier swaps, the Quantum preview other specs leave behind) and creature displays change at runtime.
local function isDynamic(d: Instance): boolean
	local at: Instance? = d
	while at and at ~= workspace do
		if at:IsA("Folder") and (at.Name == "Training" or at.Name == "Display") then
			return true
		end
		at = at.Parent
	end
	return false
end

local function addTree(lines: { string }, root: Instance?, withVariant: boolean)
	if not root then
		return
	end
	table.insert(lines, describe(root, withVariant))
	for _, d in root:GetDescendants() do
		if withVariant or not isDynamic(d) then
			table.insert(lines, describe(d, withVariant))
		end
	end
end

local function alleyDigest(): (number, number, number)
	local lines: { string } = {}
	local lobby = workspace:FindFirstChild("Lobby")
	addTree(lines, workspace:FindFirstChild("Alley"), true)
	addTree(lines, workspace:FindFirstChild("SafeLine"), true)
	addTree(lines, if lobby then lobby:FindFirstChild("LaunchPad") else nil, true)
	local lp = {}
	for _, k in
		{ "Ambient", "OutdoorAmbient", "Brightness", "ColorShift_Top", "ColorShift_Bottom", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ExposureCompensation", "FogColor", "FogEnd", "FogStart", "GlobalShadows", "ClockTime", "GeographicLatitude", "ShadowSoftness" }
	do
		table.insert(lp, k .. "=" .. tostring((Lighting :: any)[k]))
	end
	table.insert(lines, "Lighting|" .. table.concat(lp, ","))
	for _, d in Lighting:GetChildren() do
		table.insert(lines, "Lighting/" .. d.Name .. "|" .. d.ClassName)
	end
	return digest(lines)
end

local function worldDigest(): (number, number, number)
	local lines: { string } = {}
	for _, name in U.Roots do
		addTree(lines, workspace:FindFirstChild(name), false)
	end
	return digest(lines)
end

-- 1. The alley, its entrance and the lighting are byte-for-byte what they were: no material, variant, colour, size,
-- position or light changed.
local n, h1, h2 = alleyDigest()
check(n == BASELINE.Alley.lines and h1 == BASELINE.Alley.h1 and h2 == BASELINE.Alley.h2, ("the alley changed: %d lines, digests %d / %d (baseline %d, %d / %d)"):format(n, h1, h2, BASELINE.Alley.lines, BASELINE.Alley.h1, BASELINE.Alley.h2))

-- 2. No alley part names a MaterialVariant at all (the old world used none there).
local alleyRoots: { Instance } = {}
for _, root in { workspace:FindFirstChild("Alley"), workspace:FindFirstChild("SafeLine"), (workspace:FindFirstChild("Lobby") :: Instance):FindFirstChild("LaunchPad") } do
	table.insert(alleyRoots, root)
end
check(#alleyRoots == 3, "alley roots exist")
local alleyParts = 0
local usedByAlley: { [string]: boolean } = {}
for _, root in alleyRoots do
	local nodes = root:GetDescendants()
	table.insert(nodes, root)
	for _, d in nodes do
		if d:IsA("BasePart") then
			alleyParts += 1
			usedByAlley[d.Material.Name] = true
			check(d.MaterialVariant == "", d:GetFullName() .. " uses MaterialVariant " .. d.MaterialVariant)
			check(not CollectionService:HasTag(d, U.Tag) and d:GetAttribute(U.Attribute) == nil, d:GetFullName() .. " is tagged as upgraded")
			check(MaterialUpgrade.isFrozen(d), d:GetFullName() .. " is not frozen")
			check(MaterialUpgrade.variantFor(d) == nil, d:GetFullName() .. " would get a variant")
		end
	end
end
check(alleyParts > 1000, "the alley has its parts (" .. alleyParts .. ")")

-- 3. No MaterialService variant overrides a built-in material for the whole place. Roblox applies a variant to every
-- part of its base material when the variant is named like that material, and the alley uses almost all of them.
local variants = 0
local materialNames: { [string]: boolean } = {}
for _, m in Enum.Material:GetEnumItems() do
	materialNames[m.Name] = true
end
for _, v in MaterialService:GetChildren() do
	if v:IsA("MaterialVariant") then
		variants += 1
		check(not materialNames[v.Name], v.Name .. " is named like a built-in material and would override it everywhere")
		check(v.Name == "Studs" or string.sub(v.Name, 1, 3) == "SB_", v.Name .. " is not an SB_ variant")
		check(v.Name ~= v.BaseMaterial.Name, v.Name .. " matches its base material")
		check(v.BaseMaterial ~= Enum.Material.Plastic or v.Name == "Studs", v.Name .. " overrides Plastic, which the alley uses")
	end
end
check(variants == 3, "Studs and the two SB_ variants are in MaterialService (" .. variants .. ")")
check(usedByAlley.Slate == true and usedByAlley.Grass == true and usedByAlley.Wood == true, "the alley really uses Slate, Grass and Wood (the leak this guards)")

-- 4. Every upgraded part is outside the alley, still has the material its variant is for, and the table is complete.
local upgraded = 0
local usage: { [string]: number } = {}
for _, d in CollectionService:GetTagged(U.Tag) do
	check(d:IsA("BasePart"), d:GetFullName() .. " is tagged but not a part")
	local part = d :: BasePart
	upgraded += 1
	usage[part.MaterialVariant] = (usage[part.MaterialVariant] or 0) + 1
	check(not MaterialUpgrade.isFrozen(part), part:GetFullName() .. " is in the alley")
	check(part:IsDescendantOf(workspace) and not part:IsDescendantOf(workspace:FindFirstChild("Alley") :: Instance), part:GetFullName() .. " is inside Workspace.Alley")
	check(part.MaterialVariant == part:GetAttribute(U.Attribute), part:GetFullName() .. " variant and attribute differ")
	check(U.Variants[part.Material.Name] == part.MaterialVariant, part:GetFullName() .. " wears " .. part.MaterialVariant .. " on " .. part.Material.Name)
	local mv = MaterialService:FindFirstChild(part.MaterialVariant)
	check(mv ~= nil and mv:IsA("MaterialVariant") and (mv :: MaterialVariant).BaseMaterial == part.Material, part.MaterialVariant .. " is missing or for another material")
end
for material, variant in U.Variants do
	check(Enum.Material[material] ~= nil and MaterialService:FindFirstChild(variant) ~= nil, "Config.MaterialUpgrade.Variants " .. material .. " -> " .. variant .. " exists")
end
if U.Enabled == 1 then
	for _, variant in U.Variants do
		check((usage[variant] or 0) > 0, variant .. " is configured but no part wears it")
	end
else
	check(upgraded == 0, "the upgrade is off but parts are tagged")
end

-- 5. Collision, size, position and base material of everything else are what they were (variants are the only change).
local wn, w1, w2 = worldDigest()
check(wn == BASELINE.World.lines and w1 == BASELINE.World.h1 and w2 == BASELINE.World.h2, ("the physical world changed: %d lines, digests %d / %d (baseline %d, %d / %d)"):format(wn, w1, w2, BASELINE.World.lines, BASELINE.World.h1, BASELINE.World.h2))

print(("AlleyMaterials PASS: %d checks, %d alley parts, %d upgraded parts, %d variants"):format(checks, alleyParts, upgraded, variants))
return checks
