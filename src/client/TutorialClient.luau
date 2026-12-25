--!strict
-- First-run guide: a step panel, animated arrows from where you stand to the next target (base ->
-- launch pad -> safe line -> your pad -> Collect All -> treadmill -> spit trainer -> Speed shop -> Spit shop,
-- ASK-54) and a bobbing marker over the target.
-- The client only OBSERVES what happened (it reads server events and snapshots); the server stores
-- how far the guide got, one step at a time (UiService). Skip and Replay are always available.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local TutorialLogic = require(Shared:WaitForChild("TutorialLogic"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))

local TutorialClient = {}

local player = Players.LocalPlayer
local facts: TutorialLogic.Facts = {
	onPad = false, shot = false, won = false, placed = false, collected = false,
	treadmill = false, trainer = false, speedShop = false, spitShop = false,
}
local runLive = false
local snapshot: { [string]: any } = {}
local lastPadCash = 0
local panel: Frame
local titleLabel: TextLabel
local textLabel: TextLabel
local skipButton: TextButton
local chargeHint: TextLabel
local folder: Folder? = nil
local chevrons: { Model } = {}
local marker: Model? = nil

local COLOR = Color3.fromRGB(120, 255, 220)

local function tutorial()
	return ClientState.tutorial
end

local function active(): boolean
	return not tutorial().done
end

-- Highest step the facts allow, never below what the server already saved.
local function stage(): number
	return math.max(tutorial().stage, TutorialLogic.stageFor(facts))
end

-- The step shown: after a capture the run step falls back to "charge" (try again).
local function shownStep(): number
	local s = stage()
	if TutorialLogic.steps[s] and TutorialLogic.steps[s].id == "run" and not runLive then
		return 2
	end
	return s
end

