--!strict
-- Live client: bounded, local-only effects respond to the existing graphics/motion controls.
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local old = table.clone(state.settings)
local fx = workspace:WaitForChild("LocalZoneEffects")
assert(#fx:GetChildren() == 27, "bounded source-derived zone emitters")
local snow = fx:FindFirstChild("Frozen WastelandSnow") :: BasePart
local totalRate = 0
for _, part in fx:GetChildren() do
	assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery)
	local emitter = part:FindFirstChildOfClass("ParticleEmitter")
	if part == snow then
		assert(emitter and emitter.Rate <= 48 and emitter.Lifetime.Max <= 10, "capped snow")
	else
		assert(emitter and emitter.Rate <= 8 and emitter.Lifetime.Max <= 1.5 and part.Position.Y > 14)
		totalRate += emitter.Rate
	end
end
-- The other 26 emitters stay within their earlier budget; the zone snow is capped separately above.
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
local target = fx:FindFirstChild("Lava CanyonEffect") :: BasePart
assert(target.ZoneParticle.LightEmission == 1, "lava fire uses additive emission")
assert(target.ZoneParticle.Transparency.Keypoints[1].Value >= 0.4, "lava brightness is reduced")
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
	assert(star.Position.Y >= 19 and math.abs(star.Position.X) <= 10 and math.abs(star.Position.Z - gold.Floor.Position.Z) < gold.Floor.Size.Z / 2, star.Name .. " floats above the gold walkway")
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
print("ZoneEffects bounded geometry, stars and motion/graphics PASS")
