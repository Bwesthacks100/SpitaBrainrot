--!strict
-- Minimal economy interface (the full interface is the Interface task): cash and rate, the offline
-- summary with the daily estimate, the Power/Speed shop panel (+1/+5/+10/+25/MAX with the real price
-- and affordability of each button) and a base management panel opened at the Storage station:
-- stored creatures (place, favourite, sell), pads (take off, swap), every upgrade, spit styles.
-- Display only: every action is a request the server validates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local CreatureModel = require(Shared:WaitForChild("CreatureModel"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local ShopClient = {}

local gui: ScreenGui
local cash: TextLabel
local offlineFrame: Frame
local offlineText: TextLabel
local shopFrame: Frame
local shopTitle: TextLabel
local shopStats: TextLabel
local feedback: TextLabel
local manage: Frame
local manageList: ScrollingFrame
local manageFeedback: TextLabel
local notice: TextLabel
local shopButtons: { [string]: TextButton } = {}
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
	base_full = "Base is full - buy Base Capacity", pad_taken = "That pad is taken", locked = "Spit further to unlock",
	already_placed = "Already placed", not_your_base = "That is not your base", storage_full = "Storage full",
}
local UPGRADE_NAMES: { [string]: string } = {
	Luck = "Luck", Offline = "Offline Rate", Storage = "Storage", Base = "Base Capacity", Mutation = "Mutation Chance",
	Assist = "Charge Assist", Income = "Income", Power = "Spit Power", Speed = "Running Speed",
}
local BASE_KINDS = { "Base", "Income", "Offline", "Storage", "Luck", "Mutation", "Assist" }

local function fmt(n: number): string
	if n >= 1e12 then
		return ("%.2e"):format(n)
	end
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

local function label(parent: Instance, size: UDim2, pos: UDim2, textSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size, t.Position = size, pos
	t.Font = Enum.Font.FredokaOne
	t.TextSize = textSize
	t.TextWrapped = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Parent = parent
	return t
end

local function button(parent: Instance, text: string, size: UDim2, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Text = text
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 16
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextWrapped = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.Parent = b
	b.Activated:Connect(onClick)
	return b
end

local function panel(name: string, size: UDim2, pos: UDim2, maxSize: Vector2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size, f.Position = size, pos
	f.BackgroundColor3 = Color3.fromRGB(30, 28, 55)
	f.BackgroundTransparency = 0.08
	f.Visible = false
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = f
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = maxSize
	cap.Parent = f
	return f
end

local GOOD, BAD = Color3.fromRGB(70, 190, 100), Color3.fromRGB(110, 90, 100)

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

local function refreshShop()
	local kind = openKind
	local up = kind and snapshot.upgrades and snapshot.upgrades[kind]
	if not (kind and up) then
		shopFrame.Visible = false
		return
	end
	shopFrame.Visible = true
	shopTitle.Text = if kind == "Power" then "Spit Power Shop" else "Running Speed Shop"
	if up.next then
		shopStats.Text = ("Level %d / %d\nNow: %s  ->  Next: %s\nYou have $%s"):format(up.level, up.max, tostring(math.floor(up.current * 10) / 10), tostring(math.floor(up.next * 10) / 10), fmt(snapshot.money or 0))
	else
		shopStats.Text = ("Level %d (max)\nNow: %s"):format(up.level, tostring(math.floor(up.current * 10) / 10))
	end
	for _, step in STEPS do
		local b = shopButtons[tostring(step)]
		local text, ok = bulkInfo(kind, step)
		b.Text = text
		b.BackgroundColor3 = if ok then GOOD else BAD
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
	f.Size = UDim2.new(1, -8, 0, height)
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
		local r = row(44)
		local entry = WorldData.entry(it.creature)
		if entry then
			local icon = CreatureModel.icon(entry) -- the catalog icon: a viewport of the model
			icon.Position = UDim2.fromOffset(4, 2)
			icon.Parent = r
		end
		local name = label(r, UDim2.new(0.38, -44, 1, 0), UDim2.new(0, 48, 0, 0), 13)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Text = ("%s\n%s%s  sells $%s"):format(it.creature, if it.mutation ~= "Normal" then it.mutation .. " " else "", it.rarity, fmt(it.price))
		if it.placed then
			local t = label(r, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.42, 0, 0, 0), 14)
			t.Text = "On a pad"
		else
			button(r, "Place", UDim2.new(0.18, 0, 0, 34), GOOD, function()
				request("place", it.id)
			end).Position = UDim2.new(0.42, 0, 0, 5)
		end
		button(r, if it.favorite then "Fav *" else "Fav", UDim2.new(0.16, 0, 0, 34), if it.favorite then Color3.fromRGB(230, 170, 40) else BAD, function()
			request("favorite", it.id, not it.favorite)
		end).Position = UDim2.new(0.62, 0, 0, 5)
		button(r, "Sell", UDim2.new(0.18, 0, 0, 34), Color3.fromRGB(200, 90, 70), function()
			request("sell", it.id)
		end).Position = UDim2.new(0.8, 0, 0, 5)
	end
	if not hasItems then
		local t = label(manageList, UDim2.new(1, -8, 0, 24), UDim2.new(), 14)
		order += 1
		t.LayoutOrder = order
		t.Text = "No creatures yet - spit, grab and run home!"
	end

	header(("Pads  (%d slots)  - tap Swap, then another pad"):format(snapshot.slots or 0))
	for i = 1, snapshot.slots or 0 do
		local p = snapshot.pads and snapshot.pads[tostring(i)]
		local r = row(36)
		local t = label(r, UDim2.new(0.5, 0, 1, 0), UDim2.new(0, 6, 0, 0), 14)
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.Text = EconomyText.padLine(i, p)
		live.pads[i] = t
		if swapFrom and swapFrom ~= i then
			button(r, "Move here", UDim2.new(0.3, 0, 0, 28), GOOD, function()
				request("swap", swapFrom, i)
				swapFrom = nil
			end).Position = UDim2.new(0.68, 0, 0, 4)
		elseif swapFrom == i then
			button(r, "Cancel", UDim2.new(0.3, 0, 0, 28), BAD, function()
				swapFrom = nil
				builtKey = ""
				ShopClient.render()
			end).Position = UDim2.new(0.68, 0, 0, 4)
		elseif p then
			button(r, "Swap", UDim2.new(0.18, 0, 0, 28), Color3.fromRGB(90, 130, 220), function()
				swapFrom = i
				builtKey = ""
				ShopClient.render()
			end).Position = UDim2.new(0.52, 0, 0, 4)
			button(r, "Take off", UDim2.new(0.26, 0, 0, 28), BAD, function()
				request("unplace", i)
			end).Position = UDim2.new(0.72, 0, 0, 4)
		end
	end

	header("Upgrades  (buy size:)")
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
		local r = row(48)
		local stats = label(r, UDim2.new(0.55, 0, 1, 0), UDim2.new(0, 6, 0, 0), 13)
		stats.TextXAlignment = Enum.TextXAlignment.Left
		local price = label(r, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.55, 0, 0, 0), 13)
		local buy = button(r, "Buy", UDim2.new(0.22, 0, 0, 36), BAD, function()
			request("upgrade", kind, bulk)
		end)
		buy.Position = UDim2.new(0.77, 0, 0, 6)
		upgradeRows[kind] = { price = price, buy = buy, stats = stats }
	end

	header("Spit styles (unlock by spitting into new zones)")
	if snapshot.spit then
		for _, s in snapshot.spit.styles do
			local r = row(34)
			local t = label(r, UDim2.new(0.6, 0, 1, 0), UDim2.new(0, 6, 0, 0), 14)
			t.TextXAlignment = Enum.TextXAlignment.Left
			t.Text = if s.unlocked then s.name else ("%s  (reach %s)"):format(s.name, s.zone)
			local equipped = snapshot.spit.equipped == s.id
			local b = button(r, if equipped then "Equipped" else if s.unlocked then "Equip" else "Locked", UDim2.new(0.3, 0, 0, 26), if equipped then Color3.fromRGB(230, 170, 40) else if s.unlocked then GOOD else BAD, function()
				request("equipSpit", s.id)
			end)
			b.Position = UDim2.new(0.66, 0, 0, 4)
		end
	end
end

local function refreshManage()
	if not manageOpen then
		manage.Visible = false
		return
	end
	manage.Visible = true
	local key = buildKey()
	if key ~= builtKey then
		local pos = manageList.CanvasPosition
		builtKey = key
		buildManage()
		manageList.CanvasPosition = pos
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

local noticeToken = 0
function ShopClient.notice(text: string)
	noticeToken += 1
	local token = noticeToken
	notice.Text = text
	notice.Visible = true
	task.delay(4, function()
		if noticeToken == token then
			notice.Visible = false
		end
	end)
end

local function refresh()
	ClientState.assist = snapshot.assist or 0
	cash.Text = ("$%s   +$%s/s"):format(fmt(snapshot.money or 0), fmt(snapshot.effectiveRate or 0))
	local off = snapshot.offline
	if off and off.pending and off.pending > 0 then
		offlineFrame.Visible = true
		offlineText.Text = ("Welcome back! You earned $%s while away (%.1f h).\nAway for a full day you would earn about $%s.\n%s\nWalk to your Offline Chest to claim."):format(
			fmt(off.pending), (off.away or 0) / 3600, fmt(off.estimate and off.estimate.perDay or 0), off.estimate and off.estimate.explain or "")
	else
		offlineFrame.Visible = false
	end
	refreshShop()
	refreshManage()
end

function ShopClient.render()
	refresh()
end

function ShopClient.build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ShopHud"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	cash = label(gui, UDim2.new(0, 260, 0, 34), UDim2.new(0, 12, 1, -190), 22)
	cash.TextXAlignment = Enum.TextXAlignment.Left
	cash.TextColor3 = Color3.fromRGB(130, 255, 150)

	notice = label(gui, UDim2.new(0.8, 0, 0, 36), UDim2.new(0.1, 0, 0, 60), 20)
	notice.TextColor3 = Color3.fromRGB(255, 130, 120)
	notice.Visible = false
	offlineFrame = panel("Offline", UDim2.new(0.6, 0, 0, 150), UDim2.new(0.2, 0, 0, 90), Vector2.new(460, 170))
	offlineText = label(offlineFrame, UDim2.new(1, -20, 1, -10), UDim2.new(0, 10, 0, 5), 15)

	shopFrame = panel("Shop", UDim2.new(0.8, 0, 0, 240), UDim2.new(0.1, 0, 0.28, 0), Vector2.new(460, 260))
	shopTitle = label(shopFrame, UDim2.new(1, -50, 0, 30), UDim2.new(0, 10, 0, 5), 24)
	shopStats = label(shopFrame, UDim2.new(1, -20, 0, 80), UDim2.new(0, 10, 0, 38), 17)
	feedback = label(shopFrame, UDim2.new(1, -20, 0, 24), UDim2.new(0, 10, 0, 208), 15)
	button(shopFrame, "X", UDim2.fromOffset(32, 32), BAD, function()
		openKind = nil
		refresh()
	end).Position = UDim2.new(1, -38, 0, 4)
	local rowF = Instance.new("Frame")
	rowF.BackgroundTransparency = 1
	rowF.Size = UDim2.new(1, -20, 0, 70)
	rowF.Position = UDim2.new(0, 10, 0, 130)
	rowF.Parent = shopFrame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.SortOrder = Enum.SortOrder.LayoutOrder -- by default children sort by Name ("+1", "+10", "+25", "+5", "MAX")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = rowF
	for index, step in STEPS do
		local b = button(rowF, "", UDim2.new(0.2, -4, 1, 0), BAD, function()
			if openKind then
				request("upgrade", openKind, step)
			end
		end)
		b.Name = tostring(step)
		b.LayoutOrder = index
		b.TextSize = 14
		shopButtons[tostring(step)] = b
	end

	manage = panel("Manage", UDim2.new(0.92, 0, 0.8, 0), UDim2.new(0.04, 0, 0.08, 0), Vector2.new(560, 640))
	manageList = Instance.new("ScrollingFrame")
	manageList.Size = UDim2.new(1, -12, 1, -78)
	manageList.Position = UDim2.new(0, 6, 0, 40)
	manageList.BackgroundTransparency = 1
	manageList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	manageList.CanvasSize = UDim2.new()
	manageList.ScrollBarThickness = 6
	manageList.Parent = manage
	local ml = Instance.new("UIListLayout")
	ml.SortOrder = Enum.SortOrder.LayoutOrder
	ml.Padding = UDim.new(0, 4)
	ml.Parent = manageList
	local title = label(manage, UDim2.new(1, -60, 0, 32), UDim2.new(0, 10, 0, 4), 22)
	title.Text = "Your base"
	title.TextXAlignment = Enum.TextXAlignment.Left
	manageFeedback = label(manage, UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 1, -34), 15)
	button(manage, "X", UDim2.fromOffset(32, 32), BAD, function()
		manageOpen = false
		swapFrom = nil
		refresh()
	end).Position = UDim2.new(1, -38, 0, 4)
end

function ShopClient.start()
	ShopClient.build()
	Remotes.get("EconomySync").OnClientEvent:Connect(function(s: { [string]: any })
		snapshot = s
		refresh()
	end)
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if kind == "Power" or kind == "Speed" then
			openKind = kind
			feedback.Text = ""
			refresh()
		elseif kind == "Manage" then
			manageOpen = true
			builtKey = ""
			refresh()
		end
	end)
	Remotes.get("EconomyReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any)
		local text: string
		if ok then
			if action == "upgrade" then
				text = ("Bought +%d for $%s"):format(data.count or 0, fmt(data.cost or 0))
			elseif action == "sell" or action == "sellSpare" then
				text = ("Sold for $%s"):format(fmt(data.price or 0))
			else
				text = "Done"
			end
		else
			text = REASONS[reason or ""] or "Could not do that"
		end
		local col = if ok then Color3.fromRGB(130, 255, 150) else Color3.fromRGB(255, 130, 120)
		feedback.Text, feedback.TextColor3 = text, col
		manageFeedback.Text, manageFeedback.TextColor3 = text, col
	end)
end

return ShopClient