local function root(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function ownBase(): Model?
	local slot = player:GetAttribute("BaseSlot")
	local bases = workspace:FindFirstChild("Bases")
	return if slot and bases then bases:FindFirstChild("Base" .. tostring(slot)) :: Model? else nil
end

local function targetPosition(kind: string): Vector3?
	if kind == "Pad" then
		return Config.World.PadPosition
	elseif kind == "Line" then
		return Vector3.new(0, 1, Config.World.SafeLineZ)
	end
	local base = ownBase()
	if kind == "BasePad" and base then
		local slots = snapshot.slots or 8
		for i = 1, slots do
			if not (snapshot.pads and snapshot.pads[tostring(i)]) then
				for _, d in base:GetDescendants() do
					if d:IsA("BasePart") and d:GetAttribute("Pad") == i then
						return d.Position
					end
				end
			end
		end
		return base:GetPivot().Position
	elseif kind == "Collect" and base then
		local p = base:FindFirstChild("CollectAll")
		return if p and p:IsA("BasePart") then p.Position else nil
	elseif (kind == "Treadmill" or kind == "Trainer") and base then
		local holder = base:FindFirstChild("Training")
		local st = holder and holder:FindFirstChild(if kind == "Treadmill" then "Treadmill" else "SpitPlatform")
		local hb = st and st:FindFirstChild("Hitbox")
		return if hb and hb:IsA("BasePart") then hb.Position else nil
	elseif kind == "SpeedShop" or kind == "SpitShop" then
		local shops = workspace:FindFirstChild("Shops")
		local m = shops and shops:FindFirstChild(if kind == "SpeedShop" then "SpeedShop" else "PowerShop")
		local c = m and m:FindFirstChild("Counter")
		return if c and c:IsA("BasePart") then c.Position else nil
	end
	return nil
end

-- ---- arrows (client-only parts) ----

local function chevron(parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = "GuideArrow"
	for i = 1, 2 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = COLOR
		p.Size = Vector3.new(0.7, Config.Tutorial.ArrowHeight, 3.2)
		p.Name = "Arm" .. i
		p.Parent = m
	end
	m.Parent = parent
	return m
end

local function poseChevron(m: Model, at: Vector3, dir: Vector3, transparency: number, pointDown: boolean?)
	local look = CFrame.lookAt(at, at + dir)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local side = if p.Name == "Arm1" then 1 else -1
			if pointDown then
				p.CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(35 * side)) * CFrame.new(0, 1.4, 0) -- a "V" pointing down at `at`
				p.Size = Vector3.new(0.9, 3.2, 0.9)
			else
				-- two arms leaning back from the tip, forming ">" along `dir`
				p.CFrame = look * CFrame.Angles(0, math.rad(40 * side), 0) * CFrame.new(0, 0, 1.4)
			end
			p.Transparency = transparency
		end
	end
end

local function ensureArrows()
	if folder and folder.Parent then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "TutorialArrows"
	f.Parent = workspace.CurrentCamera or workspace
	folder = f
	table.clear(chevrons)
	for _ = 1, Config.Tutorial.ArrowCount do
		table.insert(chevrons, chevron(f))
	end
	marker = chevron(f)
	if marker then
		marker.Name = "GuideMarker"
	end
end

local function hideArrows()
	if folder then
		folder:Destroy()
		folder = nil
	end
	chevrons, marker = {}, nil
end

local function groundY(at: Vector3): number
	local params = RaycastParams.new()
	local char = player.Character
	params.FilterDescendantsInstances = if char then { char, folder :: any } else { folder :: any }
	local hit = workspace:Raycast(at + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	return if hit then hit.Position.Y + 0.25 else at.Y - 2.8
end

local function animate()
	if not active() or not folder then
		return
	end
	local step = TutorialLogic.steps[shownStep()]
	local r = root()
	if not step or not r then
		return
	end
	local target = targetPosition(step.target)
	local t = os.clock()
	local visible = target ~= nil
	if not target then
		for _, m in chevrons do
			poseChevron(m, Vector3.new(0, -500, 0), Vector3.zAxis, 1)
		end
		if marker then
			poseChevron(marker, Vector3.new(0, -500, 0), Vector3.zAxis, 1, true)
		end
		return
	end
	local from = Vector3.new(r.Position.X, 0, r.Position.Z)
	local to = Vector3.new(target.X, 0, target.Z)
	local delta = to - from
	local dist = delta.Magnitude
	local dir = if dist > 0.01 then delta.Unit else Vector3.zAxis
	local n = #chevrons
	for i, m in chevrons do
		-- chevrons march from the player toward the target; the lit one travels along the path
		local along = (i - 1 + (t * Config.Tutorial.MarchRate) % 1) * Config.Tutorial.ArrowSpacing + 6
		if visible and along < dist - 4 then
			local p = from + dir * along
			local lit = (math.floor(t * Config.Tutorial.HighlightRate) % n) + 1
			poseChevron(m, Vector3.new(p.X, groundY(Vector3.new(p.X, r.Position.Y, p.Z)), p.Z), dir, if i == lit then 0 else 0.55)
		else
			poseChevron(m, Vector3.new(0, -500, 0), dir, 1)
		end
	end
	if marker then
		local bob = math.sin(t * Config.Tutorial.BobRate) * Config.Tutorial.ArrowBobHeight * 0.5
		poseChevron(marker, target + Vector3.new(0, 9 + bob, 0), dir, 0, true)
	end
end

-- ---- panel ----

local function refresh()
	if not panel then
		return
	end
	local on = active()
	panel.Visible = on
	-- The "HOLD" hint shows at the launch pad step and, once you arrive on your spit platform, at the trainer step.
	local target = TutorialLogic.steps[shownStep()] and TutorialLogic.steps[shownStep()].target
	chargeHint.Visible = on and (target == "Charge" or (target == "Trainer" and player:GetAttribute("Training") == "SpitPlatform"))
	if not on then
		hideArrows()
		return
	end
	local s = shownStep()
	local step = TutorialLogic.steps[s]
	if not step then
		return
	end
	titleLabel.Text = ("Step %d of %d: %s"):format(s, #TutorialLogic.steps, step.title)
	textLabel.Text = step.text
	ensureArrows()
end

local pendingStage, sentAt = 0, 0

-- Asks for the next stage the observed facts justify (one at a time; repeated if unanswered).
local function sendAdvance()
	local want = TutorialLogic.nextRequest(tutorial(), facts, pendingStage, sentAt, os.clock(), Config.Tutorial.StepRetrySeconds)
	if want then
		pendingStage, sentAt = want, os.clock()
		Remotes.get("UiRequest"):FireServer("tutorial", "advance", want)
	end
end

local function setFact(name: string)
	if (facts :: any)[name] ~= true then
		(facts :: any)[name] = true
		sendAdvance()
		refresh()
	end
end

-- A step the saved stage has already passed counts as observed (rejoin in the middle of the guide).
local function seed()
	local s = tutorial().stage
	facts.onPad = s > 1
	facts.shot = s > 2
	facts.won = s > 3
	facts.placed = s > 4
	facts.collected = s > 5
	facts.treadmill = s > 6
	facts.trainer = s > 7
	facts.speedShop = s > 8
	facts.spitShop = s > 9
end

local synced = false

function TutorialClient.onSync(t: { stage: number, done: boolean, skipped: boolean })
	local old = ClientState.tutorial
	ClientState.tutorial = { stage = t.stage, done = t.done, skipped = t.skipped }
	if not synced or t.stage < old.stage or (old.done and not t.done) then
		-- first sync, or the guide was restarted: what was observed before no longer applies
		synced = true
		for k in (facts :: any) do
			(facts :: any)[k] = false
		end
		seed()
	end
	if t.stage >= pendingStage then
		pendingStage = 0
	end
	sendAdvance() -- drain every stage the facts already satisfy (replay with a base, cash and upgrades)
	refresh()
end

function TutorialClient.replay()
	Remotes.get("UiRequest"):FireServer("tutorial", "restart")
end

function TutorialClient.skip()
	Remotes.get("UiRequest"):FireServer("tutorial", "skip")
end

function TutorialClient.onSnapshot(s: { [string]: any })
	snapshot = s
	local placed = false
	local cash = 0
	for _, p in s.pads or {} do
		placed = true
		cash += p.cash or 0
	end
	if placed then
		setFact("placed")
	end
	if facts.placed and lastPadCash > 0 and cash < lastPadCash then
		setFact("collected") -- stored cash moved to the wallet (walk-over, Collect All or one pad)
	end
	lastPadCash = cash
	refresh()
end

function TutorialClient.build()
	local canvas = UiKit.build()
	panel = Instance.new("Frame")
	panel.Name = "Tutorial"
	panel.BackgroundColor3 = Color3.fromRGB(20, 60, 60)
	panel.BackgroundTransparency = 0.1
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.Visible = false
	panel.Parent = canvas
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR
	stroke.Thickness = 2
	stroke.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10), UDim.new(0, 8), UDim.new(0, 8)
	pad.Parent = panel
	titleLabel = UiKit.label(panel, UDim2.new(1, 0, 0, 0), UDim2.new(), 20)
	titleLabel.AutomaticSize = Enum.AutomaticSize.Y
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextColor3 = COLOR
	titleLabel.LayoutOrder = 1
	textLabel = UiKit.label(panel, UDim2.new(1, 0, 0, 0), UDim2.new(), 16)
	textLabel.AutomaticSize = Enum.AutomaticSize.Y
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.Font = Enum.Font.GothamMedium
	textLabel.LayoutOrder = 2
	skipButton = UiKit.button(panel, "Skip guide", UDim2.new(0, 120, 0, 36), UiKit.colors.bad, TutorialClient.skip)
	skipButton.LayoutOrder = 3
	UiKit.setText(skipButton, 14)

	chargeHint = UiKit.label(canvas, UDim2.fromOffset(260, 40), UDim2.new(), 24)
	chargeHint.Text = "HOLD, then let go  v"
	chargeHint.TextColor3 = COLOR
	chargeHint.Visible = false
	chargeHint.AnchorPoint = Vector2.new(0.5, 1)

	UiKit.onLayout(function(l)
		local w = math.max(l.banner.w, 300)
		panel.Position = UDim2.fromOffset(l.banner.x + (l.banner.w - w) / 2, l.banner.y + l.banner.h + 8)
		panel.Size = UDim2.fromOffset(w, 0)
		local scale = l.scale
		local text = math.max(16, math.ceil(13 / scale)) -- readable on phones
		titleLabel.TextSize = text + 3
		textLabel.TextSize = text
		UiKit.setText(skipButton, text - 2)
		chargeHint.Position = UDim2.fromOffset(l.designW / 2, l.designH - l.margin - 130)
	end)
end

function TutorialClient.start()
	TutorialClient.build()
	local lastCheck, lastAdvance = 0, 0
	RunService.RenderStepped:Connect(function()
		if not active() then
			return
		end
		local r = root()
		if os.clock() - lastAdvance > Config.Tutorial.AdvancePollSeconds then
			lastAdvance = os.clock()
			sendAdvance() -- also covers a request that was throttled or lost
		end
		if r and not facts.onPad and os.clock() - lastCheck > Config.Tutorial.PadPollSeconds then
			lastCheck = os.clock()
			local d = Vector3.new(r.Position.X - Config.World.PadPosition.X, 0, r.Position.Z - Config.World.PadPosition.Z).Magnitude
			if d <= Config.Shot.PadRadius then
				setFact("onPad")
			end
		end
		animate()
	end)
	Remotes.get("ShotResult").OnClientEvent:Connect(function(res: any)
		if res and res.userId == player.UserId and res.ok then
			setFact("onPad")
			setFact("shot")
		end
	end)
	Remotes.get("RunState").OnClientEvent:Connect(function(st: any)
		if not st or st.userId ~= player.UserId then
			return
		end
		runLive = st.phase == "Flight" or st.phase == "Reveal" or st.phase == "Countdown" or st.phase == "Escape"
		if st.phase == "Resolved" and st.outcome == "success" then
			setFact("won")
		end
		refresh()
	end)
	Remotes.get("EconomySync").OnClientEvent:Connect(TutorialClient.onSnapshot)
	-- A treadmill gain meets the treadmill step and a platform hit the trainer step; opening a lobby shop meets its
	-- step. stageFor keeps the order, so an early gain or visit still counts.
	Remotes.get("TrainingGain").OnClientEvent:Connect(function(track: string)
		setFact(if track == "Treadmill" then "treadmill" else "trainer")
	end)
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if kind == "Speed" then
			setFact("speedShop")
		elseif kind == "Power" then
			setFact("spitShop")
		end
	end)
	player:GetAttributeChangedSignal("Training"):Connect(refresh)
	Remotes.get("UiSync").OnClientEvent:Connect(function(s: any)
		if s and s.tutorial then
			TutorialClient.onSync(s.tutorial)
		end
	end)
end

return TutorialClient
