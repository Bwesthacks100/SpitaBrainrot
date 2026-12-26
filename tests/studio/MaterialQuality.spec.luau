--!strict
-- Low-graphics fallback of the material upgrade (ASK-58). Client spec, not embedded by tools/build_place.py: run it on a
-- live client after the world loaded, wrapped like tests/studio/Animator.spec.luau (eval_client_runtime). It changes the
-- graphics setting and puts it back.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local U = Config.MaterialUpgrade
local client = Players.LocalPlayer.PlayerScripts:WaitForChild("Client")
local SettingsApply = require(client.SettingsApply)
local ClientState = require(client.ClientState)

local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end

local tagged = CollectionService:GetTagged(U.Tag)
check(#tagged > 100, "the client sees the upgraded parts (" .. #tagged .. ")")
local alley = workspace:WaitForChild("Alley")
local function countWorn(): number
	local n = 0
	for _, p in tagged do
		if (p :: BasePart).MaterialVariant ~= "" then
			n += 1
		end
	end
	return n
end
local function alleyVariants(): number
	local n = 0
	for _, d in alley:GetDescendants() do
		if d:IsA("BasePart") and d.MaterialVariant ~= "" then
			n += 1
		end
	end
	return n
end

local settings = table.clone(ClientState.settings)
local startGraphics = ClientState.graphics

for level = U.MinGraphics, 3 do
	SettingsApply.apply({ graphics = level })
	check(ClientState.graphics == level, "graphics " .. level)
	check(countWorn() == #tagged, "graphics " .. level .. ": every upgraded part wears its variant")
	for _, p in tagged do
		check((p :: BasePart).MaterialVariant == p:GetAttribute(U.Attribute), p:GetFullName() .. " wears the server's variant")
	end
end
for level = 1, U.MinGraphics - 1 do
	SettingsApply.apply({ graphics = level })
	check(ClientState.graphics == level, "graphics " .. level)
	check(countWorn() == 0, "graphics " .. level .. ": the plain materials show")
	for _, p in tagged do
		check(p:GetAttribute(U.Attribute) ~= nil and (p :: BasePart).Material ~= Enum.Material.Plastic, p:GetFullName() .. " keeps its attribute and material")
	end
end
check(alleyVariants() == 0, "no alley part ever wears a variant, at any graphics level")
SettingsApply.apply({ graphics = 3 })
check(countWorn() == #tagged, "back on graphics 3 the variants return")
check(alleyVariants() == 0, "still none in the alley")
SettingsApply.apply(if next(settings) then settings else { graphics = startGraphics })
print(("MaterialQuality PASS: %d checks over %d parts"):format(checks, #tagged))
return checks
