--!strict
-- Client spec (ASK-47 review): repeated grade and look changes leave exactly one belt texture and one set of effects
-- on a station. Run in a live client (eval_client_runtime, inside task.spawn): require(<this module>)() -> checks, or an
-- error naming the first failure. It changes attributes and the Visual LOCALLY on an empty base's treadmill (Base 8)
-- and restores them; the server's copy is untouched.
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
end

st:SetAttribute("Grade", grade0)
st:SetAttribute("Look", look0)
task.wait(0.2)
check(count(st, "TrainingBelt", "Texture") == 1, "one belt texture after restoring")
print("TrainingFx client PASS: " .. checks .. " checks")
return checks
