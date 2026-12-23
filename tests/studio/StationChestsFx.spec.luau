--!strict
-- Live client, like ShopIdle.spec: run with eval_client_runtime in Play (in a task.spawn, polling _G.StationChestsFx,
-- since it takes ~20 s). Walks the character up to its own camp's Offline Chest and to a neighbour's, and checks the
-- lid on the shown prompt, the effects for the nearest camp only, the graphics levels and reduced motion.
local p = game.Players.LocalPlayer
local state = require(p.PlayerScripts.Client.ClientState)
local Config = require(game.ReplicatedStorage.Shared.Config)
local CHESTS = Config.StationChests
local oldGraphics, oldReduced = state.graphics, state.reducedMotion
local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local char = p.Character or p.CharacterAdded:Wait()
local root = char:WaitForChild("HumanoidRootPart") :: BasePart
local slot = p:GetAttribute("BaseSlot") :: number
check(type(slot) == "number", "player has a base slot")
local function camp(n: number): Model
	return workspace.Bases:FindFirstChild("Base" .. n) :: Model
end
-- Opening angle of a station's lid, in degrees, from the hinge attributes.
local function lidAngle(station: BasePart): number
	local v = station:FindFirstChild("Visual") :: Model
	local base, lid = v:FindFirstChild("Base") :: BasePart, v:FindFirstChild("Lid") :: BasePart
	local rel = (base.CFrame * (v:GetAttribute("HingeC0") :: CFrame)):ToObjectSpace(lid.CFrame * (v:GetAttribute("HingeC1") :: CFrame))
	local x = rel:ToEulerAnglesXYZ()
	return math.deg(x)
end
local function effects(m: Model): ({ ParticleEmitter }, { PointLight })
	local es, ls = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == "StationChestParticle" then
			table.insert(es, d)
		elseif d:IsA("PointLight") and d.Name == "StationChestLight" then
			table.insert(ls, d)
		end
	end
	return es, ls
end
local function stand(station: BasePart, out: number)
	local front = (station:FindFirstChild("Visual") :: Model):GetPivot().LookVector
	char:PivotTo(CFrame.new(station.Position + front * out + Vector3.new(0, 2, 0)))
	task.wait(2.5) -- prompts only show after the client has seen the character there
end
local function expectCamp(m: Model, level: number, reduced: boolean, label: string)
	local es, ls = effects(m)
	check(#es == 5 and #ls == 4, label .. ": 5 emitters and 4 lights built")
	for _, e in es do
		-- emitter -> attachment -> Base -> Visual (Station attribute)
		local at = e.Parent :: Attachment
		local visual = (at.Parent :: Instance).Parent :: Model
		local want = -1
		for _, s in CHESTS.Stations[visual:GetAttribute("Station") :: string].Emitters do
			if s.Attachment == at.Name then
				want = s.Rates[level]
			end
		end
		check(e.Rate == want, label .. ": rate by graphics " .. level)
		check(e.Enabled == (want > 0 and not reduced), label .. ": emitter on only when it has a rate and motion is allowed")
	end
	for _, l in ls do
		check(l.Enabled == (level >= CHESTS.LightFrom), label .. ": lights from graphics " .. CHESTS.LightFrom)
		check(not l.Shadows and l.Range < 14 and l.Range > 4, label .. ": light scaled with the chest, no shadows")
	end
end
local function expectDark(m: Model, label: string)
	local es, ls = effects(m)
	for _, e in es do
		check(not e.Enabled, label .. ": emitters off")
	end
	for _, l in ls do
		check(not l.Enabled, label .. ": lights off")
	end
end

state.graphics, state.reducedMotion = 3, false
local own = camp(slot)
local chest = own:FindFirstChild("Chest") :: BasePart
stand(chest, 5)
check(math.abs(lidAngle(chest) - CHESTS.OpenAngle) < 1, "own Offline Chest lid opens while its prompt shows")
for _, n in { "SellStation", "CollectAll", "Storage" } do
	check(math.abs(lidAngle(own:FindFirstChild(n) :: BasePart)) < 0.5, n .. " stays shut (its prompt is not shown)")
end
expectCamp(own, 3, false, "own camp at graphics 3")
for n = 1, Config.World.SpawnSlots do
	if n ~= slot then
		expectDark(camp(n), "Base" .. n .. " while at own camp")
	end
end
state.graphics = 2
task.wait(0.8)
expectCamp(own, 2, false, "own camp at graphics 2")
state.graphics = 1
task.wait(0.8)
expectCamp(own, 1, false, "own camp at graphics 1")
state.graphics = 3
state.reducedMotion = true
task.wait(0.8)
expectCamp(own, 3, true, "own camp with reduced motion")
check(math.abs(lidAngle(chest)) < 0.5, "reduced motion shuts the lid at once")
state.reducedMotion = false
task.wait(CHESTS.OpenTime + 0.3)
check(math.abs(lidAngle(chest) - CHESTS.OpenAngle) < 1, "the lid reopens without reduced motion")
-- Walking away hides the prompt and shuts the lid.
stand(chest, 20)
task.wait(CHESTS.OpenTime + 0.2)
check(math.abs(lidAngle(chest)) < 0.5, "the lid shuts when the prompt hides")
-- A neighbour's camp: its chests light up, the player's own go dark.
local other = camp(slot % Config.World.SpawnSlots + 1)
local otherChest = other:FindFirstChild("Chest") :: BasePart
stand(otherChest, 5)
task.wait(0.6)
check(math.abs(lidAngle(otherChest) - CHESTS.OpenAngle) < 1, "a neighbour's chest opens for the prompt too")
expectCamp(other, 3, false, "neighbour camp")
expectDark(own, "own camp while at the neighbour's")
-- Far from every camp nothing shows.
char:PivotTo(CFrame.new(Config.World.PadPosition + Vector3.new(0, 4, 0)))
task.wait(1)
for n = 1, Config.World.SpawnSlots do
	expectDark(camp(n), "Base" .. n .. " from the launch pad")
end
state.graphics, state.reducedMotion = oldGraphics, oldReduced
print(("StationChestsFx client PASS: %d checks"):format(checks))
return checks
