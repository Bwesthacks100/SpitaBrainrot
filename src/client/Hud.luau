--!strict
-- The always-visible interface: stats (cash, rate, power, speed, luck), the top banner (notices,
-- offline earnings, best spit) and the left/right menu rails. Positions come from UiLayout via
-- UiKit; buttons come from the Menus registry and only available menus are drawn. During a pursuit
-- everything collapses so the chase HUD (RUN, carried creature, wall, safety) is all that is left.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UiLayout = require(Shared:WaitForChild("UiLayout"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))

local Hud = {}

local statsFrame: Frame
local statsMain: TextLabel
local statsSub: TextLabel
local bannerFrame: Frame
local bannerText: TextLabel
local rails: { [string]: Frame } = {}
local snapshot: { [string]: any } = {}
local collapsed = false
local noticeText: string? = nil
local noticeToken = 0

local function fmt(n: number): string
	return UiKit.fmt(n)
end

local function place(f: GuiObject, r: UiLayout.Rect)
	f.Position = UDim2.fromOffset(r.x, r.y)
	f.Size = UDim2.fromOffset(r.w, r.h)
end

local function railButton(parent: Frame, b: Menus.RailButton, size: number, index: number, perColumn: number, right: boolean)
	local col = (index - 1) // perColumn
	local row = (index - 1) % perColumn
	local step = size + Config.Ui.RailGap
	local btn = UiKit.button(parent, "", UDim2.fromOffset(size, size), Color3.fromRGB(70, 90, 190), function()
		Menus.toggle(b.id)
	end)
	btn.Name = "Rail_" .. b.id
	btn.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
	btn.Position = if right then UDim2.new(1, -col * step, 0, row * step) else UDim2.fromOffset(col * step, row * step)
	local icon = UiKit.label(btn, UDim2.new(1, 0, 0.58, 0), UDim2.new(), 30)
	icon.Text = b.icon
	local text = UiKit.label(btn, UDim2.new(1, -4, 0.38, 0), UDim2.new(0, 2, 0.6, 0), 16)
	text.Text = b.label
	text.TextScaled = true
	if b.badge then
		local n = b.badge()
		if n > 0 then
			local dot = UiKit.label(btn, UDim2.fromOffset(24, 24), UDim2.new(1, -12, 0, -8), 14)
			dot.BackgroundTransparency = 0
			dot.BackgroundColor3 = Color3.fromRGB(235, 64, 52)
			dot.Text = tostring(n)
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(1, 0)
			c.Parent = dot
		end
	end
end

local builtRails = ""

-- Rebuilt only when the set of available buttons or the layout changes, so a press never destroys
-- the button that is handling it and controller focus stays put.
local function rebuildRails(force: boolean?)
	local l = UiKit.layout
	if not l then
		return
	end
	local parts = { tostring(l.button), tostring(l.leftRail.perColumn), tostring(l.rightRail.perColumn) }
	for _, side in { "left", "right" } do
		for _, b in Menus.buttons(side) do
			table.insert(parts, side .. b.id .. (if b.badge then tostring(b.badge()) else ""))
		end
	end
	local key = table.concat(parts, "|")
	if key == builtRails and not force then
		return
	end
	builtRails = key
	for side, frame in rails do
		for _, c in frame:GetChildren() do
			c:Destroy()
		end
		local list = Menus.buttons(side)
		local rail = if side == "left" then l.leftRail else l.rightRail
		for i, b in list do
			railButton(frame, b, l.button, i, rail.perColumn, side == "right")
		end
	end
end

local function layoutRails(l: UiLayout.Layout)
	if rails.left then
		rails.left.Position = UDim2.fromOffset(l.left.x, l.left.y)
		rails.left.Size = UDim2.fromOffset(l.leftRail.width, l.leftRail.height)
		rails.right.Position = UDim2.fromOffset(l.right.x + l.right.w, l.right.y)
		rails.right.Size = UDim2.fromOffset(l.rightRail.width, l.rightRail.height)
	end
end

local function refreshStats()
	local l = UiKit.layout
	local money, rate = snapshot.money or 0, snapshot.effectiveRate or 0
	local luck = snapshot.upgrades and snapshot.upgrades.Luck and snapshot.upgrades.Luck.current or 0
	statsMain.TextScaled = not (l and l.statsTop)
	statsMain.Size = if l and l.statsTop then UDim2.new(1, -16, 1, 0) else UDim2.new(1, -16, 0.4, 0)
	statsMain.Position = if l and l.statsTop then UDim2.fromOffset(8, 0) else UDim2.fromOffset(8, 4)
	if l and l.statsTop then
		statsMain.TextSize = math.max(22, math.ceil(Config.Ui.TextMinPixels / l.scale)) -- a real font size, not scaled to fit
		statsMain.Text = ("$%s (+$%s/s)  Pow %s  Spd %s"):format(fmt(money), fmt(rate), fmt(ClientState.power), fmt(ClientState.speedLevel))
		statsSub.Text = ""
	else
		statsMain.Text = ("$%s   +$%s/s"):format(fmt(money), fmt(rate))
		statsSub.Text = ("Power %s    Speed %s\nLuck %d%%    Pads %d"):format(fmt(ClientState.power), fmt(ClientState.speedLevel), math.floor(luck * 100 + 0.5), snapshot.slots or 0)
	end
