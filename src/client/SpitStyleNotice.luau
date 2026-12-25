--!strict
-- "New spit style unlocked" notices (ASK-54). Spit styles unlock by spit distance and used to sit unnoticed at the
-- bottom of the Items panel. Each newly unlocked style is announced once (the server stores it as seen); after that,
-- while only Basic is equipped, a reminder shows when you arrive at the launch pad or your spit platform, at most
-- once per session. The notice lasts Config.Ui.NoticeSeconds (4 s). Display only: equipping goes through the shop.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local SpitStyleNotice = {}

export type Style = { id: string, name: string, unlocked: boolean, seen: boolean? }

function SpitStyleNotice.text(name: string): string
	return ("New spit style unlocked: %s - open the Spit shop to equip"):format(name)
end

-- What to show now, if anything. `atSpot` = standing on the launch pad or your spit platform; `reminded` = the
-- reminder already showed this session. Returns the text and, for a first announcement, the style id to mark seen.
function SpitStyleNotice.decide(styles: { Style }, equipped: string, atSpot: boolean, reminded: boolean): (string?, string?)
	-- The newest unlocked style is named; several unseen at once (a returning player) make one notice, and marking the
	-- newest seen marks the earlier ones too (EconomyLogic.markSpitSeen).
	local newest: Style? = nil
	local unseen = false
	for _, s in styles do
		if s.unlocked and s.id ~= "basic" then
			newest = s
			unseen = unseen or not s.seen
		end
	end
	if newest and unseen then
		return SpitStyleNotice.text(newest.name), newest.id
	end
	if newest and equipped == "basic" and atSpot and not reminded then
		return SpitStyleNotice.text(newest.name), nil
	end
	return nil, nil
end

function SpitStyleNotice.start()
	local player = Players.LocalPlayer
	local styles: { Style } = {}
	local equipped = "basic"
	local reminded = false
	local asked: { [string]: boolean } = {} -- seen requests already sent (the snapshot catches up a moment later)
	local wasAtSpot = false
	local function atSpot(): boolean
		if player:GetAttribute("Training") == "SpitPlatform" then
			return true
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		return root ~= nil and LaunchMath.isOnPad(root.Position, LaunchMath.padSpec(), 0)
	end
	local waiting = false -- a notice that arrived mid-chase (a far spit unlocks styles) waits until the HUD is back
	local function check(spot: boolean)
		if Hud.inPursuit() then
			waiting = true
			return
		end
		waiting = false
		local text, seenId = SpitStyleNotice.decide(styles, equipped, spot, reminded)
		if not text then
			return
		end
		if seenId then
			if asked[seenId] then
				return
			end
			asked[seenId] = true
			Remotes.get("EconomyRequest"):FireServer("seenSpit", seenId)
		else
			reminded = true
		end
		Hud.notice(text)
	end
	Remotes.get("EconomySync").OnClientEvent:Connect(function(s: any)
		local sp = type(s) == "table" and s.spit
		if type(sp) == "table" and type(sp.styles) == "table" then
			styles, equipped = sp.styles, sp.equipped
			check(false)
		end
	end)
	-- Arriving at the pad or the platform (an edge, not every poll).
	task.spawn(function()
		while true do
			task.wait(0.5)
			local spot = atSpot()
			if spot and not wasAtSpot then
				check(true)
			elseif waiting then
				check(spot)
			end
			wasAtSpot = spot
		end
	end)
end

return SpitStyleNotice
