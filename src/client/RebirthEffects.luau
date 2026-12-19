--!strict
-- Shows each player's title above their head and the special effect their rebirths unlocked
-- (server sets the "Title" and "RebirthEffect" player attributes). Cosmetic only.

local Players = game:GetService("Players")

local ClientState = require(script.Parent:WaitForChild("ClientState"))

local RebirthEffects = {}

local LOOKS: { [string]: { color: Color3, rate: number, speed: number } } = {
	Sparks = { color = Color3.fromRGB(255, 240, 120), rate = 6, speed = 4 },
	Flames = { color = Color3.fromRGB(255, 120, 40), rate = 14, speed = 6 },
	Galaxy = { color = Color3.fromRGB(170, 110, 255), rate = 16, speed = 5 },
	Halo = { color = Color3.fromRGB(255, 250, 220), rate = 10, speed = 3 },
}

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
		e.Color = ColorSequence.new(look.color)
		e.Rate = look.rate * (if ClientState.reducedMotion then 0.4 else 1)
		e.Speed = NumberRange.new(look.speed * 0.5, look.speed)
		e.Lifetime = NumberRange.new(0.8, 1.4)
		e.Size = NumberSequence.new(0.5, 0)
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
			g.StudsOffset = Vector3.new(0, 2.6, 0)
			g.MaxDistance = 60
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
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

return RebirthEffects
