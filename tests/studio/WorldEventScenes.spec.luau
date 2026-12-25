--!strict
-- Client spec (ASK-55): the Volcano and Alien plaza scenes (client/WorldEventScenes). Run in a live client
-- (eval_client_runtime, inside task.spawn): require(<this module>) -> checks, or an error naming the first failure.
-- It sets the WorldEvent attributes LOCALLY on this client (the server never sees them), walks each scene through
-- start, join mid-event, a late join, the end and the clean-up, and puts the attributes and settings back. Takes ~40 s.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local client = (Players.LocalPlayer :: any).PlayerScripts.Client
local Scenes = require(client.WorldEventScenes)
local state = require(client.ClientState)
local S = Config.WorldEventScenes
local V, A = S.Volcano, S.Alien
local UP = 1.5 -- WorldEventScenes: seconds the aliens float along the beam

local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end

local saved = { workspace:GetAttribute("WorldEvent"), workspace:GetAttribute("WorldEventName"), workspace:GetAttribute("WorldEventEnds") }
local oldGraphics, oldShake, oldReduced = state.graphics, state.shake, state.reducedMotion
local function setEvent(id: string?, left: number?)
	workspace:SetAttribute("WorldEventEnds", if left then workspace:GetServerTimeNow() + left else nil)
	workspace:SetAttribute("WorldEventName", id)
	workspace:SetAttribute("WorldEvent", id)
end
local function folders(): { Instance }
	local out = {}
	for _, c in workspace:GetChildren() do
		if c.Name == "SpitWorldEventScene" then
			table.insert(out, c)
		end
	end
	return out
end
local function allInert(f: Instance): boolean
	for _, d in f:GetDescendants() do
		if d:IsA("BasePart") and (not d.Anchored or d.CanCollide or d.CanQuery or d.CanTouch) then
			return false
		end
		if d:IsA("LuaSourceContainer") then
			return false
		end
	end
	return true
end
local function reset() -- immediate stop first: clearing the attribute alone starts the animated end
	local cur = Scenes.current()
	if cur then
		cur.stop(true)
	end
	setEvent(nil)
	task.wait(0.1)
end

