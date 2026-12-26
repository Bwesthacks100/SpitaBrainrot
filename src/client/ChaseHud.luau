--!strict
-- Chase and banking HUD: reveal banner, countdown, home arrow, distance, wall gap, progress bar,
-- proximity sound, optional shake, success panel (rarity, income, placement stub) and capture
-- squash. Display only: every number is derived from server state, nothing here decides a result.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local ChaseMath = require(Shared:WaitForChild("ChaseMath"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))
local Types = require(Shared:WaitForChild("Types"))
local CreatureAudio = require(script.Parent:WaitForChild("CreatureAudio"))

local ChaseHud = {}

local gui: ScreenGui
local runFrame: Frame
local distLabel: TextLabel
local gapLabel: TextLabel
local arrow: TextLabel
local barFill: Frame
local banner: TextLabel
local sub: TextLabel
local big: TextLabel
local panel: Frame
local panelTitle: TextLabel
local panelRarity: TextLabel
local panelIncome: TextLabel
local panelTip: TextLabel
local placeButton: TextButton
local equipBestButton: TextButton -- beside the "no space" message when the base is full (ASK-54)
local sound: Sound
local panelToken = 0
local PANEL_SIZE = UDim2.new(0.92, 0, 0, 250)
local BANNER_SIZE = UDim2.new(0.95, 0, 0, 60)
local itemId: string? = nil -- the creature the success panel offers to place
local placeCallback: ((string) -> ())? = nil
local equipBestCallback: (() -> ())? = nil

