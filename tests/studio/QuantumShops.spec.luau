--!strict
-- Client spec (ASK-56 review): the Main Shop and the Treadmill Upgrade Shop both list the Quantum pass and the three
-- tier skips with a price and a buy button. Isolated fixture only, never a real purchase prompt:
--   server: Config.Products entries enabled with fake negative ids and RulesVerified = 1, quantum not owned, then
--           StoreService.sync(player) (and ShopOpen:FireClient(player, "Treadmill") for the upgrade shop); restore Config after.
--   client: require(this)("setup") replaces Offers.fetchPrice with fixed prices, require(this)("main" | "treadmill")
--           checks the open panel and returns the number of checks, require(this)("restore") puts the real lookup back.
local Players = game:GetService("Players")
local client = (Players.LocalPlayer :: any).PlayerScripts.Client
local Offers = require(client.QuantumOffers)
local PRICES: { [string]: number } = { quantum = 1499, tier_1 = 149, tier_3 = 359, tier_4 = 449 }
local original = Offers.fetchPrice

local function shown(inst: Instance): boolean
	local node: Instance? = inst
	while node and not node:IsA("LayerCollector") do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil
end

local function find(name: string): Instance?
	for _, d in (Players.LocalPlayer :: any).PlayerGui:GetDescendants() do
		if d.Name == name and shown(d) then
			return d
		end
	end
	return nil
end

return function(mode: string): number
	if mode == "setup" then
		Offers.fetchPrice = function(p: any): number? return PRICES[p.key] end
		return 0
	elseif mode == "restore" then
		Offers.fetchPrice = original
		return 0
	end
	local checks = 0
	local function check(ok: boolean, message: string)
		assert(ok, mode .. ": " .. message)
		checks += 1
	end
	check(find("QuantumPreview") ~= nil, "the rotating preview is shown")
	for key, price in PRICES do
		local row = find("quantum_" .. key)
		check(row ~= nil, key .. " row is shown")
		local btn = find("quantum_" .. key .. "|" .. tostring(price) .. " R$")
		check(btn ~= nil and btn:IsA("TextButton"), key .. " shows its actual price on a buy button")
		check(btn ~= nil and (btn :: any).Active, key .. " button is enabled")
		local text = ""
		for _, d in (row :: Instance):GetDescendants() do
			if d:IsA("TextLabel") then text ..= d.Text .. "\n" end
		end
		check(string.find(text, "RESET on rebirth", 1, true) ~= nil or key == "quantum", key .. " explains the rebirth reset before the purchase")
		if key == "tier_4" then
			check(string.find(text, "Best value", 1, true) ~= nil, "+4 is marked best value at 112.25 R$ per tier")
		end
	end
	return checks
end
