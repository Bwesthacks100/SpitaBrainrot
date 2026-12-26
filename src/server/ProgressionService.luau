--!strict
-- Wires ProgressionLogic to the game. One validated, rate-limited `ProgressionRequest(action, a, b)`:
--  rebirthPreview / rebirthConfirm(txn) / rebirthCancel, prestigePreview / prestigeConfirm / prestigeCancel,
--  fusePreview(ids) / fuseConfirm(txn) / fuseCancel, machine(itemId), perk(id), title(name), sync.
-- A destructive action only runs after a preview issued a one-time txn id the client then confirms
-- (within ConfirmSeconds); cancelling or expiry changes nothing. The mutation machine and fusion
-- need the player to stand at their plaza station. No action runs during a live chase.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local ProgressionLogic = require(script.Parent:WaitForChild("ProgressionLogic"))

local ProgressionService = {}

local P = Config.Progression
local limiter = Util.newRateLimiter(P.RequestRateCount, P.RequestRateWindow)
local rng = Random.new()

type Pending = { txn: string, expires: number, ids: { string }? }
local pending: { [Player]: { [string]: Pending } } = {}
type Hooks = { changed: (Player) -> (), busy: (Player) -> boolean, hasTradeOffer: (Player) -> boolean }
local hooks: Hooks = { changed = function() end, busy = function() return false end, hasTradeOffer = function() return false end }

local ACTIONS = {
	sync = true, rebirthPreview = true, rebirthConfirm = true, rebirthCancel = true, prestigePreview = true, prestigeConfirm = true, prestigeCancel = true,
	fusePreview = true, fuseConfirm = true, fuseCancel = true, machine = true, perk = true, title = true,
}

local function ctx(): ProgressionLogic.Ctx
	return { now = os.time(), newId = function()
		return HttpService:GenerateGUID(false)
	end }
end

local function reply(player: Player, action: string, ok: boolean, reason: string?, data: any?)
	Remotes.get("ProgressionReply"):FireClient(player, action, ok, reason, data)
end

local function applyAttributes(player: Player, profile: any)
	local pr = profile.progression
	player:SetAttribute("Title", pr.title)
	player:SetAttribute("RebirthEffect", ProgressionLogic.snapshot(profile).effect)
end

function ProgressionService.sync(player: Player)
	local profile = DataService.get(player)
	if profile then
		Remotes.get("ProgressionSync"):FireClient(player, ProgressionLogic.snapshot(profile))
		applyAttributes(player, profile)
	end
end

local function changed(player: Player)
	DataService.markDirty(player)
	ProgressionService.sync(player)
	hooks.changed(player)
end

local function stationNear(player: Player, name: string): boolean
	local lobby = workspace:FindFirstChild("Lobby")
	local stations = lobby and lobby:FindFirstChild("Stations")
	local st = stations and stations:FindFirstChild(name)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return st ~= nil and st:IsA("BasePart") and root ~= nil and (root.Position - st.Position).Magnitude <= P.PlazaRange
end

local function take(player: Player, key: string, txn: any): Pending?
	local mine = pending[player]
	local p = mine and mine[key]
	if not p or type(txn) ~= "string" or p.txn ~= txn then
		return nil
	end
	mine[key] = nil -- one confirmation per preview, valid or not
	if os.clock() > p.expires then
		return nil
	end
	return p
end

local function put(player: Player, key: string, ids: { string }?): string
	local mine = pending[player]
	if not mine then
		mine = {}
		pending[player] = mine
	end
	local txn = HttpService:GenerateGUID(false)
	mine[key] = { txn = txn, expires = os.clock() + P.ConfirmSeconds, ids = ids }
	return txn
end

local function cleanIds(v: any): { string }?
	if type(v) ~= "table" or #v > P.FuseCount then
		return nil
	end
	local out = {}
	for _, id in v do
		if type(id) ~= "string" or #id > 64 then
			return nil
		end
		table.insert(out, id)
	end
	return out
end

