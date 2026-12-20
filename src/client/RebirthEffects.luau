--!strict
-- Shows each player's title above their head and the special effect their rebirths unlocked
-- (server sets the "Title" and "RebirthEffect" player attributes). Cosmetic only.

local Players = game:GetService("Players")

local ClientState = require(script.Parent:WaitForChild("ClientState"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local RebirthEffects = {}

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local LOOKS: any = Config.RebirthEffectLooks
local TUNING = Config.RebirthEffectTuning

local function apply(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not root or not head then
		return
	end
	local old = root:FindFirstChild("RebirthEffect")
	if old then
		old:Destroy()
	end
	local effect = player:GetAttribute("RebirthEffect")
	local look = if type(effect) == "string" then LOOKS[effect] else nil
	if look and ClientState.graphics >= 2 then
		local e = Instance.new("ParticleEmitter")
		e.Name = "RebirthEffect"
		e.Color = ColorSequence.new(look.Color)
		e.Rate = look.Rate * (if ClientState.reducedMotion then TUNING.ReducedMotionRate else 1)
		e.Speed = NumberRange.new(look.Speed * 0.5, look.Speed)
		e.Lifetime = NumberRange.new(look.LifeMin, look.LifeMax)
		e.Size = NumberSequence.new(look.Size, 0)
		e.SpreadAngle = Vector2.new(180, 180)
		e.LightEmission = 1
		e.Parent = root
	end
	local tag = head:FindFirstChild("TitleTag")
	local title = player:GetAttribute("Title")
	if type(title) == "string" and title ~= "" then
		if not tag then
			local g = Instance.new("BillboardGui")
			g.Name = "TitleTag"
			g.Size = UDim2.fromOffset(160, 24)
			g.StudsOffset = Vector3.new(0, TUNING.TitleHeight, 0)
			g.MaxDistance = TUNING.TitleDistance
			g.AlwaysOnTop = false
			g.Parent = head
			local t = Instance.new("TextLabel")
			t.Name = "Text"
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.Font = Enum.Font.FredokaOne
			t.TextScaled = true
			t.TextColor3 = Color3.fromRGB(255, 220, 90)
			t.TextStrokeTransparency = 0.3
			t.Parent = g
			tag = g
		end
		((tag :: BillboardGui):FindFirstChild("Text") :: TextLabel).Text = title
	elseif tag then
		tag:Destroy()
	end
end

local function watch(player: Player)
	local function refresh()
		task.defer(apply, player)
	end
	player:GetAttributeChangedSignal("RebirthEffect"):Connect(refresh)
	player:GetAttributeChangedSignal("Title"):Connect(refresh)
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		apply(player)
	end)
	refresh()
end

function RebirthEffects.start()
	-- Graphics and Reduced motion change how existing effects must look: rebuild them for everyone.
	SettingsApply.onChange(function()
		for _, p in Players:GetPlayers() do
			task.defer(apply, p)
		end
	end)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

return RebirthEffects
