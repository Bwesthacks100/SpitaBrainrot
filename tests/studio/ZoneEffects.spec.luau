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
		assert(emitter and emitter.Rate <= 16 and emitter.Lifetime.Max <= 10, "capped snow")
	else
		assert(emitter and emitter.Rate <= 8 and emitter.Lifetime.Max <= 1.5 and part.Position.Y > 14)
	end
	totalRate += emitter.Rate
end
assert(totalRate <= 96, "aggregate rate")
-- Snow Particles (Realistic) 243533538: one box over the Frozen Wasteland zone only, source texture and size.
local frozen
for _, z in workspace.Alley.Zones:GetChildren() do if z:GetAttribute("Theme") == "Frozen Wasteland" then frozen = z end end
local floor = frozen.Floor :: BasePart
local flakes = snow.ZoneParticle :: ParticleEmitter
assert(flakes:GetAttribute("SourceModelId") == "243533538" and flakes.Texture == "rbxassetid://99851851", "snow source")
assert(flakes.ShapeStyle == Enum.ParticleEmitterShapeStyle.Volume and flakes.Size.Keypoints[1].Value < 0.5, "snow shape")
assert(math.abs(snow.Position.Z - floor.Position.Z) < 0.01 and math.abs(snow.Size.Z - floor.Size.Z) < 0.01, "snow covers the zone's length")
assert(snow.Size.X <= 64 and snow.Position.Y - snow.Size.Y / 2 >= 0, "snow stays over the zone")
assert(not fx:FindFirstChild("Frozen WastelandEffect"), "the generic Frozen emitters are replaced")
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local prior = root.CFrame
root.CFrame = CFrame.new(snow.Position)
local graded = table.clone(old)
graded.reducedCameraMotion = false
for level, rate in { 4, 8, 16 } do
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
settings.apply(old)
root.CFrame = prior
print("ZoneEffects bounded geometry and motion/graphics PASS")
