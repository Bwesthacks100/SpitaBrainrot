--!strict
-- Shared offers for Main Shop and Speed Treadmill Upgrade Shop.
local RS = game:GetService("ReplicatedStorage")
local Marketplace = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")
local Config = require(RS.Shared.Config)
local Remotes = require(RS.Shared.Remotes)
local Visual = require(RS.Shared.QuantumVisual)
local UiKit = require(script.Parent.UiKit)
local PanelKit = require(script.Parent.PanelKit)
local TrainingFx = require(script.Parent.TrainingFx)
local Offers = {}
local items = {}
local prices: { [string]: number } = {}
local loading = {}
local confirmed: string? = nil
local listeners = {}
local function changed()
	for _, fn in listeners do fn() end
end
function Offers.onChanged(fn: () -> ()) table.insert(listeners, fn) end
-- The actual regional price from Roblox, or nil when the item is not for sale. A spec replaces this with a fixture.
function Offers.fetchPrice(p: any): number?
	local ok, info = pcall(function() return Marketplace:GetProductInfoAsync(p.id, if p.kind == "pass" then Enum.InfoType.GamePass else Enum.InfoType.Product) end)
	if ok and info.IsForSale ~= false and type(info.PriceInRobux) == "number" then return info.PriceInRobux end
	return nil
end
function Offers.refresh()
	Remotes.get("StoreRequest"):FireServer("sync")
end
local PREVIEW_FOV = 40
local function preview(list: ScrollingFrame)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "QuantumPreview"
	frame.Size = UDim2.new(1, -8, 0, 130)
	frame.LayoutOrder = -1
	frame.BackgroundColor3 = Color3.fromRGB(20, 17, 40)
	frame.Ambient = Color3.fromRGB(180, 210, 255)
	frame.Parent = list
	local model = Visual.create()
	if not model then return end
	model.Parent = frame
	local box, size = model:GetBoundingBox()
	local center = box.Position
	local camera = Instance.new("Camera")
	-- The model turns, so fit its bounding sphere (the frame is short, so the vertical field of view decides).
	camera.FieldOfView = PREVIEW_FOV
	local distance = size.Magnitude / 2 / math.sin(math.rad(PREVIEW_FOV / 2)) * 1.1
	camera.CFrame = CFrame.lookAt(center + Vector3.new(0.6, 0.45, 0.8).Unit * distance, center)
	camera.Parent = frame
	frame.CurrentCamera = camera
	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if not frame:IsDescendantOf(game) then connection:Disconnect(); return end
		elapsed += dt * 0.45
		model:PivotTo(CFrame.new(center) * CFrame.Angles(0, elapsed, 0) * CFrame.new(-center))
	end)
end
function Offers.render(list: ScrollingFrame)
	preview(list)
	PanelKit.row(list, "quantum_note", {text = "QUANTUM · Permanent training upgrade", sub = "Free training and all 20 tiers remain available. Robux purchases are optional.", subLines = 2})
	local tier = TrainingFx.snapshot.Treadmill and TrainingFx.snapshot.Treadmill.tier or 1
	for _, p in items do
		if p.effect ~= "quantum" and p.effect ~= "treadmillTier" then continue end
		if p.effect == "treadmillTier" and (p.hidden or tier + p.value > 20) then continue end
		local price = prices[p.key]
		local name = p.name
		if p.key == "tier_4" and price and prices.tier_1 and prices.tier_3 and price / 4 < math.min(prices.tier_1, prices.tier_3 / 3) then name ..= " · Best value" end
		local sub = p.desc
		local buttons = {}
		if p.owned then
			sub ..= "  Equipped"
		elseif p.available and price then
			local confirm = confirmed == p.key
			table.insert(buttons, {label = if confirm then "Confirm" else tostring(price) .. " R$", color = UiKit.colors.good, fn = function()
				if confirmed ~= p.key then confirmed = p.key; changed(); return end
				confirmed = nil
				Remotes.get("StoreRequest"):FireServer("prompt", p.key)
				changed()
			end})
			if confirm then sub = "Confirm " .. tostring(price) .. " R$. " .. sub end
		else
			sub ..= "  Not available yet"
		end
		if (p.pendingTiers or 0) > 0 then sub ..= " Pending paid tiers: " .. tostring(p.pendingTiers) end
		PanelKit.row(list, "quantum_" .. p.key, {text = name, sub = sub, subLines = 4, buttons = buttons})
	end
end
Remotes.get("StoreSync").OnClientEvent:Connect(function(snap)
	items = snap
	changed()
	for _, p in items do
		if p.available and p.id and not prices[p.key] and not loading[p.key] then
			loading[p.key] = true
			task.spawn(function()
				local price = Offers.fetchPrice(p)
				if price then prices[p.key] = price end
				loading[p.key] = nil
				changed()
			end)
		end
	end
end)
TrainingFx.onSnapshot(changed)
return Offers
