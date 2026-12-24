--!strict
-- Progression screens: Index (every creature, silhouettes until found), Rebirth (goals, confirmation
-- preview, perks, titles, advanced prestige), Mutation Machine (visible odds and outcome) and
-- Fusion (preview, confirm, reveal). Display and requests only; ProgressionService validates.
-- Index and Rebirth have rail buttons; the machine and fusion open from their plaza stations.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local CreatureModel = require(Shared:WaitForChild("CreatureModel"))
local ProgressionMath = require(Shared:WaitForChild("ProgressionMath"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))

local ProgressionClient = {}

local fmt = UiKit.fmt
local C = UiKit.colors
local snap: { [string]: any } = {}
local items: { any } = {}
local frames: { [string]: Frame } = {}
local lists: { [string]: ScrollingFrame } = {}
local feedback: { [string]: TextLabel } = {}
local builtKeys: { [string]: string } = {}
local confirm: { [string]: { txn: string?, ids: { string }? } } = { rebirth = {}, prestige = {}, fuse = {} }
local INVALID = "\0invalid" -- a cache key no real key can equal, so a panel always redraws after this (even when empty)

local REASONS: { [string]: string } = {
	goals = "Goals not met yet", max = "Maximum rebirths reached", unaffordable = "Not enough money or shards", max_level = "Already maxed",
	repeat_ = "Already done", no_preview = "That preview expired - try again", run_active = "Finish your run first", too_far = "Walk to the station first",
	favorite = "Unfavourite it first", placed = "Take it off its pad first", mismatch = "Pick identical creatures", max_mutation = "Already the best mutation",
	bad_count = "Pick exactly three", locked = "Not unlocked yet", failed = "Something went wrong - nothing was changed", disabled = "Not available",
	unknown_item = "You no longer have that creature", duplicate = "Pick three different creatures",
	inventory_changed = "Your creatures changed. Review the new rebirth preview.",
	trade_locked = "Finish or cancel your trade or gift first",
}
REASONS["repeat"] = "Already done"

local function request(action: string, a: any?, b: any?)
	Remotes.get("ProgressionRequest"):FireServer(action, a, b)
end

