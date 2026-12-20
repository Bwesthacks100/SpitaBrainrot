--!strict
-- Bounded local reinterpretations of inspected Creator Store particle assets. Textures and
-- source IDs are recorded in ASSET-INVENTORY.md; rights and eventual access are unverified.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local ZoneEffects = {}
local EFFECTS = {
	["Lava Canyon"] = { texture = "rbxassetid://2683896539", source = "6888930318", color = Color3.fromRGB(255, 125, 40), rate = 8, speed = 3 },
	["Crystal Caves"] = { texture = "rbxassetid://99851851", source = "243533538", color = Color3.fromRGB(188, 229, 255), rate = 6, speed = 2 },
	["Frozen Wasteland"] = { texture = "rbxassetid://99851851", source = "243533538", color = Color3.fromRGB(235, 250, 255), rate = 8, speed = 2 },
	["Cloud Kingdom"] = { texture = "rbxassetid://569507523", source = "8306030089", color = Color3.fromRGB(255, 250, 170), rate = 3, speed = 1 },
	["Dimensional Rift"] = { texture = "rbxassetid://5352896021", source = "13435646872", color = Color3.fromRGB(224, 130, 255), rate = 4, speed = 3 },
	["Infinity Realm"] = { texture = "rbxassetid://11620040569", source = "96144751629641", color = Color3.fromRGB(210, 245, 255), rate = 3, speed = 1 },
}
-- Additional source textures are rendered as small, capped local effects; original
-- emitters, audio, lights, constraints and scripts are deliberately not copied.
local EXTRA_EFFECTS = {
 ["Lava Canyon"] = {
  { texture = "rbxassetid://1038411245", source = "10383034781", color = Color3.fromRGB(255, 145, 70), rate = 2, speed = 2 },
  { texture = "rbxassetid://248625108", source = "8615444063", color = Color3.fromRGB(255, 135, 55), rate = 2, speed = 2 },
 },
 ["Outer Space"] = {{ texture = "rbxassetid://74697410", source = "11399290832", color = Color3.fromRGB(255, 202, 75), rate = 2, speed = 1 }},
 ["Cloud Kingdom"] = {
  { texture = "rbxassetid://11492870634", source = "16138018021", color = Color3.fromRGB(240, 242, 255), rate = 2, speed = 1 },
  { texture = "rbxassetid://6956634044", source = "12833834270", color = Color3.fromRGB(230, 235, 255), rate = 2, speed = 1 },
 },
 ["Celestial Realm"] = {{ texture = "rbxassetid://10195338040", source = "10208390271", color = Color3.fromRGB(240, 215, 255), rate = 2, speed = 1 }},
 ["Dimensional Rift"] = {
  { texture = "rbxassetid://6214195404", source = "13233898728", color = Color3.fromRGB(225, 160, 255), rate = 2, speed = 1 },
  { texture = "rbxassetid://10216044269", source = "10947935377", color = Color3.fromRGB(205, 135, 255), rate = 2, speed = 1 },
 },
}
local started = false
function ZoneEffects.start()
	if started then return end
	started = true
	local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
	local effects = Instance.new("Folder")
	effects.Name = "LocalZoneEffects"
	effects.Parent = workspace
	local entries = {}
	for _, zone in zones:GetChildren() do
		local theme = zone:GetAttribute("Theme")
		local specs = {}
		if EFFECTS[theme] then table.insert(specs, EFFECTS[theme]) end
		for _, extra in EXTRA_EFFECTS[theme] or {} do table.insert(specs, extra) end
		for _, spec in specs do
			local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
			for _, side in { -1, 1 } do
				local p = Instance.new("Part")
				p.Name = zone:GetAttribute("Theme") .. "Effect"
				p.Size = Vector3.new(2, 1, 2)
				p.Position = Vector3.new(side * (Config.World.AlleyWidth / 2 + 5), 20, Config.World.SafeLineZ - (lo + hi) / 2)
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
				p.Transparency = 1
				p.Parent = effects
				local e = Instance.new("ParticleEmitter")
				e.Name = "ZoneParticle"
				e:SetAttribute("SourceModelId", spec.source)
				e.Texture = spec.texture
				if zone:GetAttribute("Theme") == "Lava Canyon" then
					e.LightEmission = 1
					e.Transparency = NumberSequence.new(0.4)
				end
				e.Color = ColorSequence.new(spec.color)
				e.Rate = spec.rate
				e.Lifetime = NumberRange.new(0.8, 1.5)
				e.Speed = NumberRange.new(spec.speed, spec.speed + 1)
				e.SpreadAngle = Vector2.new(20, 20)
				e.Size = NumberSequence.new(2, 0.4)
				e.Enabled = false
				e.Parent = p
				table.insert(entries, { part = p, emitter = e })
			end
		end
	end
	local function refresh()
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		for _, entry in entries do
			entry.emitter.Enabled = root ~= nil and ClientState.graphics >= 2 and not ClientState.reducedMotion and (root.Position - entry.part.Position).Magnitude <= 180
		end
	end
	SettingsApply.onChange(refresh)
	task.spawn(function()
		while effects.Parent do
			refresh()
			task.wait(1)
		end
	end)
end
return ZoneEffects
