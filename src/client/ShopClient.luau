--!strict
-- Economy screens inside the interface framework (UiKit canvas, Menus focus/close, Hud for cash and
-- notices): the training tier panel (ASK-47; ASK-54: only the lobby shops sell tiers, the Spit Power shop platform
-- tiers and the Running Speed shop treadmill tiers; one "next tier" button with its price and requirement) and a base management panel opened at the Storage station:
-- stored creatures (place, favourite, sell), pads (take off, swap), every upgrade, spit styles.
-- Display only: every action is a request the server validates.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local CreatureModel = require(Shared:WaitForChild("CreatureModel"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local TrainingFx = require(script.Parent:WaitForChild("TrainingFx"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))

local Offers = require(script.Parent:WaitForChild("QuantumOffers"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local quantumList: ScrollingFrame
local ShopClient = {}

local shopFrame: Frame
local shopTitle: TextLabel
local shopStats: TextLabel
local feedback: TextLabel
local manage: Frame
local manageList: ScrollingFrame
local manageFeedback: TextLabel
local equipBestButton: TextButton -- beside "No space available" after a placement fails on a full base (ASK-54)
local shopButtons: { [string]: TextButton } = {}
local styleList: ScrollingFrame -- the Spit shop's spit styles with Equip buttons (ASK-54)
local styleKey = ""
local SHOP_HEIGHT, SPIT_SHOP_HEIGHT = 640, 520
local snapshot: { [string]: any } = {}
local openKind: string? = nil
local manageOpen = false
local bulk: any = 1
local swapFrom: number? = nil
local builtKey = ""
local upgradeRows: { [string]: { price: TextLabel, buy: TextButton, stats: TextLabel } } = {}
local bulkButtons: { [string]: TextButton } = {}
-- Labels that follow every snapshot while the manager stays open (rows are not rebuilt for them).
local live: { header: TextLabel?, storage: TextLabel?, estimate: TextLabel?, pads: { [number]: TextLabel } } = { pads = {} }

local STEPS: { any } = { 1, 5, 10, 25, "MAX" }
local REASONS: { [string]: string } = {
	unaffordable = "Not enough cash", max_level = "Already maxed", too_far = "Walk closer to the station",
	bad_count = "Pick a size", nothing = "Nothing to do", no_profile = "Still loading", favorite = "Unfavourite it first",
	base_full = "No space available", already_best = "Your pads already hold your best creatures", pad_taken = "That pad is taken", locked = "Spit further to unlock",
	already_placed = "Already placed", not_your_base = "That is not your base", storage_full = "Storage full",
	needs_training = "Train more first", bad_track = "Could not do that",
}
-- The lobby shops open the panel for one training track (the stations themselves have no prompt, ASK-54).
local TRACK_OF: { [string]: string } = { Power = "SpitPlatform", Speed = "Treadmill" }
local TRACK_TITLE: { [string]: string } = { SpitPlatform = "Spit Platform", Treadmill = "Treadmill" }
local UPGRADE_NAMES: { [string]: string } = {
	Luck = "Luck", Offline = "Offline Rate", Storage = "Storage", Base = "Base Capacity", Mutation = "Mutation Chance",
	Assist = "Charge Assist", Income = "Income", Power = "Spit Power", Speed = "Running Speed",
}
local BASE_KINDS = { "Base", "Income", "Offline", "Storage", "Luck", "Mutation", "Assist" }

local fmt = UiKit.fmt
local label = UiKit.label
-- Buttons are named "<focusKey>|<label>" so a rebuilt list can find the one the controller had selected.
local focusKey = ""
local function button(parent: Instance, text: string, size: UDim2, color: Color3, onClick: () -> ()): TextButton
	local b = UiKit.button(parent, text, size, color, onClick)
	b.Name = focusKey .. "|" .. text:gsub("[%s%*]", ""):gsub("\n.*", "")
	return b
end

local GOOD, BAD = UiKit.colors.good, UiKit.colors.bad

local function request(action: string, a: any?, b: any?)
	Remotes.get("EconomyRequest"):FireServer(action, a, b)
end

-- Price and affordability of one bulk button for `kind`: the price is the full bulk cost even when
-- the player cannot pay it yet (MAX shows what it would buy now, or the next level's price).
local function bulkInfo(kind: string, request_: any): (string, boolean)
	local up = snapshot.upgrades and snapshot.upgrades[kind]
	if not up then
		return "-", false
	end
	local money = snapshot.money or 0
	local level = up.level
	local real = EconomyMath.plan(kind, level, money, request_)
	if request_ == "MAX" then
		if real.ok then
			return ("MAX +%d\n$%s"):format(real.count, fmt(real.cost)), true
		end
		if real.reason == "max_level" then
			return "MAXED", false
		end
		return ("MAX\n$%s"):format(fmt(EconomyMath.upgradeCost(kind, level))), false
	end
	local priced = EconomyMath.plan(kind, level, 1e300, request_)
	if not priced.ok then
		return "MAXED", false
	end
	return ("+%d\n$%s"):format(priced.count, fmt(priced.cost)), real.ok
end

-- One decimal below 1,000 (tier gains like +1.1), grouped thousands above.
local function one(n: number): string
	local r = math.floor(n * 10 + 0.5) / 10
	if r >= 1000 then
		return fmt(r)
	end
	return if r % 1 == 0 then tostring(math.floor(r)) else ("%.1f"):format(r)
end

-- The Spit shop's style list (ASK-54): every style with Equip / Equipped / Locked and, when bonuses are on, its
-- perk. Rebuilt only when what it shows changes. The Items panel keeps its own list.
local function refreshStyles()
	local sp = snapshot.spit
	local on = openKind == "SpitPlatform" and sp ~= nil
	styleList.Visible = on
	if not on then
		return
	end
	local parts = { sp.equipped }
	for _, s in sp.styles do
		table.insert(parts, s.id .. (if s.unlocked then "u" else "l") .. (s.bonus or ""))
	end
	local key = table.concat(parts, "|")
	if key == styleKey then
		return
	end
	styleKey = key
	for _, c in styleList:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	local title = label(styleList, UDim2.new(1, -8, 0, 26), UDim2.new(), 18)
	title.Text = "Spit styles (unlock by spitting into new zones, or in the Store)"
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.LayoutOrder = 0
	for i, s in sp.styles do
		focusKey = "shopstyle" .. s.id
		local r = Instance.new("Frame")
		r.BackgroundColor3 = Color3.fromRGB(50, 46, 85)
		r.Size = UDim2.new(1, -8, 0, math.max(40, UiKit.touch() + 6))
		r.LayoutOrder = i
		r.Parent = styleList
		Instance.new("UICorner").Parent = r
		local t = label(r, UDim2.new(0.62, 0, 1, 0), UDim2.new(0, 8, 0, 0), 14)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextWrapped = true
		local perk = if s.bonus then "\n" .. s.bonus else ""
		t.Text = (if s.unlocked then s.name else if s.store then s.name .. "  (Store)" else ("%s  (reach %s)"):format(s.name, s.zone)) .. perk
		local equipped = sp.equipped == s.id
		local b = button(r, if equipped then "Equipped" else if s.unlocked then "Equip" else "Locked", UDim2.new(0.3, 0, 1, -8), if equipped then Color3.fromRGB(230, 170, 40) else if s.unlocked then GOOD else BAD, function()
			request("equipSpit", s.id)
		end)
		b.Position = UDim2.new(0.68, 0, 0, 4)
	end
end

-- The tier panel for `openKind` (a training track). Affordability uses the live cash from the economy snapshot.
local function refreshShop()
	refreshStyles()
	if quantumList then
		quantumList.Visible = openKind == "Treadmill"
		if quantumList.Visible then PanelKit.rebuild(quantumList, function() Offers.render(quantumList) end) end
	end
	local trackName = openKind
	local d = trackName and TrainingFx.snapshot[trackName]
	if not (trackName and d) then
		return
	end
	local money = snapshot.money or 0
	local stat = if trackName == "Treadmill" then "speed level" else "spit power"
	local unit = if trackName == "Treadmill" then "speed per second" else "power per Great hit"
	shopTitle.Text = if trackName == "Treadmill" then "Speed Treadmill Upgrade Shop" else TRACK_TITLE[trackName] .. " Tiers"
	local check = TrainingMath.canBuy(trackName, d.tier, d.stat, money)
	if d.tier < d.max then
		shopStats.Text = ("Tier %d / %d   (%s %s / %s)\nNow: +%s %s  ->  Next: +%s\nNext tier needs %s %s and $%s"):format(
			d.tier, d.max, stat, one(d.stat), one(d.cap), one(d.gain), unit, one(d.nextGain or d.gain), stat, one(d.need or 0), fmt(d.cost or 0))
	else
		shopStats.Text = ("Tier %d (max)   %s %s / %s\n+%s %s"):format(d.tier, stat, one(d.stat), one(d.cap), one(d.gain), unit)
	end
	for i, step in STEPS do
		local b = shopButtons[tostring(step)]
		b.Visible = i == 1
	end
	local b = shopButtons[tostring(STEPS[1])]
	if d.tier >= d.max then
		b.Text, b.BackgroundColor3 = "MAXED", BAD
	elseif check.reason == "needs_training" then
		b.Text, b.BackgroundColor3 = ("Train to %s"):format(one(check.need)), BAD
	else
		b.Text, b.BackgroundColor3 = ("Buy tier %d\n$%s"):format(d.tier + 1, fmt(check.cost)), if check.ok then GOOD else BAD
	end
end

local function buildKey(): string
	local parts: { string } = { tostring(snapshot.slots), tostring(swapFrom), tostring(bulk) }
	for _, it in snapshot.items or {} do
		table.insert(parts, ("%s%s%s"):format(it.id, if it.placed then "P" else "", if it.favorite then "F" else ""))
	end
	for i = 1, snapshot.slots or 0 do
		local p = snapshot.pads and snapshot.pads[tostring(i)]
		table.insert(parts, p and p.id or "-")
	end
	local sp = snapshot.spit
	if sp then
		table.insert(parts, sp.equipped)
		for _, s in sp.styles do
			table.insert(parts, if s.unlocked then "u" else "l")
		end
	end
	return table.concat(parts, "|")
end

local order = 0
local function row(height: number): Frame
	order += 1
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(50, 46, 85)
	f.Size = UDim2.new(1, -8, 0, math.max(height, UiKit.touch() + 8))
	f.LayoutOrder = order
	f.Parent = manageList
	local c = Instance.new("UICorner")
	c.Parent = f
	return f
end

local function header(text: string): TextLabel
	order += 1
	local t = label(manageList, UDim2.new(1, -8, 0, 28), UDim2.new(), 20)
	t.Text = text
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = Color3.fromRGB(255, 220, 90)
	t.LayoutOrder = order
	return t
end

local function buildManage()
	for _, c in manageList:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	table.clear(upgradeRows)
	table.clear(bulkButtons)
	table.clear(live.pads)
	live.header, live.storage, live.estimate = nil, nil, nil
	order = 0
	local est = snapshot.offline and snapshot.offline.estimate
	live.header = header(EconomyText.header(snapshot))
	if est then
		local t = label(manageList, UDim2.new(1, -8, 0, 54), UDim2.new(), 14)
		order += 1
		t.LayoutOrder = order
		t.Text = EconomyText.estimate(snapshot)
		t.TextXAlignment = Enum.TextXAlignment.Left
		live.estimate = t
	end

	live.storage = header(EconomyText.storage(snapshot))
	local hasItems = false
	for _, it in snapshot.items or {} do
		hasItems = true
		focusKey = "item" .. it.id
		local r = row(44)
		local entry = WorldData.entry(it.creature)
		if entry then
			local icon = CreatureModel.icon(entry, if it.mutation ~= "Normal" then it.mutation else nil) -- the catalog icon: a viewport of the model
			icon.Position = UDim2.fromOffset(4, 2)
			icon.Parent = r
		end
		local name = label(r, UDim2.new(0.38, -44, 1, 0), UDim2.new(0, 48, 0, 0), 13)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = ("%s\n%s%s  sells $%s"):format(it.creature, if it.mutation ~= "Normal" then it.mutation .. " " else "", it.rarity, EconomyText.abbrev(it.price))
		if it.placed then
			local t = label(r, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.42, 0, 0, 0), 14)
			t.Text = "On a pad"
		else
			button(r, "Place", UDim2.new(0.18, 0, 1, -8), GOOD, function()
				request("place", it.id)
			end).Position = UDim2.new(0.42, 0, 0, 4)
		end
		button(r, if it.favorite then "Fav *" else "Fav", UDim2.new(0.16, 0, 1, -8), if it.favorite then Color3.fromRGB(230, 170, 40) else BAD, function()
			request("favorite", it.id, not it.favorite)
		end).Position = UDim2.new(0.62, 0, 0, 4)
		button(r, "Sell", UDim2.new(0.18, 0, 1, -8), Color3.fromRGB(200, 90, 70), function()
			request("sell", it.id)
		end).Position = UDim2.new(0.8, 0, 0, 4)
	end
	if not hasItems then
		local t = label(manageList, UDim2.new(1, -8, 0, 24), UDim2.new(), 14)
		order += 1
		t.LayoutOrder = order
		t.Text = "No creatures yet - spit, grab and run home!"
	end

	header(("Pads  (%d slots)  - tap Swap, then another pad"):format(snapshot.slots or 0))
	for i = 1, snapshot.slots or 0 do
		focusKey = "pad" .. i
		local p = snapshot.pads and snapshot.pads[tostring(i)]
		local r = row(36)
		local t = label(r, UDim2.new(0.5, 0, 1, 0), UDim2.new(0, 6, 0, 0), 14)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = EconomyText.padLine(i, p)
		live.pads[i] = t
		if swapFrom and swapFrom ~= i then
			button(r, "Move here", UDim2.new(0.3, 0, 1, -8), GOOD, function()
				request("swap", swapFrom, i)
				swapFrom = nil
			end).Position = UDim2.new(0.68, 0, 0, 4)
		elseif swapFrom == i then
			button(r, "Cancel", UDim2.new(0.3, 0, 1, -8), BAD, function()
				swapFrom = nil
				builtKey = ""
				ShopClient.render()
			end).Position = UDim2.new(0.68, 0, 0, 4)
		elseif p then
			button(r, "Swap", UDim2.new(0.18, 0, 1, -8), Color3.fromRGB(90, 130, 220), function()
				swapFrom = i
				builtKey = ""
				ShopClient.render()
			end).Position = UDim2.new(0.52, 0, 0, 4)
			button(r, "Take off", UDim2.new(0.26, 0, 1, -8), BAD, function()
				request("unplace", i)
			end).Position = UDim2.new(0.72, 0, 0, 4)
		end
	end

	header("Upgrades  (buy size:)")
	focusKey = "bulk"
	local sizes = row(36)
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Padding = UDim.new(0, 4)
	lay.Parent = sizes
	for index, step in STEPS do
		bulkButtons[tostring(step)] = button(sizes, if step == "MAX" then "MAX" else "+" .. tostring(step), UDim2.new(0.19, 0, 1, 0), if step == bulk then GOOD else BAD, function()
			bulk = step
			builtKey = ""
			ShopClient.render()
		end)
		bulkButtons[tostring(step)].LayoutOrder = index
	end
	for _, kind in BASE_KINDS do
		focusKey = "up" .. kind
		local r = row(48)
		local stats = label(r, UDim2.new(0.55, 0, 1, 0), UDim2.new(0, 6, 0, 0), 13)
		stats.TextXAlignment = Enum.TextXAlignment.Left
		local price = label(r, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.55, 0, 0, 0), 13)
		local buy = button(r, "Buy", UDim2.new(0.22, 0, 1, -8), BAD, function()
			request("upgrade", kind, bulk)
		end)
		buy.Position = UDim2.new(0.77, 0, 0, 4)
		upgradeRows[kind] = { price = price, buy = buy, stats = stats }
	end

	header("Spit styles (unlock by spitting into new zones, or in the Store)")
	if snapshot.spit then
		for _, s in snapshot.spit.styles do
			focusKey = "style" .. s.id
			local r = row(34)
			local t = label(r, UDim2.new(0.6, 0, 1, 0), UDim2.new(0, 6, 0, 0), 14)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Text = if s.unlocked then s.name else if s.store then s.name .. "  (Store)" else ("%s  (reach %s)"):format(s.name, s.zone)
			local equipped = snapshot.spit.equipped == s.id
			local b = button(r, if equipped then "Equipped" else if s.unlocked then "Equip" else "Locked", UDim2.new(0.3, 0, 1, -8), if equipped then Color3.fromRGB(230, 170, 40) else if s.unlocked then GOOD else BAD, function()
				request("equipSpit", s.id)
			end)
			b.Position = UDim2.new(0.66, 0, 0, 4)
		end
	end
end

local function refreshManage()
	if not manageOpen then
		return
	end
	local key = buildKey()
	if key ~= builtKey then
		local pos = manageList.CanvasPosition
		local before = {}
		for _, d in manageList:GetDescendants() do
			if d:IsA("GuiButton") then
				table.insert(before, d.Name)
			end
		end
		local sel = GuiService.SelectedObject
		local keep = if sel and sel:IsDescendantOf(manageList) then sel.Name else nil
		builtKey = key
		buildManage()
		manageList.CanvasPosition = pos
		if keep then -- controller focus: the same button, else the one that took its place, else the next best
			local found = manageList:FindFirstChild(keep, true)
			local after = {}
			for _, d in manageList:GetDescendants() do
				if d:IsA("GuiButton") then
					table.insert(after, d)
				end
			end
			if swapFrom and not found then
				for _, d in after do
					if d.Name:find("|Movehere", 1, true) then
						found = d
						break
					end
				end
			end
			if not found then
				local at = table.find(before, keep) or 1
				found = after[math.min(at, #after)]
			end
			GuiService.SelectedObject = found
		end
	end
	-- Follow the snapshot: capacity, income and the daily estimate change with purchases while the
	-- panel is open, and the key above ignores them on purpose (it only tracks structure).
	if live.header then
		live.header.Text = EconomyText.header(snapshot)
	end
	if live.storage then
		live.storage.Text = EconomyText.storage(snapshot)
	end
	if live.estimate then
		live.estimate.Text = EconomyText.estimate(snapshot)
	end
	for i, t in live.pads do
		t.Text = EconomyText.padLine(i, snapshot.pads and snapshot.pads[tostring(i)])
	end
	for kind, r in upgradeRows do
		local up = snapshot.upgrades and snapshot.upgrades[kind]
		if up then
			local text, ok = bulkInfo(kind, bulk)
			r.stats.Text = if up.next then ("%s  Lv %d/%d\n%s -> %s"):format(UPGRADE_NAMES[kind], up.level, up.max, tostring(math.floor(up.current * 1000) / 1000), tostring(math.floor(up.next * 1000) / 1000)) else ("%s  Lv %d (max)"):format(UPGRADE_NAMES[kind], up.level)
			r.price.Text = text
			r.buy.BackgroundColor3 = if ok then GOOD else BAD
		end
	end
end

function ShopClient.notice(text: string)
	Hud.notice(text)
end

local function refresh()
	ClientState.assist = snapshot.assist or 0
	Hud.setSnapshot(snapshot)
	refreshShop()
	refreshManage()
end

function ShopClient.render()
	refresh()
end

function ShopClient.build()
	shopFrame, shopTitle = UiKit.panel("Shop", "Shop", function()
		Menus.close()
	end, function()
		return if openKind == "SpitPlatform" then SPIT_SHOP_HEIGHT else SHOP_HEIGHT -- the Spit shop also lists styles
	end)
	shopStats = label(shopFrame, UDim2.new(1, -20, 0, 80), UDim2.new(0, 10, 0, 48), 17)
	shopStats.TextXAlignment = Enum.TextXAlignment.Left
	local rowF = Instance.new("Frame")
	rowF.BackgroundTransparency = 1
	rowF.Size = UDim2.new(1, -20, 0, 70)
	rowF.Position = UDim2.new(0, 10, 0, 134)
	rowF.Parent = shopFrame
	UiKit.tall(rowF, 70, 10)
	quantumList = UiKit.scroller(shopFrame, 240, 40)
	quantumList.Name = "QuantumOffers"
	Offers.onChanged(refreshShop)
	styleList = Instance.new("ScrollingFrame")
	styleList.Name = "SpitStyles"
	styleList.BackgroundTransparency = 1
	styleList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	styleList.CanvasSize = UDim2.new()
	styleList.ScrollBarThickness = 6
	styleList.Visible = false
	styleList.Parent = shopFrame
	local styleLayout = Instance.new("UIListLayout")
	styleLayout.SortOrder = Enum.SortOrder.LayoutOrder
	styleLayout.Padding = UDim.new(0, 4)
	styleLayout.Parent = styleList
	UiKit.onLayout(function() -- content starts below the (scaled) close button
		local h = UiKit.headerHeight()
		shopStats.Position = UDim2.new(0, 10, 0, h)
		rowF.Position = UDim2.new(0, 10, 0, h + 82)
		quantumList.Position = UDim2.new(0, 10, 0, h + 82 + UiKit.touch() + 30)
		quantumList.Size = UDim2.new(1, -20, 1, -(h + 82 + UiKit.touch() + 30 + 40))
		styleList.Position = UDim2.new(0, 10, 0, h + 82 + UiKit.touch() + 30)
		styleList.Size = UDim2.new(1, -20, 1, -(h + 82 + UiKit.touch() + 30 + 40))
	end, rowF)
	feedback = label(shopFrame, UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 1, -34), 15)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- by default children sort by Name ("+1", "+10", "+25", "+5", "MAX")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rowF
	for index, step in STEPS do
		local b = button(rowF, "", UDim2.new(if index == 1 then 1 else 0.2, -4, 1, 0), BAD, function()
			if openKind then
				Remotes.get("TrainingRequest"):FireServer("buy", openKind) -- the track name only; the server prices it
			end
		end)
		b.Name = tostring(step)
		b.LayoutOrder = index
		UiKit.setText(b, 14)
		shopButtons[tostring(step)] = b
	end
	Menus.register("shop", shopFrame, nil, function()
		openKind = nil
	end)

	manage = UiKit.panel("Inventory", "Your base", function()
		Menus.close()
	end)
	manageList = UiKit.scroller(manage, 52, 40)
	manageFeedback = label(manage, UDim2.new(1, -140, 0, 30), UDim2.new(0, 10, 1, -34), 15) -- room for Equip best on the right
	-- "Equip best" sits beside the "No space available" message: the server puts your strongest creatures (money/s)
	-- on the pads and the weaker ones go back to storage.
	equipBestButton = button(manage, "Equip best", UDim2.new(0, 120, 0, 30), Color3.fromRGB(230, 170, 40), function()
		equipBestButton.Visible = false
		request("equipBest")
	end)
	equipBestButton.AnchorPoint = Vector2.new(1, 1) -- bottom-aligned: the touch minimum makes it taller than the label
	equipBestButton.Position = UDim2.new(1, -10, 1, -4)
	equipBestButton.Visible = false
	Menus.register("inventory", manage, function()
		manageOpen = true
		builtKey = ""
		refresh()
	end, function()
		manageOpen = false
		swapFrom = nil
	end)
	Menus.registerButton({ id = "inventory", side = "left", label = "Items", icon = "🎒", order = 10, available = function()
		return true
	end })
	UiKit.onLayout(function()
		if manageOpen then
			builtKey = ""
			refresh()
		end
	end)
end

function ShopClient.start()
	ShopClient.build()
	Remotes.get("EconomySync").OnClientEvent:Connect(function(s: { [string]: any })
		snapshot = s
		refresh()
	end)
	TrainingFx.onSnapshot(refreshShop)
	Remotes.get("TrainingReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any)
		if action ~= "buy" then
			return
		end
		Sfx.play(if ok then "Purchase" else "Denied")
		feedback.Text = if ok then ("Tier %d for $%s"):format(data.tier or 0, fmt(data.cost or 0)) else (REASONS[reason or ""] or "Could not do that")
		feedback.TextColor3 = if ok then Color3.fromRGB(130, 255, 150) else Color3.fromRGB(255, 130, 120)
	end)
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if TRACK_OF[kind] then
			openKind = TRACK_OF[kind]
			Offers.refresh()
			feedback.Text = ""
			UiKit.refit(shopFrame) -- taller for the Spit shop's style list
			refresh()
			Menus.open("shop")
		elseif kind == "Manage" then
			Menus.open("inventory")
		end
	end)
	Remotes.get("EconomyReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any)
		if action == "seenSpit" then
			return -- the style notice's bookkeeping: no sound, no feedback line
		end
		local text: string
		if ok then
			if action == "upgrade" then
				text = ("Bought +%d for $%s"):format(data.count or 0, fmt(data.cost or 0))
			elseif action == "equipSpit" then
				text = "Spit style equipped"
			elseif action == "equipBest" then
				text = ("Equipped your best: %d on, %d back to storage"):format(#(data.placed or {}), #(data.removed or {}))
			elseif action == "sell" or action == "sellSpare" then
				text = ("Sold for $%s"):format(EconomyText.abbrev(data.price or 0))
			else
				text = "Done"
			end
		else
			text = REASONS[reason or ""] or "Could not do that"
		end
		Sfx.play(if ok and (action == "upgrade" or action == "sell" or action == "sellSpare") then "Purchase" elseif ok then "Click" else "Denied")
		local col = if ok then Color3.fromRGB(130, 255, 150) else Color3.fromRGB(255, 130, 120)
		feedback.Text, feedback.TextColor3 = text, col
		manageFeedback.Text, manageFeedback.TextColor3 = text, col
		equipBestButton.Visible = action == "place" and not ok and reason == "base_full"
	end)
end

return ShopClient