local plaza = workspace.Lobby.Plaza :: Model
local blob = plaza:FindFirstChild("SpitBlob") :: BasePart
local floor = plaza:FindFirstChild("Floor") :: BasePart
local floorY = floor.Position.Y + floor.Size.X / 2
local green = blob.Color
local spray = blob:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
reset()
check(#folders() == 0, "no scene before an event")

-- Volcano: lava fountain, cone, emitters per graphics level, inert parts, light shake off when the setting is off.
state.graphics, state.shake, state.reducedMotion = 3, false, false
setEvent("volcano", 300)
local v = Scenes.current()
check(v ~= nil and v.id == "volcano" and v.phase == "erupting", "volcano scene starts")
check(#folders() == 1 and folders()[1]:GetAttribute("Event") == "volcano", "one scene folder, tagged")
check(blob.Color == V.FountainLava and not spray.Enabled, "the fountain turns to lava and its green spray stops")
local vf = folders()[1]
local vent = vf:FindFirstChild("Vent") :: BasePart
local lava = vent:FindFirstChild("Lava") :: ParticleEmitter
for n = 1, 3 do
	state.graphics = n
	if v and v.refresh then
		v.refresh()
	end
	check(lava.Rate == V.LavaRates[n] and (vent:FindFirstChild("Smoke") :: ParticleEmitter).Rate == V.SmokeRates[n], "rates for graphics " .. n)
end
check(vent:FindFirstChildOfClass("PointLight") ~= nil and #vent:GetChildren() >= 6, "glow, emitters and sounds on the vent")
local cone = vf:FindFirstChild("Cone") :: Model
check(cone ~= nil and #cone:GetChildren() == #V.ConeRadii + 1, "stepped cone plus rim")
task.wait(V.RiseSeconds + 0.3)
local rim = cone:FindFirstChild("Rim") :: BasePart
check(math.abs(rim.Position.Y - (floorY + V.ConeTop)) < 0.05, "the cone has risen to ConeTop")
check(allInert(vf) and Scenes.partCount() <= S.MaxParts, "volcano parts are inert and inside the budget")
task.wait(1.2) -- the first eruption pulse (1 s after the start) with shake off leaves the camera alone
local hum = (Players.LocalPlayer.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
check(hum.CameraOffset == Vector3.zero, "no shake with the shake setting off")

-- Shake on: a pulse near the vent offsets the camera; switching reduced motion on, or the shake setting off, mid-pulse
-- stops it on the next frame. The camera is parked 30 studs from the vent (Scriptable) and given back afterwards.
local cam = workspace.CurrentCamera :: Camera
local oldType, oldCf = cam.CameraType, cam.CFrame
cam.CameraType = Enum.CameraType.Scriptable
for _, toggle in { "reducedMotion", "shake" } do
	state.shake, state.reducedMotion = true, false
	cam.CFrame = CFrame.lookAt(vent.Position + Vector3.new(0, 0, -30), vent.Position)
	local pulse = (v :: any).pulse :: () -> ()
	pulse()
	task.wait(0.15)
	check(hum.CameraOffset.Magnitude > 0, "a pulse near the vent shakes the camera (before " .. toggle .. ")")
	if toggle == "reducedMotion" then
		state.reducedMotion = true
	else
		state.shake = false
	end
	task.wait(0.1)
	check(hum.CameraOffset == Vector3.zero, toggle .. " switched mid-pulse stops the shake at once")
	task.wait(V.ShakeSeconds)
end
state.shake, state.reducedMotion = false, false
cam.CameraType, cam.CFrame = oldType, oldCf

-- Volcano ends: fountain colours back at once, emitters off, folder gone after the sink.
setEvent(nil)
check(blob.Color == green and spray.Enabled, "fountain restored on the end")
check(not lava.Enabled, "emitters stop at the end")
task.wait(math.max(V.FadeSeconds, V.RiseSeconds) + 0.3)
check(#folders() == 0 and Scenes.partCount() == 0, "volcano scene destroyed")

-- Alien from the start: arrives, lands, beam on, AlienCounts[level] aliens standing on the floor.
state.graphics = 3
setEvent("alien", Config.Events.WorldDuration)
local a = Scenes.current()
check(a ~= nil and a.id == "alien" and a.phase == "arriving", "alien scene arrives")
local af = folders()[1]
local ship = af:FindFirstChild("AlienShip") :: Model
local beam = af:FindFirstChild("Beam") :: BasePart
check(ship ~= nil and beam ~= nil and beam.Transparency == 1, "ship and a hidden beam")
task.wait(A.ArriveSeconds + 0.8)
check((a :: any).phase == "landed", "landed after ArriveSeconds")
check(math.abs(beam.Transparency - A.BeamTransparency) < 0.01, "beam on")
local function aliens(f: Instance?): { Model }
	local out = {}
	for _, c in (f or af):GetChildren() do
		if c.Name:match("^Alien%d+$") then
			table.insert(out, c :: Model)
		end
	end
	return out
end
check(#aliens() == A.AlienCounts[3], "aliens for graphics 3")
task.wait(UP + 0.8 * #aliens())
local spot = Vector3.new(Config.World.PlazaCenter.X + A.Spot.X, floorY, Config.World.PlazaCenter.Z + A.Spot.Z)
for _, m in aliens() do
	local low, mid = math.huge, Vector3.zero
	local parts = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			low = math.min(low, d.Position.Y - d.Size.Y / 2)
			mid += d.Position
			parts += 1
		end
	end
	mid /= parts
	check(math.abs(low - floorY) < 0.6, m.Name .. " stands on the plaza floor (" .. low .. ")")
	check((Vector3.new(mid.X, floorY, mid.Z) - spot).Magnitude <= A.WanderRadius + 2, m.Name .. " stays near the ship")
end
local shipLow = math.huge
for _, d in ship:GetDescendants() do
	if d:IsA("BasePart") then
		shipLow = math.min(shipLow, d.Position.Y - d.Size.Y / 2)
	end
end
check(math.abs(shipLow - (floorY + A.HoverHeight)) < A.BobHeight + 1, "the ship hovers at HoverHeight (" .. shipLow .. ")")
check(allInert(af) and Scenes.partCount() <= S.MaxParts, "alien parts are inert and inside the budget (" .. Scenes.partCount() .. ")")

-- The event ends: aliens float up, beam off, ship flies away, folder destroyed.
setEvent(nil)
check((a :: any).phase == "leaving", "leaving on the end")
task.wait(UP + A.LeaveSeconds + 0.8)
check(#folders() == 0 and Scenes.partCount() == 0, "alien scene destroyed after leaving")

-- The event ends while the ship is still arriving: it turns away from where it is (no jump) and is cleaned up.
local function centre(m: Model): Vector3
	local sum, n = Vector3.zero, 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			sum += d.Position
			n += 1
		end
	end
	return sum / n
end
setEvent("alien", Config.Events.WorldDuration)
local early = Scenes.current()
task.wait(A.ArriveSeconds * 0.4)
local earlyShip = folders()[1]:FindFirstChild("AlienShip") :: Model
local before = centre(earlyShip)
setEvent(nil)
check(early ~= nil and early.phase == "leaving", "leaving mid-arrival")
task.wait(0.1)
check((centre(earlyShip) - before).Magnitude < 8, "no jump when it leaves mid-arrival")
task.wait(A.LeaveSeconds + 0.5)
check(#folders() == 0, "mid-arrival departure cleaned up")

-- Join mid-event: already landed, with the low-graphics alien count.
state.graphics = 1
setEvent("alien", 120)
local mid = Scenes.current()
check(mid ~= nil and mid.phase == "landed", "a late joiner sees the ship landed")
check(#folders() == 1 and #aliens(folders()[1]) == A.AlienCounts[1], "aliens for graphics 1")
reset()
check(#folders() == 0, "immediate stop clears the scene")

-- Joining in the last seconds: no ship at all.
setEvent("alien", 2)
task.wait(0.2)
check(#folders() == 0, "nothing in the last seconds of the event")
reset()

-- Volcano straight to alien: the volcano winds down while the ship comes in, then only the ship is left.
state.graphics = 3
setEvent("volcano", 300)
setEvent("alien", Config.Events.WorldDuration)
check(blob.Color == green and #folders() == 2, "switching events restores the fountain and starts the ship")
task.wait(math.max(V.FadeSeconds, V.RiseSeconds) + 0.3)
check(#folders() == 1 and folders()[1]:GetAttribute("Event") == "alien", "only the alien scene is left")
reset()

workspace:SetAttribute("WorldEventEnds", saved[3])
workspace:SetAttribute("WorldEventName", saved[2])
workspace:SetAttribute("WorldEvent", saved[1])
state.graphics, state.shake, state.reducedMotion = oldGraphics, oldShake, oldReduced
return checks
