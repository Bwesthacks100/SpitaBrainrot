--!strict
-- Events panel buttons and feedback (ASK-60). Client spec, not embedded by tools/build_place.py: run it on the live client
-- of a solo playtest (unpublished place, Studio session store) through eval_client_runtime. Studio's simulated mouse does
-- not reach GuiButtons, so each claim fires the exact remote the button fires (EventsRequest) and the spec checks what
-- the player sees: the button colour and label before and after, the panel status line and the reply. It yields, so
-- run it in task.spawn and poll _G.EventsPanelSpec ({ done, failures, log }).
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local client = Players.LocalPlayer.PlayerScripts:WaitForChild("Client")
local Menus = require(client.Menus)
local UiKit = require(client.UiKit)
local EventsClient = require(client.EventsClient)
local C = UiKit.colors
local Remotes = RS:WaitForChild("Remotes")

local result = { done = false, failures = 0, log = {} :: { string } }
_G.EventsPanelSpec = result
local function check(name: string, cond: any)
	if not cond then
		result.failures += 1
	end
	table.insert(result.log, (if cond then "PASS " else "FAIL ") .. name)
end
local function near(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 1e-3 and math.abs(a.G - b.G) < 1e-3 and math.abs(a.B - b.B) < 1e-3
end

-- pure button states
local s = EventsClient.buttonState(true, false, true, false, "Open")
check("ready: green, enabled, own label", near(s.color, C.good) and not s.disabled and s.label == "Open")
s = EventsClient.buttonState(true, false, false, false)
check("ready but the profile can't be saved: grey Paused", near(s.color, C.bad) and s.disabled and s.label == "Paused")
s = EventsClient.buttonState(false, true, true, false)
check("claimed: grey Done", s.disabled and s.label == "Done")
s = EventsClient.buttonState(false, false, true, false)
check("not ready: grey Locked", s.disabled and s.label == "Locked")
s = EventsClient.buttonState(true, false, true, true)
check("waiting for the server: ...", s.disabled and s.label == "...")

local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("SpitUi")
local panel = gui:FindFirstChild("events", true) :: Frame
local list = panel:FindFirstChildWhichIsA("ScrollingFrame", true) :: ScrollingFrame
local function button(row: string): TextButton?
	local r = list:FindFirstChild(row)
	if not r then
		return nil
	end
	for _, c in r:GetChildren() do
		if c:IsA("TextButton") then
			return c
		end
	end
	return nil
end
local function statusText(): string
	for _, c in panel:GetChildren() do
		if c:IsA("TextLabel") and c.Position.Y.Scale == 1 then
			return c.Text
		end
	end
	return ""
end

local replies: { any } = {}
local syncs = 0
local cr = Remotes.EventsReply.OnClientEvent:Connect(function(action, ok, reason, data)
	table.insert(replies, { action = action, ok = ok, reason = reason, data = data })
end)
local cs = Remotes.EventsSync.OnClientEvent:Connect(function()
	syncs += 1
end)
local function fire(action: string, a: any?): any
	local n, sy = #replies, syncs
	Remotes.EventsRequest:FireServer(action, a)
	local t = os.clock()
	while (#replies == n or syncs == sy) and os.clock() - t < 5 do
		task.wait(0.05)
	end
	task.wait(0.2) -- the panel redraws on the sync
	return replies[n + 1]
end

Menus.open("events")
task.wait(1)
check("Daily tab open with a login row", button("login") ~= nil)

-- login
local b = button("login") :: TextButton
local wasGreen = b and near(b.BackgroundColor3, C.good) and b.Active
local r = fire("login")
check("login: the green button's claim is accepted", wasGreen and r and r.ok == true and r.data.reward ~= nil)
b = button("login") :: TextButton
check("login: the button turns grey Done", b and b.Text == "Done" and not b.Active and near(b.BackgroundColor3, C.bad))
check("login: the status line shows the reward", statusText():find("Reward: %$") ~= nil)
r = fire("login")
check("login: a second claim is answered Already claimed", r and r.ok == false and r.reason == "claimed" and statusText() == "Already claimed")

-- free chest
b = button("chest") :: TextButton
local chestGreen = b and near(b.BackgroundColor3, C.good)
r = fire("chest")
check("chest: claim accepted when green", chestGreen and r and r.ok)
b = button("chest") :: TextButton
check("chest: then grey with a countdown", b and not b.Active and b.Text == "Locked")
r = fire("chest")
check("chest: a second claim is answered with the wait", r and r.reason == "wait" and statusText() == "The chest is still filling")

-- playtime is not ready at the start of a session
local pt = button("ptp15")
check("playtime 15 min: grey Locked", pt and not pt.Active and pt.Text == "Locked")
r = fire("playtime", "p15")
check("playtime: early claim answered Not ready yet", r and r.reason == "not_yet" and statusText() == "Not ready yet")

-- calendar (the Calendar tab is not open: replies only)
r = fire("calendar", 1)
check("calendar day 1: accepted or already claimed earlier today", r and (r.ok or r.reason == "claimed"))
r = fire("calendar", 1)
check("calendar day 1: second claim answered claimed", r and r.reason == "claimed")
r = fire("calendar", 21)
check("calendar day 21: answered locked", r and r.reason == "locked")

-- bad input through the real remote
r = fire("returning")
check("welcome back with nothing pending: answered Nothing to claim", r and r.reason == "nothing")
r = fire("mission", "no_such_quest")
check("unknown quest: answered unknown", r and r.reason == "unknown")

cr:Disconnect()
cs:Disconnect()
result.done = true
return result
