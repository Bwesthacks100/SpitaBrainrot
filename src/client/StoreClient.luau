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

local StoreClient = {}

local C = UiKit.colors
local items: { any } = {}
local panel: PanelKit.Panel? = nil

local WHY: { [string]: string } = {
	disabled = "Not available yet", no_id = "Not available yet", unverified = "Not available yet", unknown_product = "Not available", cooldown = "Wait a moment",
}

local function render(_tab: string, list: ScrollingFrame)
	PanelKit.row(list, "note", { text = "Everything in the game can be earned for free", sub = "Nothing here is random. Prices are shown by Roblox when you buy." })
	for _, p in items do
		local buttons: { PanelKit.ButtonSpec } = {}
		local sub = p.desc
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