local function text(parent: Instance, size: UDim2, pos: UDim2, textSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Size, t.Position = size, pos
	t.Font = Enum.Font.FredokaOne
	t.TextSize = textSize
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Parent = parent
	return t
end

function ChaseHud.build()
	gui = Instance.new("ScreenGui")
	gui.Name = "ChaseHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	runFrame = Instance.new("Frame")
	runFrame.BackgroundTransparency = 1
	runFrame.Size = UDim2.fromScale(1, 1)
	runFrame.Visible = false
	runFrame.Parent = gui

	-- Responsive: the three readouts stack in a list so they can never overlap, whatever the
	-- viewport. They sit below the launch counter (top 8-15%) and scale down on short screens.
	local stack = Instance.new("Frame")
	stack.Name = "RunStack"
	stack.BackgroundTransparency = 1
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.fromScale(0.5, 0.2)
	stack.Size = UDim2.new(0.9, 0, 0, 124)
	stack.Parent = runFrame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = stack
	local stackCap = Instance.new("UISizeConstraint")
	stackCap.MaxSize = Vector2.new(420, 124)
	stackCap.Parent = stack
	local function row(order: number, height: number, size: number): TextLabel
		local t = text(stack, UDim2.new(1, 0, 0, height), UDim2.new(), size)
		t.LayoutOrder = order
		t.AnchorPoint = Vector2.zero
		t.TextScaled = true
		return t
	end
	distLabel = row(1, 32, 28)
	gapLabel = row(2, 24, 22)
	arrow = row(3, 40, 40)
	arrow.Text = "▲"

	local bar = Instance.new("Frame")
	bar.LayoutOrder = 4 -- in the top stack: the bottom corners belong to touch controls
	bar.Size = UDim2.new(1, 0, 0, 18)
	bar.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	bar.Parent = stack
	Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 11)
	Instance.new("UIStroke", bar).Thickness = 3
	barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(80, 220, 110)
	barFill.BorderSizePixel = 0
	barFill.Parent = bar
	Instance.new("UICorner", barFill).CornerRadius = UDim.new(0, 11)

	banner = text(gui, UDim2.new(0.95, 0, 0, 60), UDim2.fromScale(0.5, 0.3), 48)
	banner.TextScaled = true
	Instance.new("UISizeConstraint", banner).MaxSize = Vector2.new(520, 60)
	banner.Visible = false
	sub = text(gui, UDim2.new(0.95, 0, 0, 30), UDim2.fromScale(0.5, 0.3), 24)
	sub.TextScaled = true
	sub.Position = UDim2.new(0.5, 0, 0.3, 64)
	sub.Visible = false
	big = text(gui, UDim2.new(0.8, 0, 0, 140), UDim2.fromScale(0.5, 0.35), 120)
	big.TextScaled = true
	Instance.new("UISizeConstraint", big).MaxSize = Vector2.new(400, 140)
	big.Visible = false

	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = PANEL_SIZE
	Instance.new("UISizeConstraint", panel).MaxSize = Vector2.new(380, 250)
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.Visible = false
	panel.Parent = gui
	Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 18)
	Instance.new("UIStroke", panel).Thickness = 4
	panelTitle = text(panel, UDim2.new(1, -20, 0, 44), UDim2.new(0.5, 0, 0, 14), 34)
	panelRarity = text(panel, UDim2.new(1, -20, 0, 36), UDim2.new(0.5, 0, 0, 66), 28)
	panelIncome = text(panel, UDim2.new(1, -20, 0, 30), UDim2.new(0.5, 0, 0, 108), 22)
	panelTip = text(panel, UDim2.new(1, -30, 0, 60), UDim2.new(0.5, 0, 0, 150), 20)
	panelTip.TextWrapped = true
	for _, l in { panelTitle, panelRarity, panelIncome } do
		l.TextScaled = true -- fits narrow phones
	end
	placeButton = Instance.new("TextButton")
	placeButton.AnchorPoint = Vector2.new(0.5, 1)
	placeButton.Position = UDim2.new(0.5, 0, 1, -16)
	placeButton.Size = UDim2.new(0.9, 0, 0, 44)
	placeButton.Font = Enum.Font.FredokaOne
	placeButton.TextSize = 20
	placeButton.Text = "Place on your base"
	placeButton.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
	placeButton.TextColor3 = Color3.new(1, 1, 1)
	placeButton.Parent = panel
	Instance.new("UICorner", placeButton)
	placeButton.Activated:Connect(function()
		if itemId and placeCallback and placeButton.Active then
			placeButton.Active = false
			placeButton.Text = "Placing..."
			placeCallback(itemId)
		end
	end)
	-- Shown beside "No space available": the server swaps the weakest pad creatures for stronger ones (they stay in
	-- storage), so the new catch goes on a pad if it is among your best.
	equipBestButton = Instance.new("TextButton")
	equipBestButton.Name = "EquipBest"
	equipBestButton.AnchorPoint = Vector2.new(1, 1)
	equipBestButton.Position = UDim2.new(0.95, 0, 1, -16)
	equipBestButton.Size = UDim2.new(0.34, 0, 0, 44)
	equipBestButton.Font = Enum.Font.FredokaOne
	equipBestButton.TextSize = 20
	equipBestButton.TextScaled = true
	equipBestButton.Text = "Equip best"
	equipBestButton.BackgroundColor3 = Color3.fromRGB(230, 170, 40)
	equipBestButton.TextColor3 = Color3.new(1, 1, 1)
	equipBestButton.Visible = false
	equipBestButton.Parent = panel
	Instance.new("UICorner", equipBestButton)
	equipBestButton.Activated:Connect(function()
		if equipBestCallback and equipBestButton.Active then
			equipBestButton.Active = false
			equipBestButton.Text = "Equipping..."
			equipBestCallback()
		end
	end)

	sound = Instance.new("Sound")
	sound.Name = "WallProximity"
	sound.SoundId = "rbxasset://sounds/electronicpingshort.wav" -- placeholder; art pass replaces it
	sound.SoundGroup = SettingsApply.effectsGroup()
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = gui
end

function ChaseHud.onPlace(cb: (string) -> ())
	placeCallback = cb
end

function ChaseHud.onEquipBest(cb: () -> ())
	equipBestCallback = cb
