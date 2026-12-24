--!strict
-- Live client: bounded, local-only effects respond to the existing graphics/motion controls.
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local old = table.clone(state.settings)
local fx = workspace:WaitForChild("LocalZoneEffects")
-- Half the alley's walkway (ASK-52): the walls' inner faces stand at +-HW, their centres at +-(HW + 1).
local HW = require(game.ReplicatedStorage.Shared.Config).World.AlleyWidth / 2
-- 22 zone effect boxes, plus one flame box on each of Grassland's 18 tiki torches, the black hole's flow box and the
-- Infinity Realm centrepiece's ray point. (Celestial Realm's two outside boxes became the flying stars in LocalCelestialStars, and Dimensional Rift's six
-- outside boxes the glitch air in LocalGlitch, both checked below.)
assert(#fx:GetChildren() == 42, "bounded source-derived zone emitters")
local snow = fx:FindFirstChild("Frozen WastelandSnow") :: BasePart
local totalRate = 0
for _, part in fx:GetChildren() do
	assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery)
	local emitter = part:FindFirstChildOfClass("ParticleEmitter")
	if part == snow then
		assert(emitter and emitter.Rate <= 48 and emitter.Lifetime.Max <= 10, "capped snow")
	elseif string.match(part.Name, "^Lava Canyon") or string.match(part.Name, "^TikiTorch") or part.Name == "BlackHoleFlow" or string.match(part.Name, "^VoidRays") then
		-- The Lava Canyon fire, the tiki torches, the black hole's flow and the void rays have their own budgets (below).
		assert(emitter)
	else
		assert(emitter and emitter.Rate <= 8 and emitter.Lifetime.Max <= 1.5 and part.Position.Y > 14)
		totalRate += emitter.Rate
	end
end
-- The other 6 emitters stay within their earlier budget; the zone snow and fire are capped separately.
assert(totalRate <= 80, "aggregate rate")
-- Snow Particles (Realistic) 243533538: one box over the Frozen Wasteland zone only, source texture and size.
local frozen
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Frozen Wasteland" then frozen = z end end
local floor = frozen.Floor :: BasePart
local flakes = snow.ZoneParticle :: ParticleEmitter
assert(flakes:GetAttribute("SourceModelId") == "243533538" and flakes.Texture == "rbxassetid://99851851", "snow source")
assert(flakes.ShapeStyle == Enum.ParticleEmitterShapeStyle.Volume and flakes.Size.Keypoints[1].Value < 0.5, "snow shape")
assert(math.abs(snow.Position.Z - floor.Position.Z) < 0.01 and math.abs(snow.Size.Z - floor.Size.Z) < 0.01, "snow covers the zone's length")
assert(snow.Size.X <= 64 and snow.Position.Y - snow.Size.Y / 2 >= 0, "snow stays over the zone")
-- The whole flake path, not just the spawn box, stays in the zone: on this unrotated downward emitter
-- SpreadAngle.X is the world-Z spread (checked in Studio), so the farthest a flake can move along the
-- alley is speed x life x sin(that spread) plus any Z acceleration; drag and wind are off.
assert(snow.Orientation == Vector3.zero and flakes.EmissionDirection == Enum.NormalId.Bottom and not flakes.LockedToPart, "snow frame")
assert(flakes.Drag == 0 and not flakes.WindAffectsDrag, "no drag or wind")
local life = flakes.Lifetime.Max
local zReach = flakes.Speed.Max * life * math.sin(math.rad(flakes.SpreadAngle.X)) + 0.5 * math.abs(flakes.Acceleration.Z) * life * life
assert(math.abs(snow.Position.Z - floor.Position.Z) + snow.Size.Z / 2 + zReach <= floor.Size.Z / 2 + 0.01, "flakes can drift " .. zReach .. " studs out of the zone")
assert(not fx:FindFirstChild("Frozen WastelandEffect"), "the generic Frozen emitters are replaced")
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local prior = root.CFrame
root.CFrame = CFrame.new(snow.Position)
local graded = table.clone(old)
graded.reducedCameraMotion = false
for level, rate in { 12, 24, 48 } do
	graded.graphics = level
	settings.apply(graded)
	assert(flakes.Rate == rate and flakes.Enabled, "snow rate at graphics " .. level)
end
graded.reducedCameraMotion = true
settings.apply(graded)
assert(not flakes.Enabled, "reduced motion stops the snow")
-- Lava Canyon fire (Config.ZoneFire): zone-only boxes from the three fire sources, rated per graphics level,
-- off with reduced motion, never in front of players, and nothing drifting along the alley.
local FIRE = require(game.ReplicatedStorage.Shared.Config).ZoneFire
local lava
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Lava Canyon" then lava = z end end
local lavaFloor = lava.Floor :: BasePart
local lavaTop = lavaFloor.Position.Y + lavaFloor.Size.Y / 2
local fires, sources = {}, {}
local alive, perSecond = { 0, 0, 0 }, { 0, 0, 0 }
for _, spec in FIRE.Emitters do
	local boxes = 0
	for _, part in fx:GetChildren() do
		if string.match(part.Name, "^Lava Canyon" .. spec.Name .. "%d*$") then
			boxes += 1
			local e = part.ZoneParticle :: ParticleEmitter
			sources[e:GetAttribute("SourceModelId")] = true
			table.insert(fires, { part = part, emitter = e, spec = spec })
			assert(e:GetAttribute("SourceModelId") == spec.Source and e.Texture == spec.Texture, part.Name .. " source")
			assert(part.Transparency == 1 and part.Orientation == Vector3.zero and e.EmissionDirection == Enum.NormalId.Top and not e.LockedToPart, part.Name .. " frame")
			-- No spread or acceleration along the alley (SpreadAngle.X is world Z here), so particles keep their Z.
			assert(e.SpreadAngle.X == 0 and e.Acceleration.X == 0 and e.Acceleration.Z == 0 and e.Drag >= 0 and not e.WindAffectsDrag, part.Name .. " drifts along the alley")
			assert(e.ZOffset == 0, part.Name .. " is drawn in front of players")
			assert(math.abs(part.Position.Z - lavaFloor.Position.Z) + part.Size.Z / 2 <= lavaFloor.Size.Z / 2 + 0.01, part.Name .. " stays in the zone")
			if spec.Columns then
				-- Columns over the chase walls, starting above the rock and rising out of sight.
				assert(math.abs(part.Position.X) == HW + 1 and part.Position.Y - part.Size.Y / 2 >= 15, part.Name .. " stands over a wall")
				assert(e.Speed.Max * e.Lifetime.Max >= 150, part.Name .. " climbs into the sky")
			elseif spec.Name == "OverFire" then
				-- Dense layer high over the walkway: above players and the chase camera (about 13 studs up).
				assert(part.Position.Y - part.Size.Y / 2 >= lavaTop + 22 and part.Size.X <= 2 * HW, part.Name .. " is too low")
			else
				-- Floor flames and embers cover the whole walking floor, measured against the floor's own bounds (not
				-- Config): its full width and both ends, sitting on it. The flames stay at most 20 % opaque.
				local walkLo, walkHi = lavaFloor.Position - lavaFloor.Size / 2, lavaFloor.Position + lavaFloor.Size / 2
				local boxLo, boxHi = part.Position - part.Size / 2, part.Position + part.Size / 2
				assert(boxLo.X <= walkLo.X + 0.01 and boxHi.X >= walkHi.X - 0.01 and math.abs(boxLo.Z - walkLo.Z) < 0.01 and math.abs(boxHi.Z - walkHi.Z) < 0.01, part.Name .. " covers the whole walkway")
				assert(math.abs(boxLo.Y - lavaTop) < 0.2, part.Name .. " sits on the floor")
				if spec.Name == "FloorFire" then
					for _, k in e.Transparency.Keypoints do assert(k.Value >= 0.8, part.Name .. " is too opaque") end
				end
			end
		end
	end
	assert(boxes == (if spec.Columns then 2 * spec.Columns else 1), spec.Name .. " boxes")
	for level = 1, 3 do
		perSecond[level] += boxes * spec.Rates[level]
		alive[level] += boxes * spec.Rates[level] * spec.Life[2]
	end
