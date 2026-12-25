--!strict
-- The look of an overhead creature label (ASK-53), shared by the client pad labels (CreatureLabels)
-- and the server's carried-creature tag (ChaseService). A dark rounded pill with a rarity outline:
-- compact shows one rarity-coloured line, expanded adds name, rarity and stored cash.
-- Sizes are studs (BillboardGui Scale), MaxDistance is short and AlwaysOnTop is off: labels shrink
-- with distance, hide behind nearer pets and never cover the camp station signs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyText = require(Shared:WaitForChild("EconomyText"))

local CreatureLabelView = {}

local LABEL = Config.CreatureLabel
local DETAIL = Color3.fromRGB(225, 225, 235)
local LOCKED = Color3.fromRGB(170, 170, 185)

export type Data = { creature: string, rarity: string, mutation: string?, rate: number, stored: number }

-- Rarity colour for text on the dark pill: dark ones (Secret) are lifted toward white until readable.
function CreatureLabelView.textColor(rarity: string): Color3
	local style = (Config.RarityStyle :: any)[rarity]
	local c: Color3 = if style then style.Color else Color3.new(1, 1, 1)
	local lum = 0.2126 * c.R + 0.7152 * c.G + 0.0722 * c.B
	if lum >= LABEL.MinLuminance then
		return c
	end
	return c:Lerp(Color3.new(1, 1, 1), (LABEL.MinLuminance - lum) / (1 - lum))
end

function CreatureLabelView.rateText(rate: number): string
	return ("$%s/s"):format(EconomyText.abbrev(rate))
end

function CreatureLabelView.rarityText(d: Data): string
	return if d.mutation and d.mutation ~= "Normal" then d.mutation .. " " .. d.rarity else d.rarity
end

function CreatureLabelView.storedText(stored: number): string
	return ("Stored $%s"):format(EconomyText.abbrev(stored))
end

-- Pill width in studs for a compact text, kept inside the pad spacing unless `maxWidth` says otherwise.
function CreatureLabelView.compactWidth(text: string, maxWidth: number?): number
	return math.min(#text * LABEL.CompactCharWidth + LABEL.CompactPad, maxWidth or LABEL.CompactMaxWidth)
end

local function text(parent: Instance, name: string, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextScaled = true
	l.TextColor3 = DETAIL
	l.TextStrokeColor3 = Color3.new(0, 0, 0)
	l.TextStrokeTransparency = 0.75
	l.Parent = parent
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = LABEL.MaxTextSize
	cap.Parent = l
	return l
end

-- An empty label; `apply` fills it.
function CreatureLabelView.build(): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "CreatureLabel"
	gui.AlwaysOnTop = false
	gui.MaxDistance = LABEL.MaxDistance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.Size = UDim2.fromScale(1, 1)
	pill.BackgroundColor3 = LABEL.BackgroundColor
	pill.BackgroundTransparency = LABEL.BackgroundTransparency
	pill.BorderSizePixel = 0
	pill.Parent = gui
	local corner = Instance.new("UICorner")
	corner.Parent = pill
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 1.5
	stroke.Transparency = LABEL.StrokeTransparency
	stroke.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.06, 0), UDim.new(0.06, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.1, 0), UDim.new(0.1, 0)
	pad.Parent = pill
	text(pill, "Name", Enum.Font.FredokaOne)
	text(pill, "Rarity", Enum.Font.GothamBold)
	text(pill, "Rate", Enum.Font.FredokaOne)
	text(pill, "Stored", Enum.Font.GothamBold)
	return gui
end

local function parts(gui: BillboardGui): (Frame, TextLabel, TextLabel, TextLabel, TextLabel)
	local pill = gui:FindFirstChild("Pill") :: Frame
	return pill,
		pill:FindFirstChild("Name") :: TextLabel,
		pill:FindFirstChild("Rarity") :: TextLabel,
		pill:FindFirstChild("Rate") :: TextLabel,
		pill:FindFirstChild("Stored") :: TextLabel
end

local function compact(gui: BillboardGui, line: string, color: Color3, maxWidth: number?)
	local pill, name, rarity, rate, stored = parts(gui)
	name.Visible, rarity.Visible, stored.Visible = false, false, false
	rate.Text = line
	rate.TextColor3 = color
	rate.Position = UDim2.fromScale(0, 0)
	rate.Size = UDim2.fromScale(1, 1)
	rate.Visible = true
	local stroke = pill:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = color
	local corner = pill:FindFirstChildOfClass("UICorner") :: UICorner
	corner.CornerRadius = UDim.new(0.5, 0)
	gui.Size = UDim2.fromScale(CreatureLabelView.compactWidth(line, maxWidth), LABEL.CompactHeight)
end

local function row(l: TextLabel, y: number, h: number)
	l.Position = UDim2.fromScale(0, y)
	l.Size = UDim2.fromScale(1, h)
	l.Visible = true
end

-- Compact: one rarity-coloured "$/s". Expanded: name, rarity, $/s and stored cash.
-- `d == nil` draws a grey "Locked" pill.
function CreatureLabelView.apply(gui: BillboardGui, d: Data?, expanded: boolean)
	local color = if d then CreatureLabelView.textColor(d.rarity) else LOCKED
	local line = if d then CreatureLabelView.rateText(d.rate) else "Locked"
	compact(gui, line, color)
	if d and expanded then
		local pill, name, rarity, rate, stored = parts(gui)
		name.Text = d.creature
		name.TextColor3 = Color3.new(1, 1, 1)
		rarity.Text = CreatureLabelView.rarityText(d)
		rarity.TextColor3 = color
		stored.Text = CreatureLabelView.storedText(d.stored)
		row(name, 0, 0.3)
		row(rarity, 0.3, 0.2)
		row(rate, 0.5, 0.3)
		row(stored, 0.8, 0.2)
		gui.Size = UDim2.fromScale(LABEL.ExpandedWidth, LABEL.ExpandedHeight)
		local corner = pill:FindFirstChildOfClass("UICorner") :: UICorner
		corner.CornerRadius = UDim.new(0, 12)
	end
	gui:SetAttribute("Expanded", d ~= nil and expanded)
end

-- A name tag in the same pill (the carried creature during a chase run).
function CreatureLabelView.applyName(gui: BillboardGui, creature: string, rarity: string, maxWidth: number?)
	compact(gui, creature, CreatureLabelView.textColor(rarity), maxWidth)
	gui:SetAttribute("Expanded", false)
end

return CreatureLabelView
