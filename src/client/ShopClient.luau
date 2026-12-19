--!strict
-- Minimal economy display and shop prompt UI (the full interface is the Interface task). Shows cash
-- and rate, the offline-claim summary, and a +1/+5/+10/+25/MAX shop panel opened by a stand prompt.
-- Display only: every purchase is a request the server validates.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local ShopClient = {}

local gui: ScreenGui
local cash: TextLabel
local offlineFrame: Frame
local offlineText: TextLabel
local shopFrame: Frame
local shopTitle: TextLabel
local shopStats: TextLabel
local feedback: TextLabel
local buttons: { [string]: TextButton } = {}
local snapshot: { [string]: any } = {}
local openKind: string? = nil

local STEPS = { 1, 5, 10, 25, "MAX" }
local REASONS: { [string]: string } = {
	unaffordable = "Not enough cash", max_level = "Already maxed", too_far = "Walk closer to the stand",
	bad_count = "Pick a size", nothing = "Nothing to claim", no_profile = "Still loading",
}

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

local function panel(name: string, size: UDim2, pos: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.Size, f.Position = size, pos
	f.BackgroundColor3 = Color3.fromRGB(30, 28, 55)
	f.BackgroundTransparency = 0.1
	f.Visible = false
	f.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = f
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(360, 400)
	cap.Parent = f
	return f
end

local function refresh()
	cash.Text = ("$%s   +$%s/s"):format(fmt(snapshot.money or 0), fmt(snapshot.effectiveRate or 0))
	local off = snapshot.offline
	if off and off.pending and off.pending > 0 then
		offlineFrame.Visible = true
		offlineText.Text = ("Welcome back! You earned $%s while away (%s away).\n%s\nWalk to your Offline Chest to claim."):format(
			fmt(off.pending), string.format("%.1f h", (off.away or 0) / 3600), off.estimate and off.estimate.explain or "")
	else
		offlineFrame.Visible = false
	end
	local kind = openKind
	local up = kind and snapshot.upgrades and snapshot.upgrades[kind]
	if kind and up then
		shopFrame.Visible = true
		shopTitle.Text = if kind == "Power" then "Spit Power Shop" else "Running Speed Shop"
		if up.next then
			shopStats.Text = ("Level %d\nNow: %s  ->  Next: %s\nPrice: $%s"):format(up.level, tostring(up.current), tostring(up.next), fmt(up.cost))
		else
			shopStats.Text = ("Level %d (max)\nNow: %s"):format(up.level, tostring(up.current))
		end
		local money = snapshot.money or 0
		for _, b in buttons do
			local affordable = up.next ~= nil and (money >= (up.cost or math.huge))
			b.BackgroundColor3 = if affordable then Color3.fromRGB(70, 190, 100) else Color3.fromRGB(110, 90, 100)
		end
	else
		shopFrame.Visible = false
	end
end

function ShopClient.build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ShopHud"
	gui.ResetOnSpawn = false
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	cash = label(gui, UDim2.new(0, 260, 0, 34), UDim2.new(0, 12, 1, -190), 22)
	cash.TextXAlignment = Enum.TextXAlignment.Left
	cash.TextColor3 = Color3.fromRGB(130, 255, 150)

	offlineFrame = panel("Offline", UDim2.new(0.5, 0, 0, 120), UDim2.new(0.25, 0, 0, 90))
	offlineText = label(offlineFrame, UDim2.new(1, -20, 1, -10), UDim2.new(0, 10, 0, 5), 16)

	shopFrame = panel("Shop", UDim2.new(0.6, 0, 0, 230), UDim2.new(0.2, 0, 0.3, 0))
	shopTitle = label(shopFrame, UDim2.new(1, -40, 0, 30), UDim2.new(0, 10, 0, 5), 24)
	shopStats = label(shopFrame, UDim2.new(1, -20, 0, 80), UDim2.new(0, 10, 0, 38), 18)
	feedback = label(shopFrame, UDim2.new(1, -20, 0, 24), UDim2.new(0, 10, 0, 200), 16)
	local close = Instance.new("TextButton")
	close.Text = "X"
	close.Size = UDim2.fromOffset(30, 30)
	close.Position = UDim2.new(1, -35, 0, 5)
	close.Font = Enum.Font.FredokaOne
	close.TextSize = 18
	close.Parent = shopFrame
	close.Activated:Connect(function()
		openKind = nil
		refresh()
	end)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -20, 0, 50)
	row.Position = UDim2.new(0, 10, 0, 130)
	row.Parent = shopFrame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.Parent = row
	for _, step in STEPS do
		local b = Instance.new("TextButton")
		b.Name = tostring(step)
		b.Size = UDim2.new(1 / #STEPS, -6, 1, 0)
		b.Text = if step == "MAX" then "MAX" else "+" .. tostring(step)
		b.Font = Enum.Font.FredokaOne
		b.TextSize = 18
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = row
		local c = Instance.new("UICorner")
		c.Parent = b
		b.Activated:Connect(function()
			if openKind then
				Remotes.get("EconomyRequest"):FireServer("upgrade", openKind, step)
			end
		end)
		buttons[tostring(step)] = b
	end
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
		end
	end)
	Remotes.get("EconomyReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any)
		if action == "upgrade" then
			feedback.Text = if ok then ("Bought +%d for $%s"):format(data.count or 0, fmt(data.cost or 0)) else (REASONS[reason or ""] or "Could not buy")
			feedback.TextColor3 = if ok then Color3.fromRGB(130, 255, 150) else Color3.fromRGB(255, 130, 120)
		end
	end)
end

return ShopClient
