--!strict
-- Live client: bounded, local-only effects respond to the existing graphics/motion controls.
local p = game.Players.LocalPlayer
local client = p.PlayerScripts.Client
local settings = require(client.SettingsApply)
local state = require(client.ClientState)
local old = table.clone(state.settings)
local fx = workspace:WaitForChild("LocalZoneEffects")
assert(#fx:GetChildren() == 28, "bounded source-derived zone emitters")
local totalRate = 0
for _, part in fx:GetChildren() do
	assert(part:IsA("BasePart") and not part.CanCollide and not part.CanTouch and not part.CanQuery)
	local emitter = part:FindFirstChildOfClass("ParticleEmitter")
	assert(emitter and emitter.Rate <= 8 and emitter.Lifetime.Max <= 1.5 and part.Position.Y > 14)
	totalRate += emitter.Rate
end
assert(totalRate <= 96, "aggregate rate")
local root = p.Character:WaitForChild("HumanoidRootPart") :: BasePart
local target = fx:FindFirstChild("Lava CanyonEffect") :: BasePart
assert(target.ZoneParticle.LightEmission == 1, "lava fire uses additive emission")
assert(target.ZoneParticle.Transparency.Keypoints[1].Value >= 0.4, "lava brightness is reduced")
local prior = root.CFrame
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