local function clear(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") then
			c:Destroy()
		end
	end
end

-- Rebuilds a list while keeping the controller's focused button (by name), the scroll position and,
-- when a step just changed what is on screen, moving focus to `pendingFocus` (e.g. Confirm).
local pendingFocus: string? = nil
local function rebuild(list: ScrollingFrame, build: () -> ())
	local sel = GuiService.SelectedObject
	local keep = if sel and sel:IsDescendantOf(list) then sel.Name else nil
	local pos = list.CanvasPosition
	build()
	list.CanvasPosition = pos
	local want = pendingFocus or keep
	pendingFocus = nil
	if want then
		local b = list:FindFirstChild(want, true)
		if b and b:IsA("GuiButton") then
			GuiService.SelectedObject = b
		elseif keep and GuiService.SelectedObject == nil then
			GuiService.SelectedObject = list:FindFirstChildWhichIsA("GuiButton", true)
		end
	end
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function line(parent: Instance, text: string, size: number?, color: Color3?): TextLabel
	local t = UiKit.label(parent, UDim2.new(1, -8, 0, 0), UDim2.new(), size or 16)
	t.AutomaticSize = Enum.AutomaticSize.Y
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = text
	t.LayoutOrder = nextOrder()
	if color then
		t.TextColor3 = color
	end
	return t
end

local function row(parent: Instance, height: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = C.row
	f.Size = UDim2.new(1, -8, 0, height)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	UiKit.tall(f, height, 12)
	local c = Instance.new("UICorner")
	c.Parent = f
	return f
end

-- A row with a label on the left and one button on the right.
local function action(parent: Instance, text: string, buttonText: string, color: Color3, onClick: () -> (), name: string?): (Frame, TextButton)
	local r = row(parent, 44)
	local t = UiKit.label(r, UDim2.new(0.62, 0, 1, 0), UDim2.fromOffset(8, 0), 15)
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.Text = text
	local b = UiKit.button(r, buttonText, UDim2.new(0.34, 0, 1, -8), color, onClick)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -6, 0.5, 0)
	if name then
		b.Name = name -- stable names let focus survive a rebuild
	end
	return r, b
end

local function say(which: string, text: string, ok: boolean)
	local t = feedback[which]
	if t then
		t.Text = text
		t.TextColor3 = if ok then C.money else Color3.fromRGB(255, 130, 120)
	end
end

local function reasonText(reason: string?): string
	return REASONS[reason or ""] or "Could not do that"
end

local function makePanel(id: string, title: string, onOpen: (() -> ())?): Frame
	local f = UiKit.panel(id, title, function()
		Menus.close()
	end)
	frames[id] = f
	lists[id] = UiKit.scroller(f, 52, 40)
	local fb = UiKit.label(f, UDim2.new(1, -20, 0, 30), UDim2.new(0, 10, 1, -34), 15)
	feedback[id] = fb
	Menus.register(id, f, function()
		builtKeys[id] = INVALID
		fb.Text = ""
		request("sync") -- the index and goals reflect what happened since the last sync (catches, sales)
		if onOpen then
			onOpen()
		end
		ProgressionClient.render()
	end)
	return f
end

-- ---- Index ----

local function buildIndex()
	local list = lists.index
	local discovered = snap.discovered or {}
	local key = {}
	for id, m in discovered do
		local n = 0
		for _ in m do
			n += 1
		end
		table.insert(key, id .. n)
	end
	table.sort(key)
	local k = table.concat(key, ",")
	if builtKeys.index == k then
		return
	end
	builtKeys.index = k
	clear(list)
	order = 0
	local s = snap.index or { found = 0, total = #WorldData.roster, exclusiveFound = 0, exclusiveTotal = #WorldData.exclusive, mutationsFound = 0 }
	line(list, ("Found %d / %d creatures    Mutations seen %d    Exclusive %d / %d"):format(s.found, s.total, s.mutationsFound, s.exclusiveFound, s.exclusiveTotal), 16, C.title)
	local function cell(parent: Instance, e: any)
		local m = discovered[e.id]
		local c = Instance.new("Frame")
		c.BackgroundColor3 = C.row
		c.Parent = parent
		local corner = Instance.new("UICorner")
		corner.Parent = c
		local stroke = Instance.new("UIStroke")
		stroke.Color = (Config.RarityStyle :: any)[e.rarity].Color
		stroke.Thickness = 2
		stroke.Parent = c
		local icon = CreatureModel.icon(e)
		icon.Size = UDim2.new(1, -8, 0, 64)
		icon.Position = UDim2.fromOffset(4, 4)
		if not m then
			icon.Ambient, icon.LightColor = Color3.new(0, 0, 0), Color3.new(0, 0, 0) -- silhouette until it is found
		end
		icon.Parent = c
		local t = UiKit.label(c, UDim2.new(1, -4, 1, -72), UDim2.fromOffset(2, 70), 12) -- real font size (readable minimum), wraps over lines
		t.TextYAlignment = Enum.TextYAlignment.Top
		if m then
			local n = 0
			for _ in m do
				n += 1
			end
			t.Text = ("%s%s"):format(e.name, if n > 1 then (" (%d)"):format(n) else "")
		else
			t.Text = "???"
		end
	end
	local function section(title: string, entries: { any })
		local found = 0
		for _, e in entries do
			if discovered[e.id] then
				found += 1
			end
		end
		line(list, ("%s  %d / %d"):format(title, found, #entries), 18)
		local grid = Instance.new("Frame")
		grid.BackgroundTransparency = 1
		grid.Size = UDim2.new(1, -8, 0, 0)
		grid.AutomaticSize = Enum.AutomaticSize.Y
		grid.LayoutOrder = nextOrder()
		grid.Parent = list
		local g = Instance.new("UIGridLayout")
		g.CellSize = UDim2.fromOffset(Config.Ui.IndexCellWidth, Config.Ui.IndexCellHeight)
		g.CellPadding = UDim2.fromOffset(6, 6)
		g.SortOrder = Enum.SortOrder.LayoutOrder
		g.Parent = grid
		for _, e in entries do
			cell(grid, e)
		end
	end
	local byRarity: { [string]: { any } } = {}
	for _, e in WorldData.roster do
		byRarity[e.rarity] = byRarity[e.rarity] or {}
		table.insert(byRarity[e.rarity], e)
	end
	for _, r in Config.Rarity do
		section(r.Name, byRarity[r.Name] or {})
	end
	section("Exclusive (rebirth rewards)", WorldData.exclusive)
end

-- ---- Rebirth ----

local function preview(kind: string, data: any)
	local g = data.gain or {}
	local lose = data.lose or {}
	local parts = {}
	if kind == "rebirth" then
		table.insert(parts, ("WARNING: ALL %d of your creatures are reset (only exclusives stay), including favourites and the ones on pads."):format(lose.creatures or 0))
	end
	table.insert(parts, ("You will LOSE: $%s cash, $%s stored on pads, $%s unclaimed offline, spit power %s, speed level %s, Treadmill tier %d and Spit Platform tier %d%s."):format(
		fmt(lose.money or 0), fmt(lose.padCash or 0), fmt(lose.offlinePending or 0), fmt(math.floor(lose.power or 0)), fmt(math.floor(lose.speed or 0)), lose.treadmillTier or 1, lose.spitPlatformTier or 1,
		if kind == "prestige" then (", your %d rebirths and %d shards"):format(lose.rebirths or 0, lose.shards or 0) else ""))
	table.insert(parts, "You KEEP: " .. table.concat(data.keep or {}, "; ") .. ".")
	table.insert(parts, ("You GAIN: income x%.2f -> x%.2f%s%s%s%s%s."):format(g.incomeBefore or 1, g.incomeAfter or 1,
		if g.trainingAfter then (", training x%.2f -> x%.2f"):format(g.trainingBefore or 1, g.trainingAfter) else "",
		if g.luckLevels then (", +%d permanent Luck levels"):format(g.luckLevels) else "", if g.shards then (", %d shards"):format(g.shards) else "",
		if g.effect then (", the %s effect"):format(g.effect) else "", if g.exclusives and #g.exclusives > 0 then (", exclusive: %s"):format(table.concat(g.exclusives, ", ")) else ""))
	return table.concat(parts, "\n")
end

local liveMoney: TextLabel? = nil

-- The goals from the live economy snapshot (cash and owned creatures) so they never go stale.
local function liveGoals(): any
	local incomes = {}
	for _, it in items do
		table.insert(incomes, EconomyMath.itemIncome(it.rarity, if it.mutation ~= "Normal" then it.mutation else nil))
	end
	local potential = ProgressionMath.potentialRate(incomes, snap.slots or 8, EconomyMath.incomeMultiplier(snap.incomeLevel or 0), snap.income or 1)
	return ProgressionMath.goalState(snap.rebirths or 0, snap.money or 0, ProgressionMath.zoneCaught(items), potential)
end

local function moneyLine(g: any): string
	local note = ""
	if g.floor > ProgressionMath.rebirthMoney(snap.rebirths or 0) then
		note = (" (%g min of your best creatures' income)"):format(Config.Progression.RebirthPaceSeconds / 60)
	end
	return ("%s  Have $%s / need $%s%s"):format(if g.moneyMet then "[OK]" else "[  ]", fmt(snap.money or 0), fmt(g.money), note)
end

local function buildRebirth()
	local list = lists.rebirth
	local s = snap
	if not s.goals then
		return
	end
	local g = liveGoals()
	local perkKey = {}
	for _, id in ProgressionMath.perkIds() do
		local p = s.perks and s.perks[id]
		table.insert(perkKey, id .. (p and p.level or 0) .. tostring(p and (s.shards or 0) >= (p.cost or math.huge)))
	end
	local key = table.concat({ tostring(g.moneyMet), tostring(g.zoneMet), tostring(g.met), g.zone, tostring(g.money), tostring(confirm.rebirth.txn), tostring(confirm.prestige.txn),
		tostring(s.rebirths), tostring(s.prestige), tostring(s.shards), tostring(s.title), tostring(#(s.titles or {})), tostring(s.effect), table.concat(perkKey, ",") }, "|")
	if builtKeys.rebirth == key then
		if liveMoney then
			liveMoney.Text = moneyLine(g) -- only the number changes between ticks: no rebuild, no lost focus
		end
		return
	end
	builtKeys.rebirth = key
	rebuild(list, function()
		clear(list)
		order = 0
		line(list, ("%s   Rebirths %d   Prestige %d   Shards %d"):format(s.title or "", s.rebirths or 0, s.prestige or 0, s.shards or 0), 18, C.title)
		line(list, ("Permanent income x%.2f   Permanent Luck +%d levels%s"):format(s.income or 1, s.luckLevels or 0, if s.effect then "   Effect: " .. s.effect else ""), 15)
		line(list, "Goals for your next rebirth:", 17, C.title)
		liveMoney = line(list, moneyLine(g), 15, if g.moneyMet then C.money else nil)
		line(list, ("%s  Own a creature caught in Zone %d, %s"):format(if g.zoneMet then "[OK]" else "[  ]", Config.Progression.RebirthZone, g.zone), 15, if g.zoneMet then C.money else nil)
		if confirm.rebirth.txn and snap.rebirthPreview then
			line(list, "CONFIRM REBIRTH?", 20, Color3.fromRGB(255, 130, 120))
			line(list, preview("rebirth", snap.rebirthPreview), 14)
			local r = row(list, 48)
			local yes = UiKit.button(r, "Confirm rebirth", UDim2.new(0.48, 0, 1, -8), C.danger, function()
				request("rebirthConfirm", confirm.rebirth.txn)
			end)
			yes.Name = "rebirth_confirm"
			yes.Position = UDim2.fromOffset(4, 4)
			local no = UiKit.button(r, "Cancel", UDim2.new(0.48, 0, 1, -8), C.bad, function()
				request("rebirthCancel")
				confirm.rebirth.txn, snap.rebirthPreview = nil, nil
				pendingFocus = "rebirth_open"
				ProgressionClient.render()
			end)
			no.Name = "rebirth_cancel"
			no.AnchorPoint = Vector2.new(1, 0)
			no.Position = UDim2.new(1, -4, 0, 4)
		else
			action(list, if g.met then "Ready! You will see exactly what changes before anything happens." else "Meet both goals to rebirth.", "Rebirth...", if g.met then C.good else C.bad, function()
				request("rebirthPreview")
			end, "rebirth_open")
		end
		if s.prestigeOn and (s.rebirths or 0) >= (s.prestigeNeed or 99) then
			line(list, "Advanced prestige", 17, C.title)
			if confirm.prestige.txn and snap.prestigePreview then
				line(list, preview("prestige", snap.prestigePreview), 14)
				local r = row(list, 48)
				local yes = UiKit.button(r, "Confirm prestige", UDim2.new(0.48, 0, 1, -8), C.danger, function()
					request("prestigeConfirm", confirm.prestige.txn)
				end)
				yes.Name = "prestige_confirm"
				yes.Position = UDim2.fromOffset(4, 4)
				local no = UiKit.button(r, "Cancel", UDim2.new(0.48, 0, 1, -8), C.bad, function()
					request("prestigeCancel")
					confirm.prestige.txn, snap.prestigePreview = nil, nil
					pendingFocus = "prestige_open"
					ProgressionClient.render()
				end)
				no.Name = "prestige_cancel"
				no.AnchorPoint = Vector2.new(1, 0)
				no.Position = UDim2.new(1, -4, 0, 4)
			else
				action(list, "Ascend: reset your rebirths for a permanent income level.", "Prestige...", C.warn, function()
					request("prestigePreview")
				end, "prestige_open")
			end
		elseif s.prestigeOn then
			line(list, ("Advanced prestige unlocks at %d rebirths (you have %d)."):format(s.prestigeNeed or 0, s.rebirths or 0), 14)
		end
		line(list, "Rebirth shop (shards)", 17, C.title)
		for _, id in ProgressionMath.perkIds() do
			local p = s.perks and s.perks[id]
			if p then
				local name = if id == "StartCash" then "Start Cash" else "Lucky Charm"
				local text = if id == "StartCash" then ("%s Lv %d/%d: start each rebirth with $%s"):format(name, p.level, p.max, fmt(p.effect)) else ("%s Lv %d/%d: +%d Luck levels"):format(name, p.level, p.max, p.effect)
				action(list, text, if p.cost then ("%d shards"):format(p.cost) else "MAX", if p.cost and (s.shards or 0) >= p.cost then C.good else C.bad, function()
					request("perk", id)
				end, "perk_" .. id)
			end
		end
		line(list, "Titles", 17, C.title)
		for _, name in s.titles or {} do
			action(list, name, if name == s.title then "Equipped" else "Equip", if name == s.title then C.warn else C.info, function()
				request("title", name)
			end, "title_" .. name)
		end
	end)
end

-- ---- Mutation machine ----

local function itemName(it: any): string
	return ("%s%s (%s)"):format(if it.mutation ~= "Normal" then it.mutation .. " " else "", it.creature, it.rarity)
end

local spinning = 0
local function buildMachine()
	local list = lists.machine
	local key = {}
	for _, it in items do
		table.insert(key, it.id .. it.mutation .. tostring((snap.money or 0) >= ProgressionMath.machineCost(it.price / (Config.Mutations :: any)[it.mutation])))
	end
	local k = table.concat(key, ",")
	if builtKeys.machine == k then
		return
	end
	builtKeys.machine = k
	rebuild(list, function()
	clear(list)
	order = 0
	line(list, "Pay to re-roll a creature's mutation. A better mutation replaces the old one; a worse result never does. Odds:", 14)
	local odds = {}
	for _, o in snap.odds or {} do
		table.insert(odds, ("%s %.1f%%"):format(o.name, o.chance * 100))
	end
	line(list, table.concat(odds, "   "), 13, C.title)
	if #items == 0 then
		line(list, "You have no creatures yet.", 15)
	end
	for _, it in items do
		local cost = ProgressionMath.machineCost(it.price / (Config.Mutations :: any)[it.mutation])
		action(list, ("%s - $%s"):format(itemName(it), fmt(cost)), "Use", if (snap.money or 0) >= cost then C.good else C.bad, function()
			request("machine", it.id)
		end, "machine_" .. it.id)
	end
	end)
end

local function showMachineResult(d: any)
	-- visible outcome: the names cycle, then settle on the roll (instant with reduced motion)
	spinning += 1
	local mine = spinning
	local names = ProgressionMath.ladder()
	local final = ("Rolled %s -> %s"):format(d.rolled or "nothing", if d.outcome == "upgraded" then "UPGRADED to " .. d.after else if d.outcome == "kept" then "kept " .. d.after .. " (not better)" else "nothing happened (paid $" .. fmt(d.cost) .. ")")
	Sfx.play(if d.outcome == "upgraded" then "Mutation" else "Denied")
	if ClientState.reducedMotion then
		say("machine", final, d.outcome == "upgraded")
		return
	end
	task.spawn(function()
		for i = 1, Config.Reveal.SpinSteps do
			if spinning ~= mine then
				return
			end
			say("machine", "Rolling... " .. names[(i * 3) % #names + 1], true)
			task.wait(Config.Reveal.SpinStep)
		end
		if spinning == mine then
			say("machine", final, d.outcome == "upgraded")
		end
	end)
end

-- ---- Fusion ----

local function buildFusion()
	local list = lists.fusion
	local groups: { [string]: { name: string, mutation: string, ids: { string } } } = {}
	local keys = {}
	for _, it in items do
		if not it.favorite and not it.placed then
			local gk = it.creature .. "|" .. it.mutation
			local g = groups[gk]
			if not g then
				g = { name = it.creature, mutation = it.mutation, ids = {} }
				groups[gk] = g
				table.insert(keys, gk)
			end
			table.insert(g.ids, it.id)
		end
	end
	table.sort(keys)
	local sig = { confirm.fuse.txn or "-" }
	for _, gk in keys do
		table.insert(sig, gk .. #groups[gk].ids)
	end
	local k = table.concat(sig, ",")
	if builtKeys.fusion == k then
		return
	end
	builtKeys.fusion = k
	rebuild(list, function()
	clear(list)
	order = 0
	local need = Config.Progression.FuseCount
	line(list, ("Combine %d identical creatures (same mutation, not favourites, not on a pad) into one stronger version."):format(need), 14)
	if confirm.fuse.txn and snap.fusePreview then
		local p = snap.fusePreview
		line(list, ("CONFIRM: %d x %s%s -> 1 x %s %s. The three are consumed."):format(need, if p.from ~= "Normal" then p.from .. " " else "", p.creature, p.to, p.creature), 17, Color3.fromRGB(255, 130, 120))
		local r = row(list, 48)
		local yes = UiKit.button(r, "Confirm fusion", UDim2.new(0.48, 0, 1, -8), C.danger, function()
			request("fuseConfirm", confirm.fuse.txn)
		end)
		yes.Name = "fuse_confirm"
		yes.Position = UDim2.fromOffset(4, 4)
		local no = UiKit.button(r, "Cancel", UDim2.new(0.48, 0, 1, -8), C.bad, function()
			request("fuseCancel")
			confirm.fuse.txn, confirm.fuse.ids, snap.fusePreview = nil, nil, nil
			builtKeys.fusion = INVALID
			pendingFocus = nil
			ProgressionClient.render()
		end)
		no.Name = "fuse_cancel"
		no.AnchorPoint = Vector2.new(1, 0)
		no.Position = UDim2.new(1, -4, 0, 4)
		return
	end
	local any = false
	for _, gk in keys do
		local g = groups[gk]
		if #g.ids >= need then
			any = true
			local to = ProgressionMath.nextMutation(g.mutation)
			action(list, ("%s x%d  (%s -> %s)"):format(g.name, #g.ids, g.mutation, to or "best"), if to then "Preview" else "Max", if to then C.good else C.bad, function()
				if to then
					local ids = {}
					for i = 1, need do
						ids[i] = g.ids[i]
					end
					confirm.fuse.ids = ids
					request("fusePreview", ids)
				end
			end, "fuse_" .. gk)
		end
	end
	if not any then
		line(list, ("No set of %d identical creatures yet. Duplicates come from spitting again."):format(need), 15)
	end
	end)
end

-- Fusion reveal: the new creature pops out of the fusion panel (a static card with reduced motion).
local function revealFusion(output: any)
	local f = frames.fusion
	local entry = f and WorldData.entry(output.creature)
	if not entry then
		return
	end
	local card = Instance.new("Frame")
	card.Name = "FusionReveal"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.45)
	card.Size = UDim2.fromOffset(0, 0)
	card.BackgroundColor3 = C.row
	card.ZIndex = 30
	card.Parent = f
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.title
	stroke.Thickness = 3
	stroke.Parent = card
	local icon = CreatureModel.icon(entry, output.mutation)
	icon.Size = UDim2.new(1, -16, 0.68, 0)
	icon.Position = UDim2.fromOffset(8, 8)
	icon.ZIndex = 31
	icon.Parent = card
	local t = UiKit.label(card, UDim2.new(1, -12, 0.26, 0), UDim2.new(0, 6, 0.72, 0), 18)
	t.Text = ("NEW: %s %s!"):format(output.mutation or "", output.creature)
	t.ZIndex = 32
	t.TextColor3 = C.title
	local full = UDim2.fromOffset(Config.Reveal.CardWidth, Config.Reveal.CardHeight)
	if ClientState.reducedMotion then
		card.Size = full
	else
		TweenService:Create(card, TweenInfo.new(Config.Reveal.PopSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = full }):Play()
	end
	task.delay(Config.Reveal.HoldSeconds, function()
		card:Destroy()
	end)
end

-- ---- wiring ----

function ProgressionClient.render()
	if Menus.current() == "index" then
		buildIndex()
	elseif Menus.current() == "rebirth" then
		buildRebirth()
	elseif Menus.current() == "machine" then
		buildMachine()
	elseif Menus.current() == "fusion" then
		buildFusion()
	end
end

local function handleReply(act: string, ok: boolean, reason: string?, data: any)
	if act == "rebirthPreview" or act == "prestigePreview" then
		local kind = if act == "rebirthPreview" then "rebirth" else "prestige"
		if ok then
			confirm[kind].txn = data.txn
			snap[kind .. "Preview"] = data
			pendingFocus = kind .. "_confirm" -- the preview just replaced the button that was focused
		else
			say("rebirth", reasonText(reason), false)
		end
	elseif act == "rebirthConfirm" or act == "prestigeConfirm" then
		local kind = if act == "rebirthConfirm" then "rebirth" else "prestige"
		confirm[kind].txn, snap[kind .. "Preview"] = nil, nil
		if ok then
			local gift = if data.exclusives and #data.exclusives > 0 then " Exclusive: " .. table.concat(data.exclusives, ", ") else ""
			say("rebirth", (if kind == "rebirth" then ("Reborn! +%d shards."):format(data.shards or 0) else "Ascended!") .. gift, true)
			Hud.notice(if kind == "rebirth" then "You were reborn!" else "You ascended!")
			Sfx.play("Rebirth")
		else
			say("rebirth", reasonText(reason), false)
		end
	elseif act == "fusePreview" then
		if ok then
			confirm.fuse.txn = data.txn
			snap.fusePreview = data
			pendingFocus = "fuse_confirm"
		else
			say("fusion", reasonText(reason), false)
		end
	elseif act == "fuseConfirm" then
		confirm.fuse.txn, confirm.fuse.ids, snap.fusePreview = nil, nil, nil
		if ok then
			say("fusion", ("Fused! You got a %s %s."):format(data.to, data.output.creature), true)
			revealFusion(data.output)
			Sfx.play("Fusion")
			Hud.notice(("Fusion: %s %s"):format(data.to, data.output.creature))
		else
			say("fusion", reasonText(reason), false)
		end
	elseif act == "machine" then
		if ok then
			showMachineResult(data)
		else
			say("machine", reasonText(reason), false)
		end
	elseif act == "perk" or act == "title" then
		say("rebirth", if ok then "Done" else reasonText(reason), ok)
		Sfx.play(if ok then "Purchase" else "Denied")
	end
	builtKeys.machine, builtKeys.fusion, builtKeys.rebirth = INVALID, INVALID, INVALID
	ProgressionClient.render()
end

function ProgressionClient.start()
	makePanel("index", "Creature Index")
	makePanel("rebirth", "Rebirth")
	makePanel("machine", "Mutation Machine")
	makePanel("fusion", "Fusion")
	Menus.registerButton({ id = "index", side = "left", label = "Index", icon = "📖", order = 20, available = function()
		return true
	end })
	Menus.registerButton({ id = "rebirth", side = "left", label = "Rebirth", icon = "🔄", order = 30, available = function()
		return true
	end })
	Remotes.get("ProgressionSync").OnClientEvent:Connect(function(s: any)
		local previewR, previewP, previewF, money, slots, incomeLevel = snap.rebirthPreview, snap.prestigePreview, snap.fusePreview, snap.money, snap.slots, snap.incomeLevel
		snap = s
		snap.money, snap.slots, snap.incomeLevel = money, slots, incomeLevel
		snap.rebirthPreview, snap.prestigePreview, snap.fusePreview = previewR, previewP, previewF
		ProgressionClient.render()
	end)
	Remotes.get("ProgressionReply").OnClientEvent:Connect(handleReply)
	local lastItems = ""
	Remotes.get("EconomySync").OnClientEvent:Connect(function(e: any)
		items = e.items or {}
		snap.money = e.money
		snap.slots = e.slots
		snap.incomeLevel = e.upgrades and e.upgrades.Income and e.upgrades.Income.level or 0
		-- A creature gained or sold changes the index and the rebirth goals: refresh them from the server.
		local ids = {}
		for _, it in items do
			table.insert(ids, it.id)
		end
		local key = table.concat(ids, ",")
		if key ~= lastItems then
			local first = lastItems == ""
			lastItems = key
			if not first or #ids > 0 then
				request("sync")
			end
		end
		ProgressionClient.render()
	end)
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if kind == "Index" then
			Menus.open("index")
		elseif kind == "Rebirth" then
			Menus.open("rebirth")
		elseif kind == "Mutation" then
			Menus.open("machine")
		elseif kind == "Fusion" then
			Menus.open("fusion")
		end
	end)
	UiKit.onLayout(function()
		for k in builtKeys do
			builtKeys[k] = INVALID
		end
		ProgressionClient.render()
	end)
	Remotes.get("ProgressionRequest"):FireServer("sync")
end

return ProgressionClient
