--!strict
-- Procedural character feedback: breath, inflated cheeks, lean, glow, release and recoil.
-- Uses Motor6D transforms, two cheek parts and a Highlight, so no animation assets are needed.
-- Everything is undone by reset(), which also runs on every new character.

local RunService = game:GetService("RunService")
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local SpitAnimator = {}

local CHEEK_FALLBACK = Color3.fromRGB(234, 184, 146) -- a skin tone for a rig with no head or BodyColors

local char: Model? = nil
local cheeks: { Part } = {}
local highlight: Highlight? = nil
local conn: RBXScriptConnection? = nil
local charge = 0 -- 0..1 inflation
local glow: Color3 = Color3.new(1, 1, 1)
local recoilT = 1 -- 0..1, 1 = finished
local active = false

local function joint(name: string): Motor6D?
	if not char then
		return nil
	end
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") and d.Name == name then
			return d
		end
	end
	return nil
end

local function clearVisuals()
	for _, c in cheeks do
		c:Destroy()
	end
	table.clear(cheeks)
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	for _, name in { "Root", "Neck", "Waist" } do
		local j = joint(name)
		if j then
			j.Transform = CFrame.identity
		end
	end
end

local function step(dt: number, reduced: boolean)
	if not char then
		return
	end
	local t = os.clock()
	local breath = if active then math.sin(t * 6) * 0.04 * charge else 0
	local lean = if active then math.rad(18) * charge else 0
	if recoilT < 1 then
		recoilT = math.min(1, recoilT + dt / 0.35)
	end
	local recoil = if reduced then 0 else math.rad(-28) * (1 - recoilT) ^ 2
	local root = joint("Root")
	if root then
		root.Transform = CFrame.Angles(lean + recoil, 0, 0)
	end
	local neck = joint("Neck")
	if neck then
		neck.Transform = CFrame.Angles(-lean * 0.5, 0, 0)
	end
	for i, c in cheeks do
		local s = 0.35 + (charge * 0.55) + breath
		c.Size = Vector3.one * s
		local w = c:FindFirstChild("CheekWeld") :: Weld?
		if w then
			w.C0 = CFrame.new((i == 1 and -1 or 1) * (0.55 + charge * 0.15), -0.15, -0.55)
		end
	end
	if highlight then
		highlight.FillTransparency = 1 - 0.55 * charge
		highlight.FillColor = glow
		highlight.OutlineColor = glow
	end
end

function SpitAnimator.attach(character: Model)
	SpitAnimator.reset()
	char = character
	if conn then
		conn:Disconnect()
	end
	conn = RunService.RenderStepped:Connect(function(dt)
		step(dt, ClientState.reducedMotion)
	end)
end

-- The cheek colour (ASK-54): the character's own face / skin colour, from BodyColors (HeadColor3) when the avatar
-- has one, else the head part's colour, so the two bubbles read as puffed cheeks on any avatar.
function SpitAnimator.skinColor(character: Model): Color3
	local bc = character:FindFirstChildOfClass("BodyColors")
	if bc then
		return bc.HeadColor3
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Color
	end
	return CHEEK_FALLBACK
end

function SpitAnimator.beginCharge()
	if not char then
		return
	end
	active = true
	local head = char:FindFirstChild("Head") :: BasePart?
	if head and #cheeks == 0 then
		for _ = 1, 2 do
			local c = Instance.new("Part")
			c.Name = "SpitCheek"
			c.Shape = Enum.PartType.Ball
			c.Material = Enum.Material.SmoothPlastic
			c.CanCollide, c.CanQuery, c.CanTouch, c.Massless = false, false, false, true
			c.Size = Vector3.one * 0.35
			c.Parent = head
			-- A plain Weld: the cheek's offset is set through C0 each frame, so
			-- the character's assembly is never moved by a world-CFrame write.
			local w = Instance.new("Weld")
			w.Name = "CheekWeld"
			w.Part0, w.Part1 = head, c
			w.C0 = CFrame.new((#cheeks == 0 and -1 or 1) * 0.55, -0.15, -0.55)
			w.Parent = c
			table.insert(cheeks, c)
		end
	end
	local skin = SpitAnimator.skinColor(char :: Model)
	for _, c in cheeks do
		c.Color = skin -- re-read on every charge: the avatar's colours may load after the first one
	end
	if not highlight then
		local h = Instance.new("Highlight")
		h.Parent = char
		highlight = h
	end
end

function SpitAnimator.setCharge(meter: number, color: Color3)
	charge = meter
	glow = color
end

-- Release: snap back with a recoil kick.
function SpitAnimator.release()
	active = false
	charge = 0
	recoilT = 0
	task.delay(0.4, function()
		if not active then
			clearVisuals()
		end
	end)
end

-- Cancel: relax immediately without recoil.
function SpitAnimator.cancel()
	active = false
	charge = 0
	recoilT = 1
	clearVisuals()
end

function SpitAnimator.reset()
	active, charge, recoilT = false, 0, 1
	if conn then
		conn:Disconnect()
		conn = nil
	end
	clearVisuals()
	char = nil
end

return SpitAnimator
