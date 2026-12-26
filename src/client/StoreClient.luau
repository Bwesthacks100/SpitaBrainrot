--!strict
-- Store window. It lists the catalog and what is owned, and asks the server to open a purchase
-- prompt; it never grants, prices or times anything itself. Products that are not verified, enabled
-- and given a real id are shown as "Not available yet" with no buy button. No countdowns, no
-- discounts, nothing random: core progression is free.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Offers = require(script.Parent:WaitForChild("QuantumOffers"))
local StoreClient = {}

local C = UiKit.colors
local items: { any } = {}
local panel: PanelKit.Panel? = nil

local WHY: { [string]: string } = {
	disabled = "Not available yet", no_id = "Not available yet", unverified = "Not available yet", unknown_product = "Not available", purchase_pending = "Saving your purchase; please wait or rejoin", not_needed = "You already have this or its parts", tier_cap = "This would exceed tier 20", prompt_failed = "Roblox purchase prompt unavailable", cooldown = "Wait a moment",
}

local function render(_tab: string, list: ScrollingFrame)
	Offers.render(list)
	for _, p in items do
		if p.effect == "quantum" or p.effect == "treadmillTier" then continue end
		if p.hidden and not p.owned and p.parts then continue end -- a bundle that no longer fits this player
		local buttons: { PanelKit.ButtonSpec } = {}
		local sub = p.desc
		if p.parts then
			local names = {}
			for _, part in p.parts do
				table.insert(names, if part.owned then part.name .. " (owned)" else part.name)
			end
			sub = sub .. "  -  includes: " .. table.concat(names, ", ")
		end
		if p.owned then
			sub = p.desc .. "  -  owned"
		elseif p.timedLeft > 0 then
			sub = ("%s  -  %d min left"):format(p.desc, math.ceil(p.timedLeft / 60))
		elseif not p.available then
			sub = p.desc .. "  -  " .. (WHY[p.reason or ""] or "Not available yet")
		end
		if p.available and not p.owned then
			table.insert(buttons, { label = "Buy", color = C.good, fn = function()
				Remotes.get("StoreRequest"):FireServer("prompt", p.key)
			end })
		end
		PanelKit.row(list, "p_" .. p.key, { text = p.name, sub = sub, color = if p.owned then C.good else nil, buttons = buttons })
	end
end

function StoreClient.start()
	Offers.onChanged(function() if panel and Menus.current() == "store" then panel:refresh() end end)
	panel = PanelKit.create("store", "Store", { { id = "all", label = "All" } }, render, function()
		Remotes.get("StoreRequest"):FireServer("sync")
	end)
	Menus.registerButton({ id = "store", side = "left", label = "Store", icon = "🛒", order = 60, available = function()
		return true
	end })
	-- Plaza stations (ASK-54): Store, Passes and VIP all open the store panel; purchases stay as the catalog allows.
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if kind == "Store" or kind == "Passes" or kind == "VIP" then
			Menus.open("store")
		end
	end)
	Remotes.get("StoreSync").OnClientEvent:Connect(function(snap: { any })
		items = snap
		local p = panel
		if p and Menus.current() == "store" then
			p:refresh()
		end
	end)
	Remotes.get("StoreReply").OnClientEvent:Connect(function(_action: string, ok: boolean, reason: string?)
		if not ok then
			Hud.notice(WHY[reason or ""] or "Not available")
			Sfx.play("Denied")
		end
	end)
	Remotes.get("StoreRequest"):FireServer("sync")
end

return StoreClient
