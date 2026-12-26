--!strict
-- Events menu (daily rewards, quests, 21-day calendar, world events) and the world-event effects.
-- Display and requests only: EventsService validates and pays. A claim button is green only from the flags the
-- server computed with the same rules it checks on a claim, and only while the profile can be saved (snap.canClaim).
-- A click shows "..." until the server's EventsReply; every reply is written in the panel's own status line (the HUD
-- banner sits under an open panel) and the EventsSync that follows redraws the rows (ASK-60). A running event is read from the
-- workspace attributes the server sets; when they clear, the tint, the shower and the banner are
-- destroyed, so nothing of an event outlives it.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EventsMath = require(Shared:WaitForChild("EventsMath"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local PanelKit = require(script.Parent:WaitForChild("PanelKit"))
local Sfx = require(script.Parent:WaitForChild("Sfx"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local WorldEventScenes = require(script.Parent:WaitForChild("WorldEventScenes"))

local EventsClient = {}

local C = UiKit.colors
local fmt = UiKit.fmt
local snap: { [string]: any } = {}
local syncedAt = os.clock()
local panel: PanelKit.Panel? = nil
local banner: TextLabel? = nil
local fx: { tint: ColorCorrectionEffect?, part: Part?, conn: RBXScriptConnection? } = {}

local PENDING_SECONDS = 6 -- no reply by then: say so and free the button
local pending: { [string]: number } = {}

local REASONS: { [string]: string } = {
	wait = "The chest is still filling", claimed = "Already claimed", not_yet = "Not ready yet", locked = "Not unlocked yet", expired = "Too late for that day",
	nothing = "Nothing to claim", bad_day = "Unknown day", unknown = "Unknown reward", failed = "Something went wrong - nothing was changed",
	no_profile = "Your profile is still loading - try again in a moment", readonly = "Progress can't be saved right now, so rewards are paused. Rejoin to try again.",
	rate = "Too many clicks - wait a second", bad_request = "Something went wrong - nothing was changed",
}
-- How each refusal is coloured in the status line: already done, not yet, or a problem.
local KIND: { [string]: string } = { claimed = "done", nothing = "done", wait = "later", not_yet = "later", locked = "later", rate = "later", no_profile = "later" }

local function request(action: string, a: any?)
	Remotes.get("EventsRequest"):FireServer(action, a)
end

local function keyOf(action: string, a: any?): string
	return action .. ":" .. tostring(a)
end

local function status(text: string, color: Color3?)
	local p = panel
	if p then
		p:setStatus(text)
		p.status.TextColor3 = color or Color3.fromRGB(200, 200, 220)
	end
end

local function serverNow(): number
	return (snap.now or os.time()) + (os.clock() - syncedAt)
end

local function clock(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return if seconds >= 3600 then ("%dh %02dm"):format(seconds // 3600, seconds % 3600 // 60) else ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function refresh()
	local p = panel
	if p and Menus.current() == "events" then
		p:refresh()
	end
end

-- What a claim button shows. `ready`: the server's flag says it can be claimed now; `done`: already claimed.
function EventsClient.buttonState(ready: boolean, done: boolean, canClaim: boolean, isPending: boolean, label: string?): { label: string, color: Color3, disabled: boolean }
	if isPending then
		return { label = "...", color = C.info, disabled = true }
	elseif done then
		return { label = "Done", color = C.bad, disabled = true }
	elseif not canClaim then
		return { label = "Paused", color = C.bad, disabled = true }
	elseif ready then
		return { label = label or "Claim", color = C.good, disabled = false }
	end
	return { label = "Locked", color = C.bad, disabled = true }
end

local function claimButton(label: string, action: string, a: any?, ready: boolean, done: boolean?, why: string?): PanelKit.ButtonSpec
	local key = keyOf(action, a)
	local st = EventsClient.buttonState(ready, done == true, snap.canClaim == true, pending[key] ~= nil, label)
	return { label = st.label, color = st.color, disabled = st.disabled, fn = function()
		if pending[key] then
			return
		end
		if st.disabled then -- a grey button says why instead of asking the server
			status(if done then REASONS.claimed elseif snap.canClaim ~= true then REASONS[if snap.mode == "loading" then "no_profile" else "readonly"] else (why or REASONS.not_yet), C.warn)
			return
		end
		local stamp = os.clock()
		pending[key] = stamp
		status("Claiming...", nil)
		refresh()
		request(action, a)
		task.delay(PENDING_SECONDS, function()
			if pending[key] == stamp then
				pending[key] = nil
				status("No answer from the server - try again", C.danger)
				refresh()
			end
		end)
	end }
end

-- Shown on top of every tab when progress is not being saved the normal way.
local function modeRow(list: ScrollingFrame)
	if snap.mode == "readonly" then
		PanelKit.row(list, "mode", { text = "Progress isn't being saved", sub = "Your profile couldn't load, so rewards are paused. Rejoin to try again.", color = C.danger, icon = "⚠" })
	elseif snap.mode == "studio_memory" then
		PanelKit.row(list, "mode", { text = "Studio test session", sub = "Rewards work but are kept only until this playtest stops", color = C.warn, icon = "🧪" })
	end
end

local function dailyTab(list: ScrollingFrame)
	modeRow(list)
	local wait = math.max(0, (snap.chestWait or 0) - (os.clock() - syncedAt))
	PanelKit.row(list, "chest", { text = "Free chest", sub = if wait > 0 then "Next one in " .. clock(wait) else "Ready!", icon = "🎁", buttons = { claimButton("Open", "chest", nil, snap.chestWait ~= nil and wait <= 0, false, "The chest opens in " .. clock(wait)) } })
	local login = snap.login or { streak = 0, claimed = false, next = 1 }
	PanelKit.row(list, "login", { text = ("Daily login - streak %d"):format(login.streak), sub = if login.claimed then "Come back tomorrow to keep the streak" else ("Today is day %d of 7"):format((login.next - 1) % 7 + 1), icon = "📅", buttons = { claimButton("Claim", "login", nil, snap.login ~= nil and not login.claimed, login.claimed) } })
	if snap.returning then
		PanelKit.row(list, "return", { text = "Welcome back!", sub = "A gift for coming back after a while", icon = "👋", buttons = { claimButton("Claim", "returning", nil, true) } })
	end
	PanelKit.heading(list, "Seven-day streak")
	for i, r in snap.loginRewards or {} do
		local pos = (login.next - 1) % 7 + 1
		PanelKit.row(list, "lr" .. i, { text = ("Day %d: %s"):format(r.Day, EventsMath.rewardText(r)), color = if (login.claimed and i == (login.streak - 1) % 7 + 1) or (not login.claimed and i == pos) then C.good else nil })
	end
	PanelKit.heading(list, ("Playtime today: %d min"):format(math.floor(((snap.playtime or {}).seconds or 0) / 60)))
	for _, r in (snap.playtime or {}).rewards or {} do
		PanelKit.row(list, "pt" .. r.id, { text = ("%d minutes: %s"):format(r.minutes, EventsMath.rewardText(r.reward)), color = if r.claimed then C.good else nil, buttons = { claimButton("Claim", "playtime", r.id, r.ready and not r.claimed, r.claimed, ("Play %d minutes today first"):format(r.minutes)) } })
	end
end

local function questsTab(list: ScrollingFrame)
	modeRow(list)
	for _, kind in { "daily", "weekly" } do
		PanelKit.heading(list, if kind == "daily" then "Daily quests" else "Weekly quests")
		for _, m in snap.missions or {} do
			if m.kind == kind then
				PanelKit.row(list, "m" .. m.id, { text = m.name, sub = ("%s / %s  -  %s"):format(fmt(m.progress), fmt(m.goal), EventsMath.rewardText(m.reward)), color = if m.claimed then C.good else nil, buttons = { claimButton("Claim", "mission", m.id, m.ready and not m.claimed, m.claimed, "Finish the quest first") } })
			end
		end
	end
end

local STATUS = { claimed = "✔ claimed", today = "today", missed = "missed - still claimable", locked = "locked", expired = "expired" }

local function calendarTab(list: ScrollingFrame)
	local cal = snap.calendar
	if not cal then
		return
	end
	modeRow(list)
	PanelKit.heading(list, ("21-day calendar - day %d (missed days can be claimed for %d days)"):format(math.min(cal.index, Config.Events.CalendarDays), Config.Events.CalendarRecoveryDays))
	for _, d in cal.days do
		local y, m, dd = EventsMath.civil(d.date)
		local special = d.reward and (d.reward.Label ~= nil or d.reward.Pack ~= nil)
		local ready = d.status == "today" or d.status == "missed"
		PanelKit.row(list, "cal" .. d.day, { text = ("Day %d  (%04d-%02d-%02d)"):format(d.day, y, m, dd), sub = EventsMath.rewardText(d.reward or {}) .. "  -  " .. (STATUS[d.status] or d.status), subLines = if special then 2 else 1, icon = if special then "⭐" else nil,
			color = if d.status == "claimed" then C.good elseif d.status == "today" then C.warn else nil, buttons = { claimButton(if d.status == "missed" then "Recover" else "Claim", "calendar", d.day, ready, d.status == "claimed", if d.status == "expired" then REASONS.expired else REASONS.locked) } })
	end
end

local function worldTab(list: ScrollingFrame)
	local w = snap.world or {}
	PanelKit.heading(list, "World events")
	if w.active then
		PanelKit.row(list, "act", { text = w.active.name .. " is on!", sub = ("%s left  -  income x%.2f, luck +%d%%, mutation +%d%%"):format(clock(w.active.endsAt - serverNow()), w.active.income, w.active.luck * 100, w.active.mutation * 100), color = C.good, icon = "✨" })
	end
	if w.next then
		PanelKit.row(list, "next", { text = "Next: " .. w.next.name, sub = if w.active then "after this one" else "in " .. clock(w.next.startsAt - serverNow()) })
	end
	PanelKit.row(list, "att", { text = "Be there for the final reward", sub = if w.active
		then ("You've been here %d of %d seconds; the reward is paid once when it ends"):format(math.min(math.floor(w.active.attended or 0), Config.Events.WorldMinSeconds), Config.Events.WorldMinSeconds)
		else ("Stay at least %d seconds while an event runs; the reward is paid once when it ends"):format(Config.Events.WorldMinSeconds) })
	if w.lastPaid then
		PanelKit.row(list, "paid", { text = "Last final reward: " .. w.lastPaid.name, sub = "Paid", color = C.good, icon = "✔" })
	end
	PanelKit.heading(list, "Season")
	local names = snap.season or {}
	PanelKit.row(list, "season", { text = if #names > 0 then table.concat(names, " + ") else "No season right now", sub = if snap.seasonBonus then ("income +%d%%, luck +%d%%, mutations +%d%%"):format(snap.seasonBonus.income * 100 + 0.5, snap.seasonBonus.luck * 100 + 0.5, snap.seasonBonus.mutation * 100 + 0.5) else nil })
end

-- ---- world-event effects (tint, shower, banner); all of it is removed when the attribute clears ----

local function clearEffects()
	if fx.conn then
		fx.conn:Disconnect()
	end
	if fx.tint then
		fx.tint:Destroy()
	end
	if fx.part then
		fx.part:Destroy()
	end
	fx = {}
	if banner then
		banner.Visible = false
	end
end

local function applyEffects()
	clearEffects()
	local id = workspace:GetAttribute("WorldEvent")
	local look = if type(id) == "string" then (Config.WorldEventLooks :: any)[id] else nil
	if not look then
		return
	end
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "SpitWorldEvent"
	tint.TintColor = look.Tint
	tint.Parent = Lighting
	local part = Instance.new("Part")
	part.Name = "SpitWorldEventShower"
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = true, false, false, false, 1
	part.Size = Vector3.new(80, 1, 80)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(look.Particle)
	e.Size = NumberSequence.new(0.8)
	e.Lifetime = NumberRange.new(2, 3)
	e.Speed = NumberRange.new(math.abs(look.Fall), math.abs(look.Fall) + 8)
	e.EmissionDirection = if look.Fall >= 0 then Enum.NormalId.Bottom else Enum.NormalId.Top
	e.LightEmission = 0.6
	e.Rate = look.Rate * (if ClientState.reducedMotion then 0.4 elseif (ClientState.graphics or 3) <= 1 then 0.3 else 1)
	e.Parent = part
	part.Parent = workspace
	fx.tint, fx.part = tint, part
	fx.conn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 35, 0))
		end
	end)
	Sfx.play("Mutation")
end

local function buildBanner()
	local canvas = UiKit.build()
	local t = UiKit.label(canvas, UDim2.fromOffset(360, 30), UDim2.new(0.5, -180, 0, 66), 18)
	t.Name = "WorldEventBanner"
	t.BackgroundColor3 = Color3.fromRGB(30, 28, 55)
	t.BackgroundTransparency = 0.25
	t.Visible = false
	t.ZIndex = 5
	local c = Instance.new("UICorner")
	c.Parent = t
	banner = t
end

local function updateBanner()
	local b = banner
	local id = workspace:GetAttribute("WorldEvent")
	if not b or type(id) ~= "string" then
		return
	end
	local ends = workspace:GetAttribute("WorldEventEnds")
	local left = if type(ends) == "number" then ends - workspace:GetServerTimeNow() else 0
	b.Text = ("%s  %s"):format(tostring(workspace:GetAttribute("WorldEventName")), clock(left))
	b.Visible = left > 0 and not Menus.current()
end

function EventsClient.start()
	buildBanner()
	panel = PanelKit.create("events", "Events", {
		{ id = "daily", label = "Daily" }, { id = "quests", label = "Quests" }, { id = "calendar", label = "Calendar" }, { id = "world", label = "World" },
	}, function(tab, list)
		if tab == "daily" then
			dailyTab(list)
		elseif tab == "quests" then
			questsTab(list)
		elseif tab == "calendar" then
			calendarTab(list)
		else
			worldTab(list)
		end
	end, function()
		status("", nil)
		request("sync")
	end)
	Menus.registerButton({ id = "events", side = "left", label = "Events", icon = "🎉", order = 50, available = function()
		return true
	end, badge = function()
		return snap.claimable or 0
	end })
	Remotes.get("EventsSync").OnClientEvent:Connect(function(s: any)
		snap = s
		syncedAt = os.clock()
		refresh()
		Menus.badgesChanged() -- the Events badge counts what can be claimed now
	end)
	Remotes.get("EventsReply").OnClientEvent:Connect(function(action: string, ok: boolean, reason: string?, data: any?)
		for k in pending do
			if string.sub(k, 1, #action + 1) == action .. ":" then
				pending[k] = nil
			end
		end
		if action == "world" then -- an event's final reward; SocialAnnounce already showed the notice
			local got = data and data.reward
			status(if got then ("%s reward: $%s"):format(tostring(data.name), fmt(got.money)) else "Event reward paid", C.good)
			refresh()
			return
		end
		if ok then
			local got = data and data.reward
			local text = if got then ("Reward: $%s%s%s%s"):format(fmt(got.money), if got.shards > 0 then (", %d shards"):format(got.shards) else "", if #got.items > 0 then ", " .. got.items[1].creature else "", if got.cosmetic then ", a new spit style" else "") else "Claimed!"
			Hud.notice(text)
			status("✔ " .. text, C.good)
			Sfx.play("Purchase")
		else
			local text = REASONS[reason or ""] or "Not possible right now"
			local kind = KIND[reason or ""]
			Hud.notice(text)
			status(text, if kind == "done" then C.info elseif kind == "later" then C.warn else C.danger)
			Sfx.play("Denied")
		end
		refresh()
	end)
	Remotes.get("ShopOpen").OnClientEvent:Connect(function(kind: string)
		if kind == "Events" then -- the plaza station (ASK-54)
			Menus.open("events")
		end
	end)
	workspace:GetAttributeChangedSignal("WorldEvent"):Connect(applyEffects)
	SettingsApply.onChange(function()
		if workspace:GetAttribute("WorldEvent") then
			applyEffects()
		end
	end)
	applyEffects()
	WorldEventScenes.start() -- the volcano and alien scenes at the plaza
	task.spawn(function()
		while true do
			task.wait(1)
			updateBanner()
			local p = panel
			if p and Menus.current() == "events" and (p.tab == "daily" or p.tab == "world") then
				p:refresh()
			end
		end
	end)
	request("sync")
end

return EventsClient