local function handle(player: Player, action: string, a: any, b: any)
	local profile = DataService.get(player)
	if not profile then
		return reply(player, action, false, "no_profile")
	end
	if action == "sync" then
		return ProgressionService.sync(player)
	end
	if action == "rebirthCancel" or action == "prestigeCancel" or action == "fuseCancel" then
		local key = action:sub(1, -7)
		if pending[player] then
			pending[player][key] = nil
		end
		return reply(player, action, true, nil, nil)
	end
	if (action == "rebirthConfirm" or action == "prestigeConfirm") and DataService.receiptPending(player) then
		return reply(player, action, false, "purchase_pending")
	end
	local mutating = action ~= "rebirthPreview" and action ~= "prestigePreview" and action ~= "fusePreview" and action ~= "perk" and action ~= "title"
	if (mutating or action == "fusePreview") and hooks.busy(player) then
		return reply(player, action, false, "run_active")
	end
	local r: ProgressionLogic.Result
	if action == "rebirthPreview" or action == "prestigePreview" then
		local ids: { string }? = nil
		if action == "rebirthPreview" then
			r, ids = ProgressionLogic.rebirthPreview(profile)
		else
			r = ProgressionLogic.prestigePreview(profile)
		end
		if r.ok then
			r.txn = put(player, if action == "rebirthPreview" then "rebirth" else "prestige", ids)
		end
		return reply(player, action, r.ok, r.reason, r)
	elseif action == "rebirthConfirm" or action == "prestigeConfirm" then
		local key = if action == "rebirthConfirm" then "rebirth" else "prestige"
		local preview = take(player, key, a)
		if not preview then
			return reply(player, action, false, "no_preview")
		end
		if key == "rebirth" then
			if not preview.ids then
				return reply(player, action, false, "no_preview")
			end
			if hooks.hasTradeOffer(player) then
				return reply(player, action, false, "trade_locked")
			end
			r = ProgressionLogic.rebirth(profile, preview.txn, ctx(), preview.ids)
		else
			r = ProgressionLogic.prestige(profile, preview.txn, ctx())
		end
	elseif action == "fusePreview" then
		if not stationNear(player, "Fusion") then
			return reply(player, action, false, "too_far")
		end
		local ids = cleanIds(a)
		if not ids then
			return reply(player, action, false, "bad_count")
		end
		r = ProgressionLogic.fusePlan(profile, ids)
		if r.ok then
			r.txn = put(player, "fuse", ids)
		end
		return reply(player, action, r.ok, r.reason, r)
	elseif action == "fuseConfirm" then
		if not stationNear(player, "Fusion") then
			return reply(player, action, false, "too_far")
		end
		local p = take(player, "fuse", a)
		if not p or not p.ids then
			return reply(player, action, false, "no_preview")
		end
		r = ProgressionLogic.fuse(profile, p.ids, a, ctx())
	elseif action == "machine" then
		if not stationNear(player, "Mutation") then
			return reply(player, action, false, "too_far")
		end
		r = ProgressionLogic.machine(profile, a, rng:NextNumber(), ctx())
	elseif action == "perk" then
		r = ProgressionLogic.buyPerk(profile, a)
	else -- title
		r = ProgressionLogic.setTitle(profile, a)
	end
	if r.ok then
		changed(player)
	end
	reply(player, action, r.ok, r.reason, r)
end

local function onPrompt(player: Player, pr: ProximityPrompt)
	if not limiter:allow(player, os.clock()) then
		return
	end
	Remotes.get("ShopOpen"):FireClient(player, pr:GetAttribute("Station"))
end

function ProgressionService.start(h: Hooks)
	hooks = h
	Remotes.get("ProgressionRequest").OnServerEvent:Connect(function(player, action: any, a: any, b: any)
		if type(action) ~= "string" or not ACTIONS[action] or not limiter:allow(player, os.clock()) then
			return
		end
		handle(player, action, a, b)
	end)
	local lobby = workspace:FindFirstChild("Lobby")
	local stations = lobby and lobby:FindFirstChild("Stations")
	if stations then
		for _, d in stations:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				d.Triggered:Connect(function(p)
					onPrompt(p, d)
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(p)
		pending[p] = nil
		limiter:forget(p)
	end)
end

return ProgressionService
