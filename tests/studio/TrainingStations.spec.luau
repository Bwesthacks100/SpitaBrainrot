--!strict
-- Per-base pass over the training stations (ASK-47). Run after the world is built (live server):
-- require(game.ServerScriptService.TrainingStationsSpec) -> number of checks, or an error naming the first failure.
-- Every base has a treadmill and a spit platform on the slab behind its back fence: inert visuals, an invisible
-- non-colliding hitbox with the upgrade prompt, one walkable surface, no scripts, and no overlap with the pads, the
-- station chests, the spawn, the base floor or a neighbouring base. A look swap by tier is exercised on one base.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local T = Config.Training
local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end

-- Axis-aligned bounds of a part or model in the base's own frame (both are turned by the base's yaw only).
local function bounds(frame: CFrame, inst: Instance): (Vector3, Vector3)
	local cf: CFrame, size: Vector3
	if inst:IsA("Model") then
		cf, size = inst:GetBoundingBox()
	else
		cf, size = (inst :: BasePart).CFrame, (inst :: BasePart).Size
	end
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local p = frame:PointToObjectSpace((cf * CFrame.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)).Position)
				lo, hi = lo:Min(p), hi:Max(p)
			end
		end
	end
	return lo, hi
end
local function overlapXZ(aLo: Vector3, aHi: Vector3, bLo: Vector3, bHi: Vector3): boolean
	local m = 0.05
	return aLo.X < bHi.X - m and bLo.X < aHi.X - m and aLo.Z < bHi.Z - m and bLo.Z < aHi.Z - m
end

local library = ReplicatedStorage.Assets.Training
for _, id in { Config.Treadmill.Source, Config.SpitPlatform.Source } do
	local pack = library:FindFirstChild(id)
	check(pack ~= nil, "Training library holds " .. id)
	for _, d in pack:GetDescendants() do
		check(d:IsA("Model") or d:IsA("Folder") or d:IsA("Part") or d:IsA("MeshPart"), "library holds geometry only: " .. d:GetFullName())
	end
end
for look = 1, 4 do
	check(library[Config.Treadmill.Source]:FindFirstChild("Treadmill" .. look, true) ~= nil, "treadmill look " .. look)
end

local bases = workspace:WaitForChild("Bases")
local stationBoxes: { { lo: Vector3, hi: Vector3, world: Vector3 } } = {}
for slot = 1, Config.World.SpawnSlots do
	local base = bases:FindFirstChild("Base" .. slot) :: Model
	check(base ~= nil, "Base" .. slot)
	local slab = base:FindFirstChild("TrainingSlab") :: Part
	check(slab ~= nil and slab.CanCollide and math.abs(slab.Position.Y + slab.Size.Y / 2 - 1) < 1e-3, slot .. ": slab top at the base floor")
	-- The base frame: the slab is turned like the base (its +Z runs away from the plaza).
	local frame = slab.CFrame
	local slabLo, slabHi = bounds(frame, slab)
	local holder = base:FindFirstChild("Training")
	check(holder ~= nil, slot .. ": Training folder")
	local avoid: { Instance } = {}
	for _, name in { "SellStation", "CollectAll", "Chest", "Storage", "Sign" } do
		table.insert(avoid, base:FindFirstChild(name) :: Instance)
	end
	for _, pad in (base:FindFirstChild("Pads") :: Folder):GetChildren() do
		table.insert(avoid, pad)
	end
	for _, d in base:GetChildren() do
		if d:IsA("BasePart") and (d.Name == "Floor" or d.Name:match("^Floor_Row")) then
			table.insert(avoid, d)
		end
	end
	table.insert(avoid, bases:FindFirstChild("Spawn" .. slot) :: Instance)
	for _, track in { "Treadmill", "SpitPlatform" } do
		local st = holder:FindFirstChild(track) :: Model
		local label = slot .. " " .. track
		check(st ~= nil and st:GetAttribute("Track") == track and st:GetAttribute("Slot") == slot, label .. ": model and attributes")
		check(st:GetAttribute("Tier") ~= nil and st:GetAttribute("Look") ~= nil and st:GetAttribute("Grade") ~= nil, label .. ": tier, look and grade")
		local hb = st:FindFirstChild("Hitbox") :: Part
		check(hb ~= nil and hb.Transparency == 1 and not hb.CanCollide and not hb.CanQuery and not hb.CanTouch, label .. ": hitbox invisible and inert")
		local pr = hb:FindFirstChildOfClass("ProximityPrompt")
		check(pr ~= nil and pr:GetAttribute("Kind") == "Train" and pr:GetAttribute("Track") == track and pr:GetAttribute("Slot") == slot, label .. ": upgrade prompt")
		local visual = st:FindFirstChild("Visual") :: Model
		check(visual ~= nil, label .. ": visual")
		local walk = 0
		for _, d in st:GetDescendants() do
			check(not d:IsA("LuaSourceContainer") and not d:IsA("ParticleEmitter") and not d:IsA("Sound"), label .. ": nothing scripted or emitting on the server: " .. d.Name)
			if d:IsA("BasePart") then
				check(d.Anchored, label .. ": anchored " .. d.Name)
				if d.CanCollide then
					walk += 1
					check((track == "Treadmill" and d.Name == "Conveyor") or (track == "SpitPlatform" and d.Name == "Deck"), label .. ": only the walkable surface collides, not " .. d.Name)
				end
				check(not d.CanQuery or d.Name == "Conveyor" or d.Name == "Deck", label .. ": decoration is not queryable: " .. d.Name)
			end
		end
		check(walk == 1, label .. ": one walkable surface")
		-- On the slab, behind the fence, clear of everything in front of it.
		local lo, hi = bounds(frame, visual)
		check(lo.X >= slabLo.X - 0.05 and hi.X <= slabHi.X + 0.05 and lo.Z >= slabLo.Z - 0.05 and hi.Z <= slabHi.Z + 0.05, label .. ": on the slab")
		check(math.abs(lo.Y - (slabHi.Y)) < 0.6, label .. ": stands on the slab top")
		for _, a in avoid do
			if a then
				local aLo, aHi = bounds(frame, a)
				check(not overlapXZ(lo, hi, aLo, aHi), label .. " overlaps " .. a:GetFullName())
			end
		end
		local hbLo, hbHi = bounds(frame, hb)
		check(hbLo.X >= lo.X - 1 and hbHi.X <= hi.X + 1 and hbLo.Z >= lo.Z - 1 and hbHi.Z <= hi.Z + 1, label .. ": hitbox over the station")
		local box = visual:GetBoundingBox()
		table.insert(stationBoxes, { lo = lo, hi = hi, world = box.Position })
	end
