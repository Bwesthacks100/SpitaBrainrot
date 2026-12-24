--!strict
-- Oscillating charge meter, tier label, predicted risk, distance and reduced-motion button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local ChargeMeter = {}

local RISK_TEXT = {
	comfortable = { "Comfortable", Color3.fromRGB(80, 220, 110) },
	close = { "Close", Color3.fromRGB(245, 220, 60) },
	dangerous = { "Dangerous", Color3.fromRGB(245, 140, 40) },
	upgrade = { "Train on your treadmill", Color3.fromRGB(240, 70, 60) },
}

local gui: ScreenGui
local frame: Frame
local fill: Frame
local tierLabel: TextLabel
local riskLabel: TextLabel
local distLabel: TextLabel
local bestLabel: TextLabel
local counterLabel: TextLabel
local motionButton: TextButton
local peakMark: Frame

local function label(parent: Instance, size: UDim2, pos: UDim2, textSize: number): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size, t.Position = size, pos
	t.AnchorPoint = Vector2.new(0.5, 0)
	t.Font = Enum.Font.FredokaOne
	t.TextSize = textSize
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.Parent = parent
	return t
end

function ChargeMeter.build()
	gui = Instance.new("ScreenGui")
	gui.Name = "SpitHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.fromScale(0.5, 0.88)
	frame.Size = UDim2.fromOffset(360, 28)
	frame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	frame.Visible = false
	frame.Parent = gui
	Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 14)
	local s = Instance.new("UIStroke", frame)
	s.Thickness = 3

	fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = frame
	Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 14)

	peakMark = Instance.new("Frame")
	peakMark.Size = UDim2.new(0, 3, 1, 8)
	peakMark.Position = UDim2.new(Config.Tiers.SuperPerfect.Meter, 0, 0, -4)
	peakMark.BackgroundColor3 = Color3.new(1, 1, 1)
	peakMark.BorderSizePixel = 0
	peakMark.Parent = frame

	tierLabel = label(frame, UDim2.fromOffset(360, 30), UDim2.new(0.5, 0, 0, -64), 30)
	riskLabel = label(frame, UDim2.fromOffset(360, 24), UDim2.new(0.5, 0, 0, -34), 20)
	riskLabel.TextScaled = true
	Instance.new("UITextSizeConstraint", riskLabel).MaxTextSize = 20
	distLabel = label(frame, UDim2.fromOffset(360, 24), UDim2.new(0.5, 0, 1, 4), 20)

	counterLabel = label(gui, UDim2.fromOffset(300, 50), UDim2.fromScale(0.5, 0.08), 40)
	counterLabel.Visible = false
	bestLabel = label(gui, UDim2.fromOffset(300, 24), UDim2.fromScale(0.5, 0.15), 20)
	bestLabel.Visible = false

	motionButton = Instance.new("TextButton")
	motionButton.Size = UDim2.fromOffset(150, Config.Ui.TouchMinPixels) -- a real touch target (this HUD is not UiKit scaled)
	motionButton.Position = UDim2.new(1, -160, 0, 10)
	motionButton.Font = Enum.Font.FredokaOne
	motionButton.TextSize = 16
	motionButton.BackgroundColor3 = Color3.fromRGB(50, 50, 70)
	motionButton.TextColor3 = Color3.new(1, 1, 1)
	motionButton.Parent = gui
	Instance.new("UICorner", motionButton)
end

function ChargeMeter.onMotionButton(cb: () -> ())
	motionButton.Activated:Connect(cb)
end

function ChargeMeter.refreshMotionButton()
	motionButton.Text = "Reduced motion: " .. (if ClientState.reducedMotion then "ON" else "OFF")
end

function ChargeMeter.show(visible: boolean)
	frame.Visible = visible
end

-- Called each frame while holding a spit platform hit (ASK-47): tier and predicted power, no distance or risk.
-- `platformTier` and `rebirths` come from the training snapshot; display only, the server grades the hit.
function ChargeMeter.updateTraining(elapsed: number, platformTier: number, rebirths: number): (number, string)
	local m = LaunchMath.meterValue(elapsed)
	local chargeTier = TrainingMath.hitTier(math.min(1, m + ClientState.assist), platformTier)
	local tier = (Config.Tiers :: any)[chargeTier]
	fill.Size = UDim2.fromScale(m, 1)
	fill.BackgroundColor3 = tier.Color
	tierLabel.Text = tier.Label
	tierLabel.TextColor3 = tier.Color
	riskLabel.Text = "Spit platform: release on Super Perfect"
	riskLabel.TextColor3 = Color3.new(1, 1, 1)
	distLabel.Text = ("+%.1f power"):format(TrainingMath.hitGain(platformTier, chargeTier, rebirths))
	return m, chargeTier
end

-- Called each frame while holding. Returns the meter value for display only.
function ChargeMeter.update(elapsed: number): number
	local m = LaunchMath.meterValue(elapsed)
	local p = LaunchMath.predict(ClientState.power, ClientState.speedLevel, math.min(1, m + ClientState.assist), WorldData.localDistance)
	local tier = Config.Tiers[p.tier]
	fill.Size = UDim2.fromScale(m, 1)
	fill.BackgroundColor3 = tier.Color
	tierLabel.Text = tier.Label
	tierLabel.TextColor3 = tier.Color
	distLabel.Text = ("%d studs  -  %s"):format(math.floor(p.distance + 0.5), p.rarity)
	local r = RISK_TEXT[p.risk]
	riskLabel.Text = ("Predicted risk: %s (%+.1fs spare)"):format(r[1], p.spare)
	riskLabel.TextColor3 = r[2]
	return m
end

function ChargeMeter.showCounter(text: string?)
	counterLabel.Visible = text ~= nil
	if text then
		counterLabel.Text = text
	end
end

function ChargeMeter.showBest(text: string?)
	bestLabel.Visible = text ~= nil
	if text then
		bestLabel.Text = text
	end
end

return ChargeMeter
