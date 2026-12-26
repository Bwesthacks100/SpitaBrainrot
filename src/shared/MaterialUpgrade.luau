--!strict
-- Which parts may wear a MaterialService variant (ASK-58, Config.MaterialUpgrade). Pure rules, shared by the server
-- (WorldBuilder.applyMaterialUpgrade), the client's low-graphics fallback and the specs.
local Config = require(script.Parent:WaitForChild("Config"))

local MaterialUpgrade = {}

local function resolve(path: string): Instance?
	local at: Instance? = workspace
	for name in string.gmatch(path, "[^.]+") do
		at = if at then at:FindFirstChild(name) else nil
	end
	return at
end

-- True for the spit alley (Alley, SafeLine, the launch pad) and anything inside them.
function MaterialUpgrade.isFrozen(part: Instance): boolean
	for _, path in Config.MaterialUpgrade.Frozen do
		local frozen = resolve(path)
		if frozen and (part == frozen or part:IsDescendantOf(frozen)) then
			return true
		end
	end
	return false
end

-- The variant a part should wear, or nil: not frozen, no variant yet, and a built-in material with a variant.
function MaterialUpgrade.variantFor(part: BasePart): string?
	if part.MaterialVariant ~= "" or MaterialUpgrade.isFrozen(part) then
		return nil
	end
	return Config.MaterialUpgrade.Variants[part.Material.Name]
end

return MaterialUpgrade