end

-- The place button at full width, or narrowed to sit beside Equip best.
local function showEquipBest(on: boolean)
	equipBestButton.Visible = on
	equipBestButton.Active = on
	equipBestButton.Text = "Equip best"
	placeButton.AnchorPoint = if on then Vector2.new(0, 1) else Vector2.new(0.5, 1)
	placeButton.Position = if on then UDim2.new(0.05, 0, 1, -16) else UDim2.new(0.5, 0, 1, -16)
	placeButton.Size = if on then UDim2.new(0.54, -6, 0, 44) else UDim2.new(0.9, 0, 0, 44)
end

-- Server answer to the placement request. A full base shows "No space available" with Equip best beside it.
function ChaseHud.placed(id: string, ok: boolean, reason: string?)
	if id ~= itemId then
		return
	end
	local full = not ok and reason == "base_full"
	placeButton.Text = if ok then "Placed on your base! It earns while you play" elseif full then "No space available" else "Could not place"
	placeButton.BackgroundColor3 = if ok then Color3.fromRGB(70, 70, 90) else Color3.fromRGB(160, 70, 60)
	placeButton.Active = not ok and not full
	showEquipBest(full)
end

-- Server answer to Equip best: `placedIds` are the creatures now on pads that were not before.
function ChaseHud.equippedBest(ok: boolean, reason: string?, placedIds: { string }?)
	if not equipBestButton.Visible then
		return
	end
	local mine = false
	for _, id in placedIds or {} do
		mine = mine or id == itemId
	end
	showEquipBest(false)
	placeButton.Active = false
	if ok then
		placeButton.Text = if mine then "Equipped your best - it is on a pad now" else "Equipped your best - this one stays in storage"
		placeButton.BackgroundColor3 = Color3.fromRGB(70, 70, 90)
	else
		placeButton.Text = if reason == "already_best" then "Your pads already hold your best - it stays in storage" else "Could not equip"
		placeButton.BackgroundColor3 = Color3.fromRGB(160, 70, 60)
	end
end

local function formatNumber(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
ChaseHud.formatNumber = formatNumber

local function flash(label: TextLabel, str: string, color: Color3?, seconds: number)
	label.Text = str
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Visible = true
	task.delay(seconds, function()
		if label.Text == str then
			label.Visible = false
		end
	end)
end

function ChaseHud.reveal(state: Types.RunState, reduced: boolean)
	local style = (Config.RarityStyle :: any)[state.rarity or "Common"]
	local prefix = if state.mutation then state.mutation .. " " else ""
	flash(banner, (if state.jackpot then "LUCKY! " else "") .. prefix .. (state.rarity or "") .. "!", style.Color, Config.Chase.RevealSeconds)
	CreatureAudio.play(state.creature)
	flash(sub, state.creature or "", Color3.new(1, 1, 1), Config.Chase.RevealSeconds)
	if not reduced then
		banner.Size = UDim2.new(0.2, 0, 0, 12)
		TweenService:Create(banner, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = BANNER_SIZE }):Play()
	end
end

function ChaseHud.countdown(label: string)
	flash(big, label, Color3.fromRGB(255, 230, 80), 0.95)
end

function ChaseHud.startEscape()
	runFrame.Visible = true
	panel.Visible = false
	sound.Volume = 0
	sound:Play()
end