end
assert(sources["10383034781"] and sources["8615444063"] and sources["6888930318"] and #fires == 15, "three fire sources, fifteen boxes")
assert(perSecond[3] <= 350 and alive[3] <= 900, "fire budget")
print(("Lava fire budget per graphics level: %d / %d / %d particles per second, at most %d / %d / %d alive"):format(perSecond[1], perSecond[2], perSecond[3], alive[1], alive[2], alive[3]))
local floorFire = fx:FindFirstChild("Lava CanyonFloorFire") :: BasePart
root.CFrame = CFrame.new(floorFire.Position + Vector3.new(0, 3, 0))
for level = 1, 3 do
	graded.graphics = level
	graded.reducedCameraMotion = false
	settings.apply(graded)
	for _, f in fires do
		local rate = f.spec.Rates[level]
		assert(f.emitter.Rate == rate and f.emitter.Enabled == (rate > 0), f.part.Name .. " at graphics " .. level)
	end
end
graded.reducedCameraMotion = true
settings.apply(graded)
for _, f in fires do assert(not f.emitter.Enabled, f.part.Name .. " keeps burning with reduced motion") end
-- From 250 studs away the sky columns still burn; the walkway effects (180 studs) are off.
graded.reducedCameraMotion = false
graded.graphics = 3
root.CFrame = CFrame.new(floorFire.Position + Vector3.new(0, 3, 250))
settings.apply(graded)
assert(fx["Lava CanyonSkyFire1"].ZoneParticle.Enabled and not floorFire.ZoneParticle.Enabled, "sky fire shows from farther away")
-- Grassland tiki torches (Config.ZoneTorchFire): one flame box on each torch's bowl with the source's flame and
-- smoke, rated per graphics level; with reduced motion the flame stays, calm (a share of its rate, no spin), and
-- the smoke stops; PointLights on a few torches only, none at low graphics, never casting shadows.
local TORCH = require(game.ReplicatedStorage.Shared.Config).ZoneTorchFire
local grass
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Grassland" then grass = z end end
local torchFolder = grass.ImportedStaticVisuals.TikiTorches
local flames, smokes, lights = {}, {}, {}
for _, torch in torchFolder:GetChildren() do
	local box = fx:FindFirstChild(torch.Name .. "Flame") :: BasePart
	assert(box and box.Transparency == 1 and not box.CanCollide and not box.CanTouch and not box.CanQuery, torch.Name .. " flame box")
	assert((box.Position - torch:GetAttribute("FlameAt")).Magnitude < 0.01, torch.Name .. " flame sits on the bowl")
	for _, e in box:GetChildren() do
		if e:IsA("ParticleEmitter") then
			assert(e:GetAttribute("SourceModelId") == TORCH.Source and e.ZOffset == 0 and e.SpreadAngle == Vector2.zero and e.Acceleration == Vector3.zero, torch.Name .. " emitter")
			if e.Texture == TORCH.Emitters[1].Texture then table.insert(flames, e) elseif e.Texture == TORCH.Emitters[2].Texture then table.insert(smokes, e) end
		elseif e:IsA("PointLight") then
			assert(not e.Shadows and e.Range <= 8, torch.Name .. " light")
			table.insert(lights, e)
		end
	end
end
assert(#flames == 18 and #smokes == 18 and #lights == 18, "flame, smoke and a light slot per torch")
local function lit()
	local n = 0
	for _, l in lights do if l.Enabled then n += 1 end end
	return n
end
root.CFrame = CFrame.new(grass.Floor.Position + Vector3.new(0, 3, 0))
local torchAlive = { 0, 0, 0 }
for level = 1, 3 do
	graded.graphics = level
	graded.reducedCameraMotion = false
	settings.apply(graded)
	for _, e in flames do assert(e.Enabled and e.Rate == TORCH.Emitters[1].Rates[level] and e.RotSpeed.Max > 0, "flame at graphics " .. level) end
	for _, e in smokes do assert(e.Rate == TORCH.Emitters[2].Rates[level] and e.Enabled == (e.Rate > 0), "smoke at graphics " .. level) end
	assert(lit() == ({ 0, 4, 6 })[level], "lights at graphics " .. level .. ": " .. lit())
	for _, spec in TORCH.Emitters do torchAlive[level] += 18 * spec.Rates[level] * spec.Life[2] end
end
assert(torchAlive[3] <= 1000, "torch budget")
print(("Tiki torch budget per graphics level: at most %d / %d / %d particles alive, %d / %d / %d lights"):format(torchAlive[1], torchAlive[2], torchAlive[3], 0, 4, 6))
graded.reducedCameraMotion = true
settings.apply(graded)
for _, e in flames do assert(e.Enabled and math.abs(e.Rate - TORCH.Emitters[1].Rates[3] * TORCH.Emitters[1].Calm) < 1e-3 and e.RotSpeed.Max == 0, "calm flame with reduced motion") end
for _, e in smokes do assert(not e.Enabled, "no smoke with reduced motion") end
assert(lit() == 6, "static lights stay with reduced motion")
graded.reducedCameraMotion = false
root.CFrame = CFrame.new(grass.Floor.Position + Vector3.new(0, 3, -300))
settings.apply(graded)
for _, e in flames do assert(not e.Enabled, "far torches go out") end
assert(lit() == 0, "far lights off")
-- Cloud Kingdom: the three old pairs of distant emitters are replaced by one local storm.
local storm = require(game.ReplicatedStorage.Shared.Config).ZoneLightning
local cloud = workspace:WaitForChild("LocalCloudLightning", 5)
local mist, fog = cloud.Mist, cloud.Drift.ParticleEmitter
assert(mist.Size.X == 2 * HW and mist.Size.Z == 70 and mist.Texture.Texture == storm.FogTexture)
assert(mist.Position.Y < 1.2 and cloud.Drift.Position.Y < 1.6)
for _, key in fog.Squash.Keypoints do
	assert(key.Value + key.Envelope < 0, "fog must stay wider than it is tall throughout its lifetime")
end
local bolts, surfaces = {}, 0
for _, item in cloud:GetDescendants() do
	if item:IsA("BasePart") then
		assert(item.Anchored and not item.CanCollide and not item.CanTouch and not item.CanQuery)
		assert(math.abs(item.Position.Z - mist.Position.Z) + item.Size.Z / 2 <= 35)
	elseif item:IsA("Beam") then
		assert(item.Segments == 1 and item.Brightness <= 1 and item.Width0 <= 0.5)
		table.insert(bolts, item)
	elseif item:IsA("ParticleEmitter") and item ~= fog then
		assert(not item.Enabled and item.Rate == 0 and item.Lifetime.Max <= 1 and item.Brightness <= 1)
		if item:GetAttribute("SourceModelId") == storm.Surface then
			assert(item.Texture == storm.ArcTexture and item.Parent.Size.Z == 66)
			surfaces += 1
		else
			assert(item:GetAttribute("SourceModelId") == storm.Strike and item.Lifetime.Max < storm.MinInterval)
		end
	end
	assert(not item:IsA("Light"))
end
assert(#bolts == 48 and surfaces == 5 and storm.MinInterval > 1 / 3)
local onlyCloud = OverlapParams.new()
onlyCloud.FilterType, onlyCloud.FilterDescendantsInstances = Enum.RaycastFilterType.Include, {cloud}
assert(#workspace:GetPartBoundsInBox(mist.CFrame, Vector3.new(2 * HW + 6, 150, 70), onlyCloud) == 0)
local cloudRays = RaycastParams.new()
cloudRays.FilterType, cloudRays.FilterDescendantsInstances = Enum.RaycastFilterType.Include, {cloud}
for _, x in {-(HW - 1), 0, HW - 1} do
	assert(not workspace:Raycast(mist.Position + Vector3.new(x, 0, 34), -68 * Vector3.zAxis, cloudRays))
	assert(not workspace:Raycast(mist.Position + Vector3.new(x, 70, 0), -72 * Vector3.yAxis, cloudRays))
end
root.CFrame = CFrame.new(mist.Position + 3 * Vector3.yAxis)
graded.reducedCameraMotion = false
local flashes = {}
local connection = bolts[1]:GetPropertyChangedSignal("Enabled"):Connect(function()
	if bolts[1].Enabled then table.insert(flashes, os.clock()) end
end)
for level, rate in {4, 8, 12} do
	graded.graphics = level
	settings.apply(graded)
	assert(fog.Enabled and fog.Rate == rate and fog.Lifetime.Max == 3)
	assert(storm.SurfaceCounts[level] == ({3, 6, 10})[level] and storm.Intervals[level] >= storm.MinInterval)
end
task.wait(3.2)
connection:Disconnect()
assert(#flashes >= 2, "storm should strike repeatedly")
for i = 3, #flashes do assert(flashes[i] - flashes[i - 2] > 1, "too many flashes") end
local bottom, top = math.huge, -math.huge
for _, b in bolts do
	for _, point in {b.Attachment0, b.Attachment1} do
		local pos = point.WorldPosition
		assert(math.abs(pos.Z - mist.Position.Z) <= 35 and math.abs(pos.X) < HW)
		bottom, top = math.min(bottom, pos.Y), math.max(top, pos.Y)
	end
end
assert(top > 60 and math.abs(bottom - 1.075) < 0.01, "sky to floor")
-- Interrupt a fresh pulse. Restoring motion must not replay the cancelled flash.
local deadline = os.clock() + 3
repeat task.wait() until not bolts[1].Enabled or os.clock() >= deadline
repeat task.wait() until bolts[1].Enabled or os.clock() >= deadline
assert(bolts[1].Enabled, "missing pulse")
graded.reducedCameraMotion = true
settings.apply(graded)
task.wait(0.07)
graded.reducedCameraMotion = false
settings.apply(graded)
task.wait(0.07)
assert(not bolts[1].Enabled, "old flash replayed on settings toggle")
graded.reducedCameraMotion = true
settings.apply(graded)
assert(not fog.Enabled and fog.Rate == 0 and mist.Texture.Transparency < 1)
task.wait(1)
for _, b in bolts do assert(not b.Enabled, "reduced motion stops lightning") end
root.CFrame = CFrame.new(mist.Position + Vector3.zAxis * 200)
graded.reducedCameraMotion = false
settings.apply(graded)
assert(not fog.Enabled and not bolts[1].Enabled, "far storm disabled")
local target = fx:FindFirstChild("Crystal CavesEffect") :: BasePart
root.CFrame = CFrame.new(target.Position + Vector3.new(0, -16, 0))
local changed = table.clone(old)
changed.graphics = 3
changed.reducedCameraMotion = false
settings.apply(changed)
task.wait(1.2)
assert(target.ZoneParticle.Enabled, "nearby effects should be on")
changed.reducedCameraMotion = true
settings.apply(changed)
assert(not target.ZoneParticle.Enabled, "reduced motion should disable effects")
changed.reducedCameraMotion = false
changed.graphics = 1
settings.apply(changed)
assert(not target.ZoneParticle.Enabled, "low graphics should disable effects")
-- Gold stars above the Golden Kingdom walkway: 20, noninteractive, high, spinning only when allowed.
local stars = workspace:WaitForChild("LocalZoneStars", 10)
local gold
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Golden Kingdom" then gold = z end end
assert(stars and #stars:GetChildren() == 20, "twenty stars")
for _, star in stars:GetChildren() do
	assert(star:IsA("BasePart") and star.Anchored and not star.CanCollide and not star.CanTouch and not star.CanQuery, star:GetFullName())
	assert(star.Position.Y >= 19 and math.abs(star.Position.X) <= HW - 2 and math.abs(star.Position.Z - gold.Floor.Position.Z) < gold.Floor.Size.Z / 2, star.Name .. " floats above the gold walkway")
end
local probe = stars:GetChildren()[1] :: BasePart
root.CFrame = CFrame.new(gold.Floor.Position + Vector3.new(0, 4, 0))
changed.graphics = 3
changed.reducedCameraMotion = false
settings.apply(changed)
local spinFrom = probe.CFrame
task.wait(0.4)
assert(not probe.CFrame:FuzzyEq(spinFrom), "stars spin nearby")
changed.reducedCameraMotion = true
settings.apply(changed)
task.wait(0.1)
spinFrom = probe.CFrame
task.wait(0.3)
assert(probe.CFrame == spinFrom, "reduced motion stops the stars")
changed.reducedCameraMotion = false
changed.graphics = 1
settings.apply(changed)
task.wait(0.1)
spinFrom = probe.CFrame
task.wait(0.3)
assert(probe.CFrame == spinFrom, "low graphics stops the stars")
settings.apply(old)
root.CFrame = prior
-- Black hole (Black Hole zone): the flat disc turns about the vertical, faster at higher graphics, nearby only, and
-- holds still under reduced motion; a faint stream of motes rises over it (capped rate), also off under reduced
-- motion. Nothing here collides, touches or queries, and the disc stays flat, in place and centred.
local Config = require(game.ReplicatedStorage.Shared.Config)
local holeZone
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Black Hole" then holeZone = z end end
local disc = holeZone.ImportedStaticVisuals:WaitForChild("BlackHole") :: BasePart
local flow = fx:FindFirstChild("BlackHoleFlow") :: BasePart
local motes = flow.ZoneParticle :: ParticleEmitter
assert(flow:IsA("BasePart") and flow.Anchored and not flow.CanCollide and not flow.CanTouch and not flow.CanQuery and flow.Transparency == 1, "flow box is noninteractive")
assert(motes.Rate <= 12 and motes.Lifetime.Max <= 8 and motes.EmissionDirection == Enum.NormalId.Top and motes.SpreadAngle == Vector2.zero and motes.Acceleration == Vector3.zero, "bounded upward flow")
assert(math.abs(flow.Position.X - disc.Position.X) < 1e-3 and math.abs(flow.Position.Z - disc.Position.Z) < 1e-3 and flow.Size.X <= disc.Size.X, "flow rises from the disc")
local hole = Config.ZoneBlackHole
assert(#hole.Spin == 3 and hole.Spin[1] > 0 and hole.Spin[1] < hole.Spin[2] and hole.Spin[2] < hole.Spin[3] and hole.Spin[3] <= 45, "slow spin scaled by graphics")
assert(#hole.Flow == 3 and hole.Flow[1] <= hole.Flow[2] and hole.Flow[2] <= hole.Flow[3], "flow scaled by graphics")
local discBase = disc.Position
root.CFrame = CFrame.new(discBase + Vector3.new(0, 4, 8))
local function turned(graphics: number, reduced: boolean): number
	changed.graphics = graphics
	changed.reducedCameraMotion = reduced
	settings.apply(changed)
	task.wait(0.15)
	local from = disc.CFrame
	task.wait(0.6)
	local delta = from:ToObjectSpace(disc.CFrame)
	local _, y = delta:ToEulerAnglesYXZ()
	return math.deg(math.abs(y))
end
local slow, fast = turned(1, false), turned(3, false)
assert(slow > 0.5 and fast > slow * 1.5, ("the disc spins, faster at higher graphics (%.2f then %.2f degrees)"):format(slow, fast))
assert(disc.CFrame.UpVector.Y > 0.99999 and (disc.Position - discBase).Magnitude < 1e-3 and disc.CFrame.RightVector.Y == 0, "spinning keeps the disc flat and centred")
assert(not disc.CanCollide and not disc.CanTouch and not disc.CanQuery and disc.Anchored, "the disc stays noninteractive")
changed.graphics = 3
changed.reducedCameraMotion = false
settings.apply(changed)
task.wait(1.2)
assert(motes.Enabled and motes.Rate == hole.Flow[3], "nearby the motes rise")
assert(turned(3, true) < 0.01, "reduced motion stops the disc")
assert(not motes.Enabled, "reduced motion stops the motes")
-- Far away it holds still too.
changed.reducedCameraMotion = false
settings.apply(changed)
root.CFrame = CFrame.new(discBase + Vector3.new(0, 4, hole.Distance + 40))
task.wait(0.2)
local farFrom = disc.CFrame
task.wait(0.4)
assert(disc.CFrame == farFrom, "a far-off black hole holds still")
settings.apply(old)
root.CFrame = prior
-- Celestial Realm: the three circles turn slowly about the vertical (neighbours in opposite directions) and stay
-- flat in place; the flying stars keep inside their bounds (above head height, below the wall top, inside the
-- white walls and the zone, emitter reach included), scale with graphics and hold still with their emitters off
-- under reduced motion or far away. Everything is local and noninteractive.
local cel = Config.ZoneCelestial
local depth = Config.ZoneDressing["Celestial Realm"].LightDepth
local celZone
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == cel.Theme then celZone = z end end
local cLo, cHi = celZone:GetAttribute("LocalLo"), celZone:GetAttribute("LocalHi")
local cMid, cSpan = Config.World.SafeLineZ - (cLo + cHi) / 2, cHi - cLo
local ZoneEffects = require(client.ZoneEffects)
local paths = ZoneEffects.celestialPaths()
assert(#paths == cel.Counts[3] and cel.Counts[1] < cel.Counts[2] and cel.Counts[2] < cel.Counts[3], "star counts scale with graphics")
local reach = math.max(1.69 * cel.Scale / 2, cel.TrailSpeed * 1 + 0.37 * cel.Scale / 2, cel.BallSize / 2)
local yLo, yHi = math.huge, -math.huge
for _, path in paths do
	for t = 0, 600, 0.2 do
		local q = ZoneEffects.celestialPoint(path, t, cMid, cSpan)
		yLo, yHi = math.min(yLo, q.Y), math.max(yHi, q.Y)
		assert(q.Y - reach > cel.HeadHeight and q.Y + reach < cel.WallTop and cel.WallTop == 14, ("star height %.2f at t=%.1f"):format(q.Y, t))
		assert(math.abs(q.X) + reach < HW - depth, ("star across %.2f"):format(q.X))
		assert(q.Z + reach < cMid + cSpan / 2 and q.Z - reach > cMid - cSpan / 2, ("star along %.2f"):format(q.Z))
	end
end
local starFolder = workspace:WaitForChild("LocalCelestialStars")
local stars = starFolder:GetChildren()
assert(#stars == cel.Counts[3], "one ball per star")
local budget = 0
for _, star in stars do
	assert(star:IsA("Part") and star.Anchored and not star.CanCollide and not star.CanTouch and not star.CanQuery and not star.CastShadow and star.Material == Enum.Material.Neon and star.Size.X <= cel.BallSize, star.Name .. " is a small noninteractive glow")
	local glow, trail = star:FindFirstChild("StarGlow") :: ParticleEmitter, star:FindFirstChild("StarTrail") :: ParticleEmitter
	assert(glow and trail and #star:GetChildren() == 2, star.Name .. " emitters")
	for _, e in { glow, trail } do
		assert(e.Texture == cel.Texture and e:GetAttribute("SourceModelId") == cel.Source and e.Acceleration == Vector3.zero and e.LightInfluence == 0, e:GetFullName() .. " source")
	end
	assert(glow.Speed.Max == 0 and glow.Lifetime.Max == 0.25 and glow.Size.Keypoints[#glow.Size.Keypoints].Value <= 1.69 * cel.Scale + 1e-3, "glow matches the source")
	assert(trail.Speed.Max == cel.TrailSpeed and trail.Lifetime.Max == 1 and trail.Size.Keypoints[1].Value <= 0.37 * cel.Scale + 1e-3, "trail matches the source")
end
for g = 1, 3 do budget = math.max(budget, cel.Counts[g] * (cel.CoreRates[g] * 0.25 + cel.TrailRates[g] * 1)) end
assert(budget <= 135, "live star particles within budget")
local circles = {}
for i = 1, 3 do table.insert(circles, celZone.ImportedStaticVisuals.CelestialCircles:WaitForChild("CelestialCircle" .. i) :: BasePart) end
local circleBase = {}
for i, c in circles do circleBase[i] = c.Position end
root.CFrame = CFrame.new(0, 4, cMid)
local function yawOf(c: BasePart): number
	return math.atan2(c.CFrame.XVector.Z, c.CFrame.XVector.X)
end
local function look(graphics: number, reduced: boolean)
	changed.graphics = graphics
	changed.reducedCameraMotion = reduced
	settings.apply(changed)
	task.wait(0.2)
	local from, at = {}, {}
	for i, c in circles do from[i] = yawOf(c) end
	for i, s in stars do at[i] = s.Position end
	task.wait(0.6)
	local turned, moved, shown, enabled = {}, 0, 0, 0
	for i, c in circles do
		local d = yawOf(c) - from[i]
		if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
		turned[i] = math.deg(d)
		assert(math.abs(c.CFrame.ZVector.Y) > 0.99999 and (c.Position - circleBase[i]).Magnitude < 1e-3, c.Name .. " stays flat and in place")
		assert(c.Anchored and not c.CanCollide and not c.CanTouch and not c.CanQuery, c.Name .. " stays noninteractive")
	end
	for i, s in stars do
		if s.Transparency < 1 then shown += 1 end
		if (s.Position - at[i]).Magnitude > 0.01 then moved += 1 end
		for _, e in s:GetChildren() do if (e :: ParticleEmitter).Enabled then enabled += 1 end end
		assert(s.Position.Y - reach > cel.HeadHeight and s.Position.Y + reach < cel.WallTop and math.abs(s.Position.X) + reach < HW - depth, s.Name .. " in bounds live")
	end
	return turned, moved, shown, enabled
end
local turned, moved, shown, enabled = look(3, false)
-- 0.6 s at CircleSpin degrees per second, allowing for frame timing.
assert(math.abs(turned[1]) > 0.3 * 0.6 * cel.CircleSpin and math.abs(turned[1]) < 3 * 0.6 * cel.CircleSpin and turned[1] * turned[2] < 0 and turned[1] * turned[3] > 0, ("circles turn slowly, neighbours opposite (%.2f, %.2f, %.2f)"):format(turned[1], turned[2], turned[3]))
assert(shown == cel.Counts[3] and moved == shown and enabled == 2 * shown, ("graphics 3: %d shown, %d moving, %d emitters"):format(shown, moved, enabled))
local _, moved1, shown1, enabled1 = look(1, false)
assert(shown1 == cel.Counts[1] and moved1 == shown1 and enabled1 == shown1 and (stars[1] :: any).StarTrail.Rate == cel.TrailRates[1], ("graphics 1: %d shown, %d emitters"):format(shown1, enabled1))
local _, _, shown2, enabled2 = look(2, false)
assert(shown2 == cel.Counts[2] and enabled2 == 2 * shown2, ("graphics 2: %d shown, %d emitters"):format(shown2, enabled2))
turned, moved, shown, enabled = look(3, true)
assert(math.abs(turned[1]) < 1e-3 and math.abs(turned[2]) < 1e-3 and moved == 0 and enabled == 0 and shown == cel.Counts[3], "reduced motion: circles and stars hold still, emitters off, static stars stay")
changed.reducedCameraMotion = false
settings.apply(changed)
root.CFrame = CFrame.new(0, 4, cMid + cel.Distance + 40)
task.wait(0.3)
local farCircle, farStar = circles[1].CFrame, stars[1].Position
task.wait(0.4)
assert(circles[1].CFrame == farCircle and stars[1].Position == farStar and not (stars[1] :: any).StarGlow.Enabled, "far away the zone holds still")
settings.apply(old)
root.CFrame = prior
print(("Celestial Realm: stars %.2f-%.2f (reach %.2f, head %d, wall top %d), budget %d live particles"):format(yLo, yHi, reach, cel.HeadHeight, cel.WallTop, budget))
-- Dimensional Rift: the glitch air (streaks, noise along both inner skins, pixel bursts) stays between the floor and the
-- wall top, inside the skins and the zone, particle reach included; rates follow graphics within the live budget; a
-- slice coming back and a burst are the only sudden bright changes and never more than FlashCap in any second; the
-- surfaces scroll and the slices and ghosts jitter, and reduced motion or distance holds everything still and stops
-- the particles (a calm, static glitch look). Everything is local and noninteractive.
do
	local G = Config.ZoneGlitch
	local rd = Config.ZoneDressing[G.Theme]
	local GlitchMotion = require(client.GlitchMotion)
	local riftZone
	for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == G.Theme then riftZone = z end end
	local rLo, rHi = riftZone:GetAttribute("LocalLo"), riftZone:GetAttribute("LocalHi")
	local rMid, rSpan = Config.World.SafeLineZ - (rLo + rHi) / 2, rHi - rLo
	local inner = Config.World.AlleyWidth / 2 - rd.SkinDepth
	local glitch = workspace:WaitForChild("LocalGlitch")
	assert(#glitch:GetChildren() == 4, "streaks, two noise boxes and the burst point")
	local function within(part: BasePart, reach: number, what: string, up: number?)
		local lo, hi = part.Position - part.Size / 2, part.Position + part.Size / 2
		local reachY = up or reach
		assert(part.Orientation == Vector3.zero, what .. " unrotated")
		assert(lo.Y - reachY >= 1.04 and hi.Y + reachY <= 14, ("%s between the floor and the wall top (%.2f-%.2f)"):format(what, lo.Y - reachY, hi.Y + reachY))
		assert(lo.X - reach >= -inner and hi.X + reach <= inner, what .. " inside the glitch skins")
		assert(lo.Z - reach >= rMid - rSpan / 2 - 1e-3 and hi.Z + reach <= rMid + rSpan / 2 + 1e-3, what .. " inside the zone")
	end
	local emitters = {}
	for _, part in glitch:GetChildren() do
		assert(part:IsA("BasePart") and part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery and part.Transparency == 1, part.Name .. " is an invisible noninteractive carrier")
		for _, e in part:GetChildren() do
			assert(e:IsA("ParticleEmitter") and not e.LockedToPart and e.Acceleration == Vector3.zero and e.ZOffset == 0 and e.LightInfluence == 0, e:GetFullName() .. " frame")
			table.insert(emitters, e)
		end
	end
	local streakBox, streaks = glitch.GlitchStreaks :: BasePart, (glitch.GlitchStreaks :: any).Streaks :: ParticleEmitter
	assert(streaks.Texture == G.StreakTexture and streaks:GetAttribute("SourceModelId") == "13233898728" and streaks.Speed.Max == 0, "streaks from ERROR_GLITCH")
	-- Facing the camera with world up, the (negative) squash widens a streak sideways but never makes it taller.
	assert(streaks.Orientation == Enum.ParticleOrientation.FacingCameraWorldUp and G.StreakSquash <= 0, "streaks stay upright")
	within(streakBox, G.StreakSize * (1 + math.abs(G.StreakSquash)) / 2, "streak box", G.StreakSize / 2)
	-- Never fully opaque, never white, and fading in and out over at least a tenth of a second.
	local tk = streaks.Transparency.Keypoints
	assert(tk[1].Value == 1 and tk[#tk].Value == 1 and tk[2].Time * G.StreakLife[1] >= 0.1 and (1 - tk[#tk - 1].Time) * G.StreakLife[1] >= 0.1, "streaks fade")
	for _, k in tk do assert(k.Value >= 0.35 - 1e-3, "streaks stay translucent") end
	for _, side in { -1, 1 } do
		local box = glitch:FindFirstChild("GlitchNoise" .. side) :: BasePart
		local noise = box and box:FindFirstChild("Noise") :: ParticleEmitter
		assert(noise and noise.Texture == G.NoiseTexture and noise:GetAttribute("SourceModelId") == "10947935377" and noise.Speed.Max == 0, "noise from Glitch Effect")
		within(box, G.NoiseSize / 2, "noise box " .. side)
	end
	local burst = glitch.GlitchPixels :: BasePart
	local pixels = {}
	for _, e in burst:GetChildren() do
		local pe = e :: ParticleEmitter
		assert(pe.Texture == G.PixelTexture and pe:GetAttribute("SourceModelId") == "13435646872" and pe.Rate == 0 and pe.Drag == G.PixelDrag and math.abs(pe.Speed.Max - G.PixelSpeed[2]) < 1e-4 and math.abs(pe.Lifetime.Max - G.PixelLife[2]) < 1e-4, pe.Name .. " from Glitch Particles")
		local c = pe.Color.Keypoints[1].Value
		assert(not (c.R > 0.9 and c.G > 0.9 and c.B > 0.9) and not (c.R < 0.1 and c.G < 0.1 and c.B < 0.1), pe.Name .. " is neither white nor black")
		table.insert(pixels, pe)
	end
	assert(#pixels == #G.PixelColors and #pixels == 7, "seven pixel colours (white and black dropped)")
	-- Bursts land between BurstBottom and BurstTop, within BurstHalfWidth, and drag keeps each pixel within its reach.
	local reach = ZoneEffects.glitchPixelReach()
	assert(G.BurstBottom - reach >= 1.04 and G.BurstTop + reach <= 14 and G.BurstHalfWidth + reach <= inner and reach < 3, ("pixel reach %.2f"):format(reach))
	-- The looks come from Config: every emitter's transparency keypoints, colour and light emission.
	local function sameSequence(seq: NumberSequence, points: { { number } }, what: string)
		assert(#seq.Keypoints == #points, what .. " keypoints")
		for i, k in seq.Keypoints do assert(math.abs(k.Time - points[i][1]) < 1e-4 and math.abs(k.Value - points[i][2]) < 1e-4, what .. " keypoint " .. i) end
	end
	local function sameColour(c: Color3, want: Color3): boolean
		return math.abs(c.R - want.R) + math.abs(c.G - want.G) + math.abs(c.B - want.B) < 0.01
	end
	sameSequence(streaks.Transparency, G.StreakTransparency, "streak transparency")
	assert(sameColour(streaks.Color.Keypoints[1].Value, G.StreakColor) and math.abs(streaks.LightEmission - G.StreakLightEmission) < 1e-4, "streak look from Config")
	for _, side in { -1, 1 } do
		local box = (glitch :: any)["GlitchNoise" .. side] :: BasePart
		local noise = (box :: any).Noise :: ParticleEmitter
		assert(math.abs(box.Size.X - G.NoiseDepth) < 1e-4, "noise box depth from Config")
		sameSequence(noise.Transparency, G.NoiseTransparency, "noise transparency")
		assert(sameColour(noise.Color.Keypoints[1].Value, G.NoiseColor) and math.abs(noise.LightEmission - G.NoiseLightEmission) < 1e-4, "noise look from Config")
	end
	for i, pe in pixels do
		sameSequence(pe.Transparency, G.PixelTransparency, pe.Name .. " transparency")
		assert(math.abs(pe.LightEmission - G.PixelLightEmission) < 1e-4, pe.Name .. " light emission from Config")
		local found = false
		for _, c in G.PixelColors do found = found or sameColour(pe.Color.Keypoints[1].Value, c) end
		assert(found, pe.Name .. " colour from Config")
	end
	-- Conservative peak of live particles (ZoneEffects.glitchPeak), recomputed here from the emitters' own settings:
	-- each continuous emitter ceil(rate x longest life) + 1, and floor(PixelLife[2] x BurstRates) + 1 overlapping bursts.
	local budgets = {}
	for g = 1, 3 do
		budgets[g] = ZoneEffects.glitchPeak(g)
		local bursts = math.floor(G.PixelLife[2] * G.BurstRates[g] + 1e-9) + 1
		local own = (math.ceil(G.StreakRates[g] * streaks.Lifetime.Max - 1e-4) + 1) + 2 * (math.ceil(G.NoiseRates[g] * G.NoiseLife[2] - 1e-4) + 1) + bursts * G.BurstSize[g]
		assert(budgets[g] == own, ("peak at graphics %d: %d vs %d"):format(g, budgets[g], own))
	end
	assert(budgets[1] == 18 and budgets[2] == 31 and budgets[3] == 65, ("glitch peak %d / %d / %d"):format(budgets[1], budgets[2], budgets[3]))
	-- Live: the slices and panels the server built, and the scrolling layers.
	local visuals = riftZone.ImportedStaticVisuals
	local slices, panels = visuals.GlitchSlices, visuals.GlitchPanels
	local textures = {}
	for _, part in visuals.GlitchSkins:GetChildren() do
		for _, t in part:GetChildren() do if t:IsA("Texture") then table.insert(textures, t) end end
	end
	assert(#textures == 2 * #visuals.GlitchSkins:GetChildren(), "two layers on every skin")
	local function snapshot()
		local at, offsets, ghosts = {}, {}, {}
		for _, s in slices:GetChildren() do at[s.Name] = (s :: BasePart).Position end
		for i, t in textures do offsets[i] = t.OffsetStudsU end
		for _, set in panels:GetChildren() do ghosts[set.Name] = (set :: any).Ghost1.Position end
		return at, offsets, ghosts
	end
	local function shownCounts(): (number, number, number)
		local wall, floor, sets = 0, 0, 0
		for _, s in slices:GetChildren() do
			local index = tonumber(string.match(s.Name, "%d+$")) :: number
			local wallSlice = string.match(s.Name, "^WallSlice") ~= nil
			local limit = if wallSlice then G.SliceShown[state.graphics] else G.FloorSliceShown[state.graphics]
			-- Past the graphics share a slice stays hidden; within it, visible or briefly blinked off.
			if index > limit then assert((s :: BasePart).Transparency == 1, s.Name .. " hidden at this graphics level") elseif wallSlice then wall += 1 else floor += 1 end
		end
		for _, set in panels:GetChildren() do if (set :: any).Panel.Transparency < 1 then sets += 1 end end
		return wall, floor, sets
	end
	root.CFrame = CFrame.new(0, 4, rMid)
	local function rift(graphics: number, reduced: boolean)
		changed.graphics = graphics
		changed.reducedCameraMotion = reduced
		settings.apply(changed)
		task.wait(0.3)
	end
	for g = 1, 3 do
		rift(g, false)
		assert(streaks.Rate == G.StreakRates[g] and streaks.Enabled, "streak rate at graphics " .. g)
		for _, side in { -1, 1 } do
			local noise = (glitch :: any)["GlitchNoise" .. side].Noise :: ParticleEmitter
			assert(noise.Rate == G.NoiseRates[g] and noise.Enabled, "noise rate at graphics " .. g)
		end
		local wall, floor, sets = shownCounts()
		assert(wall == G.SliceShown[g] and floor == G.FloorSliceShown[g] and sets == G.PanelShown[g], ("graphics %d: %d wall slices, %d floor slices, %d panels"):format(g, wall, floor, sets))
		local at, offsets = snapshot()
		task.wait(1)
		local at2, offsets2 = snapshot()
		local moved, scrolled = 0, 0
		for name, p in at do if (at2[name] - p).Magnitude > 1e-3 then moved += 1 end end
		for i, o in offsets do if o ~= offsets2[i] then scrolled += 1 end end
		assert(moved > 0 and scrolled == #textures, ("graphics %d: %d slices jittered, %d of %d layers scrolled"):format(g, moved, scrolled, #textures))
	end
	-- The flash cap over a few seconds at the busiest level: no rolling second holds more than FlashCap sudden changes.
	local from = os.clock()
	task.wait(4)
	local flashes = {}
	for _, t in GlitchMotion.flashLog() do if t >= from then table.insert(flashes, t) end end
	local worst = 0
	for i, t in flashes do
		local n = 0
		for j = i, #flashes do if flashes[j] - t < 1 then n += 1 end end
		worst = math.max(worst, n)
	end
	assert(#flashes > 0 and worst <= G.FlashCap and G.FlashCap <= 3, ("%d flashes in 4 s, at most %d in a second"):format(#flashes, worst))
	-- The peak's burst assumption holds live: bursts at least 1 / BurstRates apart, and the pixels of the bursts alive at
	-- any moment (fired within PixelLife[2] of each other) never exceed its burst share.
	local bursts = {}
	for _, b in ZoneEffects.glitchBurstLog() do if b.at >= from then table.insert(bursts, b) end end
	local burstShare = (math.floor(G.PixelLife[2] * G.BurstRates[3] + 1e-9) + 1) * G.BurstSize[3]
	local worstPixels = 0
	for i, b in bursts do
		assert(b.size == G.BurstSize[3], "burst size at graphics 3")
		if i > 1 then assert(b.at - bursts[i - 1].at >= 1 / G.BurstRates[3] - 0.02, ("bursts %.3f s apart"):format(b.at - bursts[i - 1].at)) end
		local alive = 0
		for j = 1, i do if b.at - bursts[j].at < G.PixelLife[2] then alive += bursts[j].size end end
		worstPixels = math.max(worstPixels, alive)
	end
	assert(#bursts > 0 and worstPixels <= burstShare, ("%d bursts, at most %d pixels alive (share %d)"):format(#bursts, worstPixels, burstShare))
	-- Every slice and panel part stays in its bounds while it jitters.
	for _, s in slices:GetChildren() do
		local b = s :: BasePart
		assert(b.Position.Y - b.Size.Y / 2 >= 1.04 and b.Position.Y + b.Size.Y / 2 <= 14 and math.abs(b.Position.X) + b.Size.X / 2 <= inner + 1e-3, b.Name .. " in bounds live")
	end
	for _, set in panels:GetChildren() do
		for _, part in set:GetChildren() do
			local b = part :: BasePart
			assert(b.Position.Y - b.Size.Y / 2 >= rd.PanelBottom - 1e-3 and b.Position.Y + b.Size.Y / 2 <= rd.PanelTop + 1e-3 and math.abs(b.Position.X) + b.Size.X / 2 <= rd.PanelReach + 1e-3, b:GetFullName() .. " in bounds live")
		end
	end
	-- Reduced motion: nothing scrolls, jitters, blinks or bursts; every shown slice is on (a calm, static look).
	rift(3, true)
	local at, offsets, ghosts = snapshot()
	local quietFrom = os.clock()
	task.wait(1)
	local at2, offsets2, ghosts2 = snapshot()
	for name, p in at do assert(at2[name] == p, name .. " holds still under reduced motion") end
	for i, o in offsets do assert(offsets2[i] == o, "layers hold still under reduced motion") end
	for name, p in ghosts do assert(ghosts2[name] == p, name .. " ghost holds still under reduced motion") end
	for _, e in emitters do assert(not e.Enabled, e:GetFullName() .. " off under reduced motion") end
	for _, t in GlitchMotion.flashLog() do assert(t < quietFrom, "no flashes under reduced motion") end
	for i = 1, rd.WallSlices do assert(math.abs((slices :: any)["WallSlice" .. i].Transparency - rd.SliceTransparency) < 1e-4, "every shown slice is on under reduced motion") end
	-- The jitter ranges come from Config: from the base places reduced motion restored, floor strips move at most
	-- FloorJitter across and FloorJitterAlong along, and each ghost lands GhostShift x PanelSplit to its own side.
	local bases = at
	rift(3, false)
	local ghostsSeen = 0
	for _ = 1, 8 do
		task.wait(0.2)
		for i = 1, rd.FloorSlices do
			local s = (slices :: any)["FloorSlice" .. i] :: BasePart
			local b = bases[s.Name]
			assert(math.abs(s.Position.X - b.X) <= G.FloorJitter + 1e-3 and math.abs(s.Position.Z - b.Z) <= G.FloorJitterAlong + 1e-3 and s.Position.Y == b.Y, s.Name .. " jitter within Config")
		end
		for _, set in panels:GetChildren() do
			local panel = (set :: any).Panel :: BasePart
			for g = 1, #rd.GhostColors do
				local ghost = (set :: any)["Ghost" .. g] :: BasePart
				local dx = (ghost.Position.X - panel.Position.X) * (if g == 1 then -1 else 1)
				if math.abs(dx - rd.PanelSplit) > 1e-3 then ghostsSeen += 1 end
				assert(dx >= G.GhostShift[1] * rd.PanelSplit - 1e-3 and dx <= G.GhostShift[2] * rd.PanelSplit + 1e-3 and math.abs(ghost.Position.Y - panel.Position.Y) <= rd.PanelSplit + 1e-3, ghost:GetFullName() .. " shift within Config")
			end
		end
	end
	assert(ghostsSeen > 0, "ghosts moved")
	-- Far away the zone pauses and its particles stop.
	root.CFrame = CFrame.new(0, 4, rMid + G.Distance + 40)
	task.wait(0.3)
	local farAt, farOffsets = snapshot()
	task.wait(0.5)
	local farAt2, farOffsets2 = snapshot()
	for name, p in farAt do assert(farAt2[name] == p, name .. " holds still far away") end
	for i, o in farOffsets do assert(farOffsets2[i] == o, "layers hold still far away") end
	assert(not streaks.Enabled, "far away the glitch particles stop")
	settings.apply(old)
	root.CFrame = prior
	print(("Dimensional Rift: peak %d / %d / %d live particles, %d flashes in 4 s (at most %d a second), %d bursts (at most %d pixels alive), pixel reach %.2f"):format(budgets[1], budgets[2], budgets[3], #flashes, worst, #bursts, worstPixels, reach))
end
-- Infinity Realm: the Golden Of The Void centrepiece turns slowly about the vertical through its drawn centre, faster at
-- higher graphics, still at graphics 1, under reduced motion and far away; its gold rays (one point at the centre, the
-- source's ray texture, fading in, locked in place) scale with graphics and stay calm (a share of the rate, no spin) under
-- reduced motion; everything stays noninteractive and high over the walkway.
do
	local V = Config.ZoneVoid
	local infZone
	for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == V.Theme then infZone = z end end
	local void = infZone.ImportedStaticVisuals:WaitForChild("VoidCentrepieces"):WaitForChild("Void1") :: Model
	local centre = void:GetAttribute("SpinCentre") :: Vector3
	local rayPart = fx:FindFirstChild("VoidRays1") :: BasePart
	local rays = rayPart.ZoneParticle :: ParticleEmitter
	assert(rayPart.Anchored and not rayPart.CanCollide and not rayPart.CanTouch and not rayPart.CanQuery and rayPart.Transparency == 1 and (rayPart.Position - centre).Magnitude < 1e-3, "the ray point sits at the centrepiece's centre")
	assert(rays.Texture == V.RayTexture and rays:GetAttribute("SourceModelId") == "11399290832" and rays.LockedToPart and rays.Speed.Max == 0 and rays.Acceleration == Vector3.zero, "rays from the source, in place")
	assert(rays.Size.Keypoints[1].Value == V.RaySize and rays.Transparency.Keypoints[1].Value == 1 and rays.Transparency.Keypoints[2].Time >= 0.2, "rays fade in, never pop in")
	assert(centre.Y - V.RaySize / 2 >= Config.ZoneDressing[V.Theme].Voids[1].Bottom, "rays stay above the centrepiece's bottom")
	assert(V.Spin[1] == 0 and V.Spin[2] > 0 and V.Spin[3] > V.Spin[2] and V.Spin[3] <= 10, "slow spin scaled by graphics")
	assert(V.RayRates[1] < V.RayRates[2] and V.RayRates[2] < V.RayRates[3] and V.RayRates[3] * V.RayLife[2] + 1 <= 24, "ray rate scaled by graphics, at most 24 alive")
	local partsOf = {}
	for _, d in void:GetDescendants() do if d:IsA("BasePart") then table.insert(partsOf, d) end end
	local function spinOf(graphics: number, reduced: boolean): number
		changed.graphics = graphics
		changed.reducedCameraMotion = reduced
		settings.apply(changed)
		task.wait(0.15)
		local from = partsOf[1].CFrame
		task.wait(0.8)
		local _, y = from:ToObjectSpace(partsOf[1].CFrame):ToEulerAnglesYXZ()
		return math.deg(math.abs(y))
	end
	root.CFrame = CFrame.new(0, 4, centre.Z + 20)
	assert(spinOf(1, false) < 0.01, "graphics 1 holds the centrepiece still")
	local mid, fast = spinOf(2, false), spinOf(3, false)
	assert(mid > 0.5 and fast > mid * 1.2 and fast < V.Spin[3] * 2, ("the centrepiece turns slowly, faster at higher graphics (%.2f then %.2f degrees)"):format(mid, fast))
	for _, part in partsOf do
		assert(part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery, part:GetFullName() .. " stays noninteractive")
		assert(part.Position.Y > 40 and math.abs(part.Position.X) < 0.05 and math.abs(part.Position.Z - centre.Z) < 0.05, part:GetFullName() .. " turns in place, high up")
	end
	task.wait(1.2)
	assert(rays.Enabled and rays.Rate == V.RayRates[3] and rays.RotSpeed.Max == V.RaySpin, "nearby the rays shine at full rate")
	changed.graphics = 1
	settings.apply(changed)
	task.wait(1.2)
	assert(rays.Enabled and rays.Rate == V.RayRates[1], "low graphics, fewer rays")
	assert(spinOf(3, true) < 0.01, "reduced motion stops the centrepiece")
	task.wait(1.2)
	assert(rays.Enabled and rays.Rate == V.RayRates[3] * V.RayCalm and rays.RotSpeed.Max == 0, "reduced motion keeps the rays calm")
	changed.reducedCameraMotion = false
	settings.apply(changed)
	root.CFrame = CFrame.new(0, 4, centre.Z + V.Distance + 40)
	task.wait(1.2)
	local farFrom = partsOf[1].CFrame
	task.wait(0.4)
	assert(partsOf[1].CFrame == farFrom and not rays.Enabled, "far away the centrepiece holds still and the rays stop")
	settings.apply(old)
	root.CFrame = prior
end
print("ZoneEffects bounded geometry, stars and motion/graphics PASS")