end

local function refreshBanner()
	local text: string? = noticeText
	local off = snapshot.offline
	if not text and off and off.pending and off.pending > 0 then
		text = ("Welcome back! +$%s earned (%.1f h away)\nClaim at your Offline Chest. A full day is about $%s."):format(
			fmt(off.pending), (off.away or 0) / 3600, fmt(off.estimate and off.estimate.perDay or 0))
	end
	if not text and ClientState.bestDistance > 0 then
		text = ("Best spit: %s studs"):format(fmt(ClientState.bestDistance))
	end
	bannerFrame.Visible = text ~= nil and not collapsed
	bannerText.Text = text or ""
	local l = UiKit.layout
	bannerText.TextSize = math.max(15, if l then math.ceil(Config.Ui.TextMinPixels / l.scale) else 15)
end

function Hud.refresh()
	if not statsFrame then
		return
	end
	statsFrame.Visible = not collapsed
	for _, f in rails do
		f.Visible = not collapsed
	end
	refreshStats()
	refreshBanner()
end

function Hud.setSnapshot(s: { [string]: any })
	snapshot = s
	Hud.refresh()
end

function Hud.notice(text: string)
	noticeToken += 1
	local token = noticeToken
	noticeText = text
	Hud.refresh()
	task.delay(Config.Ui.NoticeSeconds, function()
		if noticeToken == token then
			noticeText = nil
			Hud.refresh()
		end
	end)
end

-- Whether the chase has collapsed the HUD (notices would not be seen).
function Hud.inPursuit(): boolean
	return collapsed
end

-- True while the player is being chased: only the chase HUD stays.
function Hud.setPursuit(on: boolean)
	if on == collapsed then
		return
	end
	collapsed = on
	if on then
		Menus.close()
	end
	Hud.refresh()
end

function Hud.collapsed(): boolean
	return collapsed
end

function Hud.build()
	local canvas = UiKit.build()
	statsFrame = Instance.new("Frame")
	statsFrame.Name = "Stats"
	statsFrame.BackgroundColor3 = UiKit.colors.panel
	statsFrame.BackgroundTransparency = 0.25
	statsFrame.Parent = canvas
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0, 12)
	c1.Parent = statsFrame
	statsMain = UiKit.label(statsFrame, UDim2.new(1, -16, 0.4, 0), UDim2.fromOffset(8, 4), 22)
	statsMain.TextXAlignment = Enum.TextXAlignment.Left
	statsMain.TextColor3 = UiKit.colors.money
	statsMain.TextScaled = true
	statsSub = UiKit.label(statsFrame, UDim2.new(1, -16, 0.55, 0), UDim2.new(0, 8, 0.43, 0), 18)
	statsSub.TextXAlignment = Enum.TextXAlignment.Left

	bannerFrame = Instance.new("Frame")
	bannerFrame.Name = "Banner"
	bannerFrame.BackgroundColor3 = UiKit.colors.panel
	bannerFrame.BackgroundTransparency = 0.2
	bannerFrame.Visible = false
	bannerFrame.Parent = canvas
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0, 12)
	c2.Parent = bannerFrame
	bannerText = UiKit.label(bannerFrame, UDim2.new(1, -12, 1, -4), UDim2.fromOffset(6, 2), 16)
	bannerText.TextXAlignment = Enum.TextXAlignment.Center

	for _, side in { "left", "right" } do
		local f = Instance.new("Frame")
		f.Name = "Rail_" .. side
		f.BackgroundTransparency = 1
		f.AnchorPoint = Vector2.new(if side == "right" then 1 else 0, 0)
		f.Parent = canvas
		rails[side] = f
	end

	UiKit.onLayout(function(l)
		place(statsFrame, l.stats)
		place(bannerFrame, l.banner)
		layoutRails(l)
		rebuildRails(true)
		Hud.refresh()
	end)
	Menus.onChange(function()
		UiKit.setRailCounts(#Menus.buttons("left"), #Menus.buttons("right"))
		rebuildRails()
	end)
	UiKit.setRailCounts(#Menus.buttons("left"), #Menus.buttons("right"))
end

return Hud