-- Per frame while escaping. `lookDir` is the camera's flattened look direction.
function ChaseHud.update(runnerS: number, wallS: number, landing: number, toHome: Vector3, lookDir: Vector3, reduced: boolean, hum: Humanoid?)
	local gap = ChaseMath.gap(wallS, runnerS)
	distLabel.Text = ("%s studs to home"):format(formatNumber(math.max(runnerS, 0)))
	gapLabel.Text = if gap > 0 then ("Wall %s studs behind"):format(formatNumber(gap)) else "THE WALL HAS YOU!"
	gapLabel.TextColor3 = if gap < Config.Chase.ShakeDistance then Color3.fromRGB(255, 90, 70) else Color3.new(1, 1, 1)
	barFill.Size = UDim2.fromScale(ChaseMath.progress(runnerS, landing), 1)
	local flatHome = Vector3.new(toHome.X, 0, toHome.Z)
	if flatHome.Magnitude > 0.01 and lookDir.Magnitude > 0.01 then
		local a = math.atan2(lookDir.X * flatHome.Z - lookDir.Z * flatHome.X, lookDir.X * flatHome.X + lookDir.Z * flatHome.Z)
		arrow.Rotation = math.deg(a)
	end
	local prox = ChaseMath.proximity(gap, Config.Chase.ProximityDistance)
	sound.Volume = prox * 1.5
	sound.PlaybackSpeed = 0.8 + prox * 1.2
	if hum then
		if not reduced and gap < Config.Chase.ShakeDistance then
			local k = (1 - math.max(gap, 0) / Config.Chase.ShakeDistance) * 0.7
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
		else
			hum.CameraOffset = Vector3.zero
		end
	end
end

function ChaseHud.stopEscape(hum: Humanoid?)
	runFrame.Visible = false
	sound:Stop()
	sound.Volume = 0
	if hum then
		hum.CameraOffset = Vector3.zero
	end
end

-- Clears every transient element (death, reset, abort).
function ChaseHud.reset(hum: Humanoid?)
	panelToken += 1
	ChaseHud.stopEscape(hum)
	banner.Visible, sub.Visible, big.Visible, panel.Visible = false, false, false, false
end

local function openPanel(title: string, titleColor: Color3)
	panelToken += 1
	local token = panelToken
	panelTitle.Text, panelTitle.TextColor3 = title, titleColor
	panel.Visible = true
	task.delay(Config.Chase.ResultSeconds, function()
		if panelToken == token then
			panel.Visible = false
		end
	end)
end

function ChaseHud.success(state: Types.RunState, reduced: boolean)
	local style = (Config.RarityStyle :: any)[state.rarity or "Common"]
	openPanel("SAFE! " .. (state.creature or ""), Color3.fromRGB(120, 255, 140))
	panelRarity.Text, panelRarity.TextColor3 = (if state.mutation then state.mutation .. " " else "") .. (state.rarity or ""), style.Color
	panelIncome.Text = ("Income: $%s / sec"):format(EconomyText.abbrev(state.income or 0))
	panelTip.Visible = false
	itemId = state.itemId
	placeButton.Active = state.itemId ~= nil
	placeButton.Text = "Place on your base"
	placeButton.BackgroundColor3 = Color3.fromRGB(60, 160, 90)
	placeButton.Visible = true
	showEquipBest(false)
	if not reduced then
		panel.Size = UDim2.new(0.3, 0, 0, 80)
		TweenService:Create(panel, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = PANEL_SIZE }):Play()
	end
end

function ChaseHud.captured(state: Types.RunState, reduced: boolean)
	openPanel("SPLAT!", Color3.fromRGB(255, 100, 80))
	panelRarity.Text, panelRarity.TextColor3 = ("%s caught you"):format(state.wallName or "The wall"), Color3.new(1, 1, 1)
	panelIncome.Text = "The creature got away. Try again!"
	panel.Size = PANEL_SIZE
	panelTip.Text = if state.suggestion == "speed"
		then "Train on your treadmill or try a shorter shot."
		else "Tip: a shorter shot gives you a slower wall."
	panelTip.Visible = true
	itemId = nil
	placeButton.Visible = false
	showEquipBest(false)
	if not reduced then
		-- Cartoon squash: flattened and wide, then bouncing up to size.
		panel.Size = UDim2.new(0.98, 0, 0, 60)
		TweenService:Create(panel, TweenInfo.new(0.5, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Size = PANEL_SIZE }):Play()
	end
end

return ChaseHud
