--!strict
-- Interface foundation: the scaled UI canvas, the device class and the shared widget helpers.
-- Every screen draws into `UiKit.canvas` (design pixels, scaled by one UIScale, kept inside the safe
-- insets Roblox reserves for its own top bar and chat). Layout numbers come from shared/UiLayout.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UiLayout = require(Shared:WaitForChild("UiLayout"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local UiKit = {}

UiKit.colors = {
	panel = Color3.fromRGB(30, 28, 55),
	row = Color3.fromRGB(50, 46, 85),
	good = Color3.fromRGB(70, 190, 100),
	bad = Color3.fromRGB(110, 90, 100),
	warn = Color3.fromRGB(230, 170, 40),
	danger = Color3.fromRGB(200, 90, 70),
	info = Color3.fromRGB(90, 130, 220),
	text = Color3.new(1, 1, 1),
	money = Color3.fromRGB(130, 255, 150),
	title = Color3.fromRGB(255, 220, 90),
}

UiKit.gui = nil :: ScreenGui?
UiKit.canvas = nil :: Frame?
UiKit.layout = nil :: UiLayout.Layout?
UiKit.leftCount = 0
UiKit.rightCount = 0

local scaleObject: UIScale? = nil
local minSizes: { UISizeConstraint } = {}
local texts: { { label: TextLabel | TextButton, base: number } } = {}
local listeners: { { fn: (UiLayout.Layout) -> (), owner: Instance? } } = {}
local lastInputGamepad = false

-- Console = ten-foot interface, or a gamepad is the active input and there is no touch screen.
function UiKit.isConsole(): boolean
	return GuiService:IsTenFootInterface() or (lastInputGamepad and not UserInputService.TouchEnabled)
end

function UiKit.isTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Smallest button side in design pixels so that it is still TouchMinPixels on the screen.
function UiKit.touch(): number
	local l = UiKit.layout
	return math.ceil(Config.Ui.TouchMinPixels / (if l then l.scale else 1))
end

-- Keeps `obj` tall enough for a touch target whenever the scale changes (width is left alone).
function UiKit.tall(obj: GuiObject, base: number, extra: number)
	local function fit()
		obj.Size = UDim2.new(obj.Size.X.Scale, obj.Size.X.Offset, 0, math.max(base, UiKit.touch() + extra))
	end
	fit()
	UiKit.onLayout(fit, obj)
end

-- Drops listeners whose owning object was destroyed (rebuilt rows), so they cannot pile up.
local function pruneListeners()
	for i = #listeners, 1, -1 do
		local o = listeners[i].owner
		if o and not o:IsDescendantOf(game) then
			table.remove(listeners, i)
		end
	end
end

function UiKit.listenerCount(): number
	pruneListeners()
	return #listeners
end

-- `owner` ties the listener's life to a GuiObject: when it is destroyed the listener goes too.
function UiKit.onLayout(fn: (UiLayout.Layout) -> (), owner: Instance?)
	pruneListeners()
	table.insert(listeners, { fn = fn, owner = owner })
	if UiKit.layout then
		fn(UiKit.layout)
	end
end

function UiKit.relayout()
	local gui = UiKit.gui
	local canvas = UiKit.canvas
	if not gui or not canvas or not scaleObject then
		return
	end
	local size = gui.AbsoluteSize
	if size.X < 2 or size.Y < 2 then
		return
	end
	local l = UiLayout.rects(size.X, size.Y, UiKit.isTouch(), UiKit.isConsole(), UiKit.leftCount, UiKit.rightCount)
	UiKit.layout = l
	scaleObject.Scale = l.scale
	canvas.Size = UDim2.fromOffset(l.designW, l.designH)
	local readable = math.ceil(Config.Ui.TextMinPixels / l.scale) -- text stays readable once scaled down on phones
	for i = #texts, 1, -1 do
		local e = texts[i]
		if e.label.Parent then
			if not e.label.TextScaled then
				e.label.TextSize = math.max((e.label:GetAttribute("BaseTextSize") or e.base) :: number, readable)
			end
		else
			table.remove(texts, i)
		end
	end
	local t = UiKit.touch()
	for i = #minSizes, 1, -1 do
		local c = minSizes[i]
		if c.Parent then
			c.MinSize = Vector2.new(t, t)
		else
			table.remove(minSizes, i)
		end
	end
	pruneListeners()
	for _, entry in table.clone(listeners) do
		entry.fn(l)
	end
end

function UiKit.setRailCounts(left: number, right: number)
	if left ~= UiKit.leftCount or right ~= UiKit.rightCount then
		UiKit.leftCount, UiKit.rightCount = left, right
		UiKit.relayout()
	end
end

function UiKit.build(): Frame
	if UiKit.canvas then
		return UiKit.canvas
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpitUi"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- keep clear of the top bar, chat and system overlays
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.Size = UDim2.fromOffset(Config.Ui.DesignWidth, Config.Ui.DesignHeight)
	canvas.Parent = gui
	scaleObject = Instance.new("UIScale")
	scaleObject.Parent = canvas
	UiKit.gui, UiKit.canvas = gui, canvas
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(UiKit.relayout)
	UserInputService.LastInputTypeChanged:Connect(function(t)
		local pad = t.Name:find("Gamepad") ~= nil
		if pad ~= lastInputGamepad and (pad or t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.Touch) then
			lastInputGamepad = pad
			UiKit.relayout()
		end
	end)
	UiKit.relayout()
	return canvas
end

-- ---- widgets ----

-- Sets the design font size of a label or button; the readable minimum (Config.Ui.TextMinPixels once
-- scaled) is applied on top at every layout, so callers can only make text larger on phones.
function UiKit.setText(obj: TextLabel | TextButton, size: number)
	obj:SetAttribute("BaseTextSize", size)
	local l = UiKit.layout
	obj.TextSize = math.max(size, if l then math.ceil(Config.Ui.TextMinPixels / l.scale) else size)
end

function UiKit.label(parent: Instance, size: UDim2, pos: UDim2, textSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size, t.Position = size, pos
	t.Font = Enum.Font.FredokaOne
	t.TextSize = textSize
	t.TextWrapped = true
	t.TextColor3 = UiKit.colors.text
	t.TextStrokeTransparency = 0.3
	t.Parent = parent
	t:SetAttribute("BaseTextSize", textSize)
	table.insert(texts, { label = t, base = textSize })
	if UiKit.layout then
		t.TextSize = math.max(textSize, math.ceil(Config.Ui.TextMinPixels / UiKit.layout.scale))
	end
	return t
end

-- Rounded gradient button. Every button is at least TouchMinPixels square once scaled, selectable
-- with a gamepad, and activated through `Activated` (mouse, touch and gamepad A).
function UiKit.button(parent: Instance, text: string, size: UDim2, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Text = text
	b.Size = size
	b.BackgroundColor3 = color
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 16
	b.TextColor3 = UiKit.colors.text
	b.TextStrokeTransparency = 0.4
	b.TextWrapped = true
	b:SetAttribute("BaseTextSize", 16)
	table.insert(texts, { label = b, base = 16 })
	if UiKit.layout then
		b.TextSize = math.max(16, math.ceil(Config.Ui.TextMinPixels / UiKit.layout.scale))
	end
	b.AutoButtonColor = true
	b.Selectable = true
	b.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = b
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 200))
	g.Rotation = 90
	g.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(15, 12, 35)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	local min = Instance.new("UISizeConstraint")
	min.MinSize = Vector2.new(UiKit.touch(), UiKit.touch())
	min.Parent = b
	table.insert(minSizes, min)
	b.Activated:Connect(function()
		Sfx.play("Click")
		onClick()
	end)
	return b
end

-- A menu frame with a title, a close button and a safe-area aware size. `onClose` is called by the X.
-- `height` is a fixed design height, or a function read on every fit so one panel can change height (UiKit.refit).
local panelFits: { [Instance]: (UiLayout.Layout) -> () } = setmetatable({}, { __mode = "k" }) :: any

function UiKit.panel(name: string, title: string, onClose: () -> (), height: (number | () -> number)?): (Frame, TextLabel)
	local canvas = UiKit.build()
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = UiKit.colors.panel
	f.BackgroundTransparency = 0.05
	f.Visible = false
	f.ZIndex = 10 -- menus draw over the HUD and the guide panel
	f.Parent = canvas
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 14)
	c.Parent = f
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 220, 90)
	stroke.Thickness = 2
	stroke.Parent = f
	local t = UiKit.label(f, UDim2.new(1, -64, 0, 36), UDim2.new(0, 12, 0, 6), 24)
	t.Text = title
	t.TextTruncate = Enum.TextTruncate.AtEnd
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.TextColor3 = UiKit.colors.title
	local x = UiKit.button(f, "X", UDim2.fromOffset(44, 44), UiKit.colors.danger, onClose)
	x.Name = "Close"
	x.AnchorPoint = Vector2.new(1, 0)
	x.Position = UDim2.new(1, -8, 0, 4)
	local function fit(l: UiLayout.Layout)
		local touch = UiLayout.button(l.scale) -- the close button is a real touch target: size the header around it
		x.Size = UDim2.fromOffset(touch, touch)
		t.Size = UDim2.new(1, -(touch + 28), 0, math.min(36, touch))
		local r = UiLayout.panel(l.designW, l.designH, l.margin)
		local want = if type(height) == "function" then height() elseif type(height) == "number" then height else nil
		local h = if want then math.min(want, r.h) else r.h
		f.Position = UDim2.fromOffset(r.x, r.y + (r.h - h) / 2)
		f.Size = UDim2.fromOffset(r.w, h)
	end
	panelFits[f] = fit
	UiKit.onLayout(fit, f)
	return f, t
end

-- Re-fits a panel made by UiKit.panel (after its height function's answer changed).
function UiKit.refit(f: Instance)
	local fit = panelFits[f]
	if fit and UiKit.layout then
		fit(UiKit.layout)
	end
end

-- Design-pixel height of a menu header at the current scale (see UiLayout.headerHeight).
function UiKit.headerHeight(): number
	local l = UiKit.layout
	return if l then UiLayout.headerHeight(l.scale) else Config.Ui.HeaderMinHeight
end

-- `top` is the least space above the list; it is raised to the scaled header so the first controls
-- never overlap the close button.
function UiKit.scroller(parent: Instance, top: number, bottom: number): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	local function place()
		local inset = math.max(top, UiKit.headerHeight())
		s.Size = UDim2.new(1, -12, 1, -(inset + bottom))
		s.Position = UDim2.new(0, 6, 0, inset)
	end
	place()
	UiKit.onLayout(place, s)
	s.BackgroundTransparency = 1
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollBarThickness = 6
	s.Parent = parent
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 4)
	l.Parent = s
	return s
end

function UiKit.fmt(n: number): string
	if n >= 1e12 then
		return ("%.2e"):format(n)
	end
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

return UiKit