end
-- No base's stations sit inside another base or past the world boundary.
local boundary = workspace:FindFirstChild("WorldBoundary")
local grass = boundary and boundary:FindFirstChild("Grass") :: Part?
for i, s in stationBoxes do
	if grass then
		check(math.abs(s.world.X - grass.Position.X) < grass.Size.X / 2 - 8 and math.abs(s.world.Z - grass.Position.Z) < grass.Size.Z / 2 - 8, "station " .. i .. " inside the world boundary")
	end
	for slot = 1, Config.World.SpawnSlots do
		local other = bases:FindFirstChild("Base" .. slot) :: Model
		local floor = other:FindFirstChild("Floor") :: Part
		local rel = floor.CFrame:PointToObjectSpace(s.world)
		check(not (math.abs(rel.X) < floor.Size.X / 2 and math.abs(rel.Z) < floor.Size.Z / 2), "station " .. i .. " is not on Base" .. slot .. "'s apron")
	end
end

-- A tier swaps the look (Base 8 is free in a solo test; it goes back to tier 1 afterwards).
local WorldBuilder = require(game:GetService("ServerScriptService").Server.WorldBuilder)
local st8 = WorldBuilder.trainingStation(8, "Treadmill") :: Model
WorldBuilder.setTrainingTier(8, "Treadmill", 16)
check(st8:GetAttribute("Tier") == 16 and st8:GetAttribute("Look") == 4 and st8:GetAttribute("Grade") == 1 and st8:FindFirstChild("Visual") ~= nil, "tier 16 shows treadmill look 4")
local belt = (st8:FindFirstChild("Visual") :: Model):FindFirstChild("Conveyor") :: BasePart
check(belt ~= nil and belt.CanCollide, "the new look's belt is walkable")
WorldBuilder.setTrainingTier(8, "Treadmill", 1)
check(st8:GetAttribute("Look") == 1 and #st8:GetChildren() >= 2, "back to look 1")
WorldBuilder.setTrainingTier(8, "SpitPlatform", 20)
check((st8.Parent :: Instance).SpitPlatform:GetAttribute("Grade") == 5, "platform tier 20 is grade 5")
WorldBuilder.setTrainingTier(8, "SpitPlatform", 1)
return checks
