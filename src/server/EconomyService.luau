--!strict
-- Wires EconomyLogic to the game: validated, rate-limited requests, station prompts, walk-over
-- collection, passive accrual, offline accounting on join and the per-base displays. The server
-- owns every number; the client only receives snapshots and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local CreatureModel = require(Shared:WaitForChild("CreatureModel"))
local Util = require(Shared:WaitForChild("Util"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyLogic = require(script.Parent:WaitForChild("EconomyLogic"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

local EconomyService = {}

local slotOf: { [Player]: number } = {}
local limiter = Util.newRateLimiter(Config.Economy.RateLimitCount, Config.Economy.RateLimitWindow)
local walkLimiter = Util.newRateLimiter(Config.Economy.WalkRateCount, Config.Economy.WalkRateWindow)
local shown: { [Player]: { [number]: string } } = {} -- pad index -> item id currently displayed
local onProfileChanged: ((Player) -> ())? = nil

local ACTIONS = {
	place = true, swap = true, unplace = true, collect = true, collectAll = true, sell = true,
	sellSpare = true, favorite = true, upgrade = true, claimOffline = true, equipSpit = true,
}

local function rootOf(player: Player): BasePart?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(player: Player, target: BasePart?, range: number): boolean
	local root = rootOf(player)
	return root ~= nil and target ~= nil and (root.Position - target.Position).Magnitude <= range
end

local function baseStation(player: Player, name: string): BasePart?
	local slot = slotOf[player]
	local m = slot and WorldBuilder.baseModel(slot)
	return m and m:FindFirstChild(name) :: BasePart?
end

local function shopCounter(kind: string): BasePart?
	local shops = workspace:FindFirstChild("Shops")
	local m = shops and shops:FindFirstChild(kind .. "Shop")
	return m and m:FindFirstChild("Counter") :: BasePart?
end

local function reply(player: Player, action: string, ok: boolean, reason: string?, data: any?)
	Remotes.get("EconomyReply"):FireClient(player, action, ok, reason, data)
end

local function sync(player: Player)
	local profile = DataService.get(player)
	if profile then
		Remotes.get("EconomySync"):FireClient(player, EconomyLogic.snapshot(profile))
	end
end

-- ---- Base display: pad colours, creature models, labels, sign ----

local function padLabel(pad: Part, text: string)
	local gui = pad:FindFirstChild("Info") :: BillboardGui?
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "Info"
		gui.Size = UDim2.fromOffset(190, 62)
		gui.StudsOffset = Vector3.new(0, 7, 0)
		gui.MaxDistance = 60
		gui.Parent = pad
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.Size = UDim2.fromScale(1, 1)
		l.BackgroundTransparency = 1
		l.TextScaled = true
		l.Font = Enum.Font.FredokaOne
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextStrokeTransparency = 0
		l.Parent = gui
	end
	local l = (gui :: BillboardGui):FindFirstChild("Text") :: TextLabel
	l.Text = text
	;(gui :: BillboardGui).Enabled = text ~= ""
end

local function fmt(n: number): string
	if n >= 1e15 then
		return ("%.2e"):format(n)
	end
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end
EconomyService.format = fmt

local function refreshBase(player: Player)
	local slot = slotOf[player]
	local profile = DataService.get(player)
	local model = slot and WorldBuilder.baseModel(slot)
	if not slot or not profile or not model then
		return
	end
	local display = model:FindFirstChild("Display") :: Folder?
	if not display then
		display = Instance.new("Folder")
		display.Name = "Display"
		display.Parent = model
	end
	local mine = shown[player] or {}
	shown[player] = mine
	local slots = EconomyLogic.slots(profile)
	local maxSlots = Config.Economy.Slots[#Config.Economy.Slots]
	for i = 1, maxSlots do
		local pad = WorldBuilder.padPart(slot, i)
		if pad then
			local unlocked = i <= slots
			local rowOpen = math.floor((i - 1) / Config.World.PadColumns) * Config.World.PadColumns + 1 <= slots
			pad.Transparency = if rowOpen then 0 else 1
			pad.Color = if unlocked then Color3.fromRGB(235, 235, 245) else Color3.fromRGB(60, 60, 75)
			local item = if unlocked then EconomyLogic.itemAt(profile, i) else nil
			local want = item and (item.id .. "|" .. (item.mutation or "Normal")) -- a new mutation rebuilds the model
			if mine[i] ~= want then
				local old = (display :: Folder):FindFirstChild("Creature_" .. i)
				if old then
					old:Destroy()
				end
				mine[i] = want :: any
				if item then
					local entry = WorldData.entry(item.creature)
					if entry then
						local m = CreatureModel.build(entry, if item then item.mutation else nil)
						m.Name = "Creature_" .. i
						m:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2, 0)) -- the pivot is at the feet
						m.Parent = display
					end
				end
			end
			if item then
				local cash = profile.padCash[tostring(i)] or 0
				padLabel(pad, ("%s\n%s%s  $%s/s\nStored $%s"):format(
					item.creature, (item.mutation and item.mutation ~= "Normal") and (item.mutation .. " ") or "",
					item.rarity, fmt(EconomyLogic.padRate(profile, i)), fmt(cash)))
			else
				padLabel(pad, if unlocked or not rowOpen then "" else "Locked")
			end
		end
	end
	-- Expandable floor: a row's tile, colour band and lamps appear once the base level unlocks it.
	local cols = Config.World.PadColumns
	for _, d in model:GetChildren() do
		local row = d:GetAttribute("Row")
		if row and d:IsA("BasePart") then
			local open = row * cols + 1 <= slots
			d.Transparency = if open then 0 else 1
			if d.Name:sub(1, 5) == "Floor" then
				d.CanCollide = open
			end
		end
	end
	local sign = model:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("GuiOwner")
	local total = gui and gui:FindFirstChild("Total") :: TextLabel?
	if total then
		total.Text = ("$%s / sec"):format(fmt(EconomyLogic.totalRate(profile)))
	end
end

local function clearBase(slot: number)
	local model = WorldBuilder.baseModel(slot)
	if not model then
		return
	end
	local display = model:FindFirstChild("Display")
	if display then
		display:ClearAllChildren()
	end
	for i = 1, Config.Economy.Slots[#Config.Economy.Slots] do
		local pad = WorldBuilder.padPart(slot, i)
		local gui = pad and pad:FindFirstChild("Info")
		if gui then
			gui:Destroy()
		end
	end
	local sign = model:FindFirstChild("Sign")
	local g = sign and sign:FindFirstChild("GuiOwner")
	if g then
		local o = g:FindFirstChild("Text") :: TextLabel?
		if o then
			o.Text = "Open base"
		end
		local t = g:FindFirstChild("Total") :: TextLabel?
		if t then
			t.Text = "$0 / sec"
		end
		local a = g:FindFirstChild("Avatar") :: ImageLabel?
		if a then
			a.Image = ""
		end
	end
end

local function changed(player: Player)
	DataService.markDirty(player)
	refreshBase(player)
	sync(player)
	if onProfileChanged then
		onProfileChanged(player)
	end
end

-- ---- Requests ----

local function intArg(v: any): number?
	return if Util.isFiniteNumber(v) and v == math.floor(v) then v else nil
end

local function handle(player: Player, action: any, a: any, b: any)
	if type(action) ~= "string" or not ACTIONS[action] then
		return
	end
	local profile = DataService.get(player)
	if not profile or not slotOf[player] then
		return reply(player, action, false, "no_profile")
	end
	local r: EconomyLogic.Result
	if action == "place" then
		r = EconomyLogic.place(profile, a, if b == nil then nil else intArg(b) or -1)
	elseif action == "swap" then
		r = EconomyLogic.swap(profile, intArg(a), intArg(b))
	elseif action == "unplace" then
		r = EconomyLogic.unplace(profile, intArg(a))
	elseif action == "collect" or action == "collectAll" then
		if not near(player, baseStation(player, "CollectAll"), Config.Economy.StationRange * 2) then
			return reply(player, action, false, "too_far")
		end
		r = if action == "collect" then EconomyLogic.collect(profile, intArg(a)) else EconomyLogic.collectAll(profile)
	elseif action == "sell" then
		if not near(player, baseStation(player, "SellStation"), Config.Economy.StationRange) then
			return reply(player, action, false, "too_far")
		end
		r = EconomyLogic.sell(profile, a)
	elseif action == "sellSpare" then
		if not near(player, baseStation(player, "SellStation"), Config.Economy.StationRange) then
			return reply(player, action, false, "too_far")
		end
		local ids = {}
		for _, item in profile.inventory do
			if not item.placed and not item.favorite then
				table.insert(ids, item.id)
			end
		end
		local total, count = 0, 0
		for _, id in ids do
			local s = EconomyLogic.sell(profile, id)
			if s.ok then
				total += s.price :: number
				count += 1
			end
		end
		r = if count > 0 then { ok = true, price = total, count = count } else { ok = false, reason = "nothing" }
	elseif action == "favorite" then
		r = EconomyLogic.favorite(profile, a, b)
	elseif action == "equipSpit" then
		r = EconomyLogic.equipSpit(profile, a)
	elseif action == "upgrade" then
		if type(a) ~= "string" or (Config.Upgrades :: any)[a] == nil then
			return reply(player, action, false, "bad_kind")
		end
		local stand = if a == "Power" or a == "Speed" then shopCounter(a) else baseStation(player, "Chest")
		if not near(player, stand, Config.Economy.ShopRange) then
			return reply(player, action, false, "too_far")
		end
		r = EconomyLogic.buyUpgrade(profile, a, b)
	else -- claimOffline
		if not near(player, baseStation(player, "Chest"), Config.Economy.StationRange) then
			return reply(player, action, false, "too_far")
		end
		r = EconomyLogic.claimOffline(profile, os.time())
	end
	if r.ok then
		changed(player)
	end
	reply(player, action, r.ok, r.reason, r)
end

local function onRequest(player: Player, action: any, a: any, b: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	handle(player, action, a, b)
end

-- ---- Prompts and walk-over ----

local function onPrompt(player: Player, pr: ProximityPrompt)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local kind = pr:GetAttribute("Kind")
	if kind == "Shop" then
		Remotes.get("ShopOpen"):FireClient(player, pr:GetAttribute("Shop"))
		return
	end
	if pr:GetAttribute("Slot") ~= slotOf[player] then
		return reply(player, tostring(kind), false, "not_your_base")
	end
	if kind == "Sell" then
		handle(player, "sellSpare", nil, nil)
	elseif kind == "CollectAll" then
		handle(player, "collectAll", nil, nil)
	elseif kind == "Chest" then
		handle(player, "claimOffline", nil, nil)
	elseif kind == "Manage" then
		Remotes.get("ShopOpen"):FireClient(player, "Manage")
	end
end

local function connectWorld()
	local bases = workspace:FindFirstChild("Bases")
	local shops = workspace:FindFirstChild("Shops")
	for _, root in { bases, shops } do
		if root then
			for _, d in root:GetDescendants() do
				if d:IsA("ProximityPrompt") then
					d.Triggered:Connect(function(p)
						onPrompt(p, d)
					end)
				end
			end
		end
	end
	if bases then
		for _, d in bases:GetDescendants() do
			if d:IsA("BasePart") and d:GetAttribute("Pad") then
				local idx = d:GetAttribute("Pad") :: number
				local slot = d:GetAttribute("Slot") :: number
				d.Touched:Connect(function(hit)
					local p = Players:GetPlayerFromCharacter(hit.Parent :: any)
					if not p or slotOf[p] ~= slot or not walkLimiter:allow(p, os.clock()) then
						return
					end
					local profile = DataService.get(p)
					if profile and EconomyLogic.collect(profile, idx).ok then
						changed(p)
					end
				end)
			end
		end
	end
end

-- Called after a placement made outside the economy remotes (the chase result panel).
function EconomyService.refresh(player: Player)
	refreshBase(player)
	sync(player)
end

-- ---- Join / leave ----

function EconomyService.attach(player: Player, slot: number)
	slotOf[player] = slot
	player:SetAttribute("BaseSlot", slot) -- the client guide points at the player's own base
	local profile = DataService.get(player)
	if not profile then
		return
	end
	EconomyLogic.accountOffline(profile, os.time())
	DataService.markDirty(player)
	local model = WorldBuilder.baseModel(slot)
	local sign = model and model:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("GuiOwner")
	if gui then
		local name = gui:FindFirstChild("Text") :: TextLabel?
		if name then
			name.Text = player.DisplayName
		end
		local avatar = gui:FindFirstChild("Avatar") :: ImageLabel?
		if avatar then
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
			end)
			if ok then
				avatar.Image = img
			end
		end
	end
	refreshBase(player)
	sync(player)
end

function EconomyService.start(profileChanged: ((Player) -> ())?)
	onProfileChanged = profileChanged
	for _, name in { "EconomyRequest" } do
		Remotes.get(name).OnServerEvent:Connect(onRequest)
	end
	connectWorld()
	Players.PlayerRemoving:Connect(function(p)
		local slot = slotOf[p]
		slotOf[p], shown[p] = nil, nil
		limiter:forget(p)
		walkLimiter:forget(p)
		if slot then
			clearBase(slot)
		end
	end)
	-- Passive accrual on server time; the clamp in EconomyLogic.accrue bounds a stalled tick.
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local t = os.clock()
			local dt = t - last
			last = t
			for p in slotOf do
				local profile = DataService.get(p)
				if profile then
					EconomyLogic.accrue(profile, dt)
					if StoreLogic.autoCollect(profile) then
						EconomyLogic.collectAll(profile) -- the Auto Collect pass: entitlement checked by the server
					end
					DataService.markDirty(p)
					refreshBase(p)
					sync(p)
				end
			end
		end
	end)
end

return EconomyService
