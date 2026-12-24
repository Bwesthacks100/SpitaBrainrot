--!strict
-- Client spec (ASK-47 review): repeated grade and look changes leave exactly one belt texture and one set of effects
-- on a station. Run in a live client (eval_client_runtime, inside task.spawn): require(<this module>)() -> checks, or an
-- error naming the first failure. It changes attributes and the Visual LOCALLY on an empty base's treadmill (Base 8)
-- and restores them; the server's copy is untouched. ASK-51 adds each look's emitters, outline and light, and the
-- graphics 1 and reduced-motion states (it points the camera at the station for those and restores it).
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local function count(model: Instance, name: string, class: string): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d.Name == name and d:IsA(class) then
			n += 1
		end
	end
	return n
end

local st = workspace:WaitForChild("Bases"):WaitForChild("Base8"):WaitForChild("Training"):WaitForChild("Treadmill") :: Model
task.wait(1) -- TrainingFx dresses stations as they replicate
check(count(st, "TrainingBelt", "Texture") == 1, "one belt texture to start")
local grade0, look0 = st:GetAttribute("Grade"), st:GetAttribute("Look")

-- Grade changes on the same Visual (T1 -> T2 -> ... -> T5 and back).
for round = 1, 3 do
	for grade = 1, 5 do
		st:SetAttribute("Grade", grade)
		task.wait()
	end
	task.wait(0.1)
	check(count(st, "TrainingBelt", "Texture") == 1, "one belt texture after grade round " .. round)
end

-- Look changes: the Visual is replaced (as the server does at T6, T11, T16), with a grade change in the same frame.
for look = 2, 4 do
	local old = st:FindFirstChild("Visual") :: Model
	local copy = old:Clone()
	old:Destroy()
	st:SetAttribute("Look", look)
	st:SetAttribute("Grade", 1)
	copy.Parent = st
	task.wait(0.2)
	check(count(st, "TrainingBelt", "Texture") == 1, "one belt texture after look " .. look)
	local holders = 0
	for _, c in st:GetChildren() do
		if c.Name:match("^TrainingFx%d+$") then
			holders += 1
		end
	end
	check(holders == #Config.Training.Looks[look].Emitters, "one emitter holder per look emitter after look " .. look)
	-- ASK-51: one emitter per orbit point (or one), the outline only on look 3 and the light only on look 4.
	local spec = Config.Training.Looks[look]
	local want = 0
	for _, e in spec.Emitters do
		want += if e.Orbit then e.Orbit.Points else 1
	end
	local emitters = 0
	for _, d in st:GetDescendants() do
		emitters += if d:IsA("ParticleEmitter") then 1 else 0
	end
	check(emitters == want, "emitters for look " .. look)
	check((st:FindFirstChild("TrainingHighlight") ~= nil) == (spec.Highlight ~= nil), "outline only where the look has one (look " .. look .. ")")
	check((st:FindFirstChild("TrainingLight") ~= nil) == (spec.Light ~= nil), "light only where the look has one (look " .. look .. ")")
end

-- Graphics 1 shows no particles, outline or light; reduced motion stops the particles but keeps the static light.
-- Look 4 near the camera; ClientState is restored afterwards.
local ClientState = require(game:GetService("Players").LocalPlayer.PlayerScripts.Client.ClientState)
local cam = workspace.CurrentCamera
local camType, camCf = cam.CameraType, cam.CFrame
cam.CameraType = Enum.CameraType.Scriptable
cam.CFrame = CFrame.lookAt((st:FindFirstChild("Hitbox") :: BasePart).Position + Vector3.new(-15, 8, 0), (st:FindFirstChild("Hitbox") :: BasePart).Position)
local graphics0, reduced0 = ClientState.graphics, ClientState.reducedMotion
local function state(): (number, number, boolean)
	local on, total = 0, 0
	for _, d in st:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			total += 1
			on += if d.Enabled then 1 else 0
		end
	end
	local light = st:FindFirstChild("TrainingLight")
	local pl = light and light:FindFirstChildOfClass("PointLight")
	return on, total, pl ~= nil and pl.Enabled
end
ClientState.graphics, ClientState.reducedMotion = 3, false
task.wait(0.7)
local on, total, lit = state()
check(total > 0 and on == total and lit, "graphics 3 near: every emitter and the light on")
ClientState.graphics = 1
task.wait(0.7)
on, total, lit = state()
check(on == 0 and not lit, "graphics 1: no particles and no light")
ClientState.graphics, ClientState.reducedMotion = 3, true
task.wait(0.7)
on, total, lit = state()
check(on == 0 and lit, "reduced motion: particles stop, the light stays")
ClientState.graphics, ClientState.reducedMotion = graphics0, reduced0
cam.CameraType, cam.CFrame = camType, camCf

-- Review (ASK-51): the spit platform keeps its ASK-47 looks: glow colour, emitter count, Grade / 5 rate and no spin.
local plat = (st.Parent :: Instance):FindFirstChild("SpitPlatform") :: Model
local pGrade0, pLook0 = plat:GetAttribute("Grade"), plat:GetAttribute("Look")
for look = 1, 4 do
	local spec = Config.Training.PlatformLooks[look]
	plat:SetAttribute("Grade", 2)
	plat:SetAttribute("Look", look)
	plat:SetAttribute("Grade", 1)
	task.wait(0.2)
	local glow = plat:FindFirstChild("TrainingGlow") :: BasePart
	local want = Color3.new(0.12, 0.12, 0.16):Lerp(spec.Glow, 0.52)
	check(glow ~= nil and math.abs(glow.Color.R - want.R) + math.abs(glow.Color.G - want.G) + math.abs(glow.Color.B - want.B) < 0.02, "platform glow keeps its ASK-47 colour at look " .. look)
	local emitters = {}
	for _, d in plat:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			table.insert(emitters, d)
		end
	end
	check(#emitters == #spec.Emitters, "platform keeps its ASK-47 emitters at look " .. look)
	for _, e in emitters do
		check(e.RotSpeed.Max == 0 and e.LockedToPart, "platform particles neither spin nor orbit at look " .. look)
	end
	if spec.Emitters[1] then
		local first = (plat:FindFirstChild("TrainingFx1") :: BasePart):FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
		check(math.abs(first.Rate - spec.Emitters[1].Rates[ClientState.graphics] * 0.2) < 1e-6, "platform grade 1 rate is Grade / 5 at look " .. look)
	end
	check(plat:FindFirstChild("TrainingHighlight") == nil and plat:FindFirstChild("TrainingLight") == nil, "no treadmill outline or light on the platform")
end
plat:SetAttribute("Look", pLook0)
plat:SetAttribute("Grade", pGrade0)

st:SetAttribute("Grade", grade0)
st:SetAttribute("Look", look0)
task.wait(0.2)
check(count(st, "TrainingBelt", "Texture") == 1, "one belt texture after restoring")
print("TrainingFx client PASS: " .. checks .. " checks")
return checks
