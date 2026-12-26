--!strict
-- Wires StoreLogic to Roblox. Nothing here spends or grants on a client's word:
--  * `StoreRequest("prompt", key)` only opens a purchase prompt for a product that is verified,
--    enabled and has a real id (today none does, so every request is answered "unavailable")
--  * developer products are granted ONLY in MarketplaceService.ProcessReceipt, through StoreLogic's
--    idempotent receipt log, and the profile is saved before the receipt is acknowledged
--  * passes are re-read from Roblox on the server (UserOwnsGamePassAsync), never from the client
-- Setting ProcessReceipt starts no purchase and sends nothing to anyone.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))

local StoreService = {}

local K = Config.Store
local limiter = Util.newRateLimiter(K.StoreRateCount, K.StoreRateWindow)
local lastPrompt: { [number]: number } = {}
local hooks: { changed: (Player) -> () } = { changed = function() end }

local function usable(player: Player): any
	local profile = DataService.get(player)
	if profile and not DataService.isReadOnly(player) then
		return profile
	end
	return nil
end

function StoreService.snapshot(player: Player): { any }?
	local profile = DataService.get(player)
	return if profile then StoreLogic.snapshot(profile, os.time()) else nil
end

function StoreService.sync(player: Player)
	local snap = StoreService.snapshot(player)
	if snap then
		Remotes.get("StoreSync"):FireClient(player, snap)
	end
	local profile = DataService.get(player)
	player:SetAttribute("VIP", profile ~= nil and StoreLogic.isVip(profile))
end

-- Re-reads game pass ownership from Roblox for every available pass.
function StoreService.refreshPasses(player: Player)
	local profile = usable(player)
	if not profile then
		return
	end
	local changed = false
	for _, p in Config.Products do
		if p.Kind == "pass" and (StoreLogic.availability(p)) then
			local ok, owned = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, p.Id)
			end)
			if ok and type(owned) == "boolean" and (profile.store.owned[p.Key] == true) ~= owned then
				StoreLogic.syncPass(profile, p.Key, owned)
				changed = true
			end
		end
	end
	if changed then
		DataService.markDirty(player)
		hooks.changed(player)
	end
	StoreService.sync(player)
end

-- The ProcessReceipt decision for Roblox. Granted only when the record is saved.
function StoreService.process(info: any): Enum.ProductPurchaseDecision
	local player = if type(info) == "table" then Players:GetPlayerByUserId(info.PlayerId) else nil
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = usable(player)
	local r = StoreLogic.processReceipt(profile, info, { now = os.time(), eligible = profile ~= nil })
	if r.decision ~= "granted" then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	DataService.markDirty(player)
	DataService.markReceipt(player)
	if not DataService.saveWithin(player, Config.Data.ReceiptSaveWait) then
		-- A timed-out write may still land; Roblox retries, the receipt is a logged duplicate and is saved again.
		return Enum.ProductPurchaseDecision.NotProcessedYet -- nothing is acknowledged that is not safely stored
	end
	hooks.changed(player)
	StoreService.sync(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function prompt(player: Player, key: any)
	local p = StoreLogic.product(key)
	if not p then
		return "unknown_product"
	end
	local profile = usable(player)
	if not StoreLogic.canPrompt(profile, p) then
		return if p.Kind == "pass" then "not_needed" else "tier_cap"
	end
	if DataService.receiptPending(player) then return "purchase_pending" end
	local ok, why = StoreLogic.availability(p)
	if not ok then
		return why or "unavailable"
	end
	if os.clock() - (lastPrompt[player.UserId] or -1e9) < K.PromptCooldownSeconds then
		return "cooldown"
	end
	lastPrompt[player.UserId] = os.clock()
	local prompted = pcall(function()
		if p.Kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, p.Id)
		else
			MarketplaceService:PromptProductPurchase(player, p.Id)
		end
	end)
	return if prompted then nil else "prompt_failed"
end

function StoreService.start(h: { changed: (Player) -> () })
	hooks = h
	MarketplaceService.ProcessReceipt = StoreService.process
	Remotes.get("StoreRequest").OnServerEvent:Connect(function(player, action: any, key: any)
		if type(action) ~= "string" or not limiter:allow(player, os.clock()) then
			return
		end
		if action == "sync" then
			return StoreService.sync(player)
		elseif action == "prompt" then
			local why = prompt(player, key)
			Remotes.get("StoreReply"):FireClient(player, action, why == nil, why)
		end
	end)
	-- A pass purchase is only a hint: the grant comes from a fresh ownership check.
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player)
		task.spawn(StoreService.refreshPasses, player)
	end)
	Players.PlayerRemoving:Connect(function(p)
		limiter:forget(p)
		lastPrompt[p.UserId] = nil
	end)
end

function StoreService.onJoin(player: Player)
	StoreService.refreshPasses(player)
end

return StoreService
