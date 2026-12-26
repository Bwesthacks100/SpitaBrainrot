--!strict
-- Versioned profiles. Rules (persistence.md):
--  * dev/Studio use an isolated store name, never the production key space
--  * a failed load NEVER falls back to defaults that can be saved over real data
--  * session lock stops two servers writing one profile
--  * Studio only (ASK-60): when the DataStore cannot be reached at all (unpublished place, API access off) profiles
--    live in an in-memory store for this test session, so rewards and purchases can be tested; nothing is persisted
--    and mode() says "studio_memory". A published game never uses it: a failed load there stays read-only.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))
local SettingsLogic = require(Shared:WaitForChild("SettingsLogic"))
local TutorialLogic = require(Shared:WaitForChild("TutorialLogic"))
local WorldData = require(Shared:WaitForChild("WorldData"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))
local EventsMath = require(Shared:WaitForChild("EventsMath"))
local TrainingMath = require(Shared:WaitForChild("TrainingMath"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))

local DataService = {}

type Entry = { profile: Types.Profile, key: string, session: string, locked: boolean, loadFailed: boolean, dirty: boolean, lost: boolean, memory: boolean }
local entries: { [Player]: Entry } = {}

-- Backend is injectable so specs can run without DataStore access.
export type Backend = {
	update: (key: string, fn: (old: any) -> any) -> (boolean, any),
}

-- Studio-only session store: UpdateAsync semantics (the callback sees a copy, nil cancels) without persistence.
local memoryStore: { [string]: any } = {}
local studioMemory = false

local function memoryBackend(): Backend
	return {
		update = function(key, fn)
			local ok, result = pcall(fn, Util.deepCopy(memoryStore[key]))
			if not ok then
				return false, result
			end
			if result ~= nil then
				memoryStore[key] = Util.deepCopy(result)
			end
			return true, Util.deepCopy(memoryStore[key])
		end,
	}
end

-- The DataStore refused because this place may not use it at all, as opposed to a passing outage.
local function accessDenied(err: any): boolean
	local s = string.lower(tostring(err))
	return string.find(s, "publish", 1, true) ~= nil or string.find(s, "api access", 1, true) ~= nil or string.find(s, "access to api", 1, true) ~= nil
end

-- In Studio only: switch this server to the session store once the DataStore turned out to be unreachable.
local function useStudioMemory(err: any): boolean
	if not RunService:IsStudio() then
		return false -- a published game never fakes a save
	end
	if not studioMemory then
		studioMemory = true
		warn(("[Spit] DataStore unavailable in Studio (%s); using the in-memory test store. Progress lasts until this playtest stops and is NOT saved."):format(tostring(err)))
	end
	return true
end

local function realBackend(): Backend
	if studioMemory then
		return memoryBackend()
	end
	-- GetDataStore throws when API access is off (unpublished local place). In a live game that is a failed
	-- load: the session stays read-only on default data and nothing is ever saved. In Studio it is the session store.
	local okStore, store = pcall(function()
		return DataStoreService:GetDataStore(DataService.storeName())
	end)
	if not okStore then
		if useStudioMemory(store) then
			return memoryBackend()
		end
		return {
			update = function()
				return false, "DataStore unavailable: " .. tostring(store)
			end,
		}
	end
	return {
		update = function(key, fn)
			local ok, result = pcall(function()
				return store:UpdateAsync(key, fn)
			end)
			if not ok and accessDenied(result) and useStudioMemory(result) then
				return memoryBackend().update(key, fn)
			end
			return ok, result
		end,
	}
end

local backend: Backend? = nil

function DataService.storeName(): string
	local dev = RunService:IsStudio() or game.PlaceId == 0
	return Config.Data.StoreName .. (dev and Config.Data.DevSuffix or "")
end

function DataService.setBackend(b: Backend?)
	backend = b
end

function DataService.defaultProgression(): Types.Progression
	return {
		rebirths = 0, totalRebirths = 0, bestRebirths = 0, prestige = 0, shards = 0, perks = {},
		title = Config.Titles[1].Name, claimed = {}, txn = "", fuseTxn = "",
	}
end

function DataService.defaultProfile(): Types.Profile
	local social = SocialMath.defaults()
	local events = EventsMath.defaults()
	return {
		events = events, cosmetics = {}, store = StoreLogic.defaults(),
		records = social.records, achievements = social.achievements, mailbox = social.mailbox, transfers = social.transfers, trades = social.trades, social = social.social,
		version = Config.Data.Version,
		money = 0,
		power = Config.Balance.StartPower,
		speedLevel = Config.Balance.StartSpeedLevel,
		treadmillTier = 1,
		spitPlatformTier = 1,
		bestDistance = 0,
		settings = SettingsLogic.defaults(),
		tutorial = TutorialLogic.default(),
		progression = DataService.defaultProgression(),
		discovered = {},
		lastLogout = 0,
		inventory = {},
		placements = {},
		padCash = {},
		baseLevel = 1,
		upgrades = {},
		offline = { accounted = 0, pending = 0, away = 0, claimedAt = 0 },
		spit = "basic",
		spitSeen = {},
	}
end

-- Ordered migrations: migrations[n] upgrades version n to n+1.
local migrations: { [number]: (any) -> () } = {
	-- v1 -> v2: adds the creature inventory; every existing field is kept as it is.
	[1] = function(raw)
		if type(raw.inventory) ~= "table" then
			raw.inventory = {}
		end
	end,
	-- v2 -> v3: adds placements, base level, upgrades and the offline claim stamp. Items that were
	-- already marked `placed` are given pads in inventory order so they keep earning; every other
	-- existing field is kept as it is.
	[2] = function(raw)
		raw.placements = if type(raw.placements) == "table" then raw.placements else {}
		raw.padCash = if type(raw.padCash) == "table" then raw.padCash else {}
		raw.baseLevel = if Util.isFiniteNumber(raw.baseLevel) then raw.baseLevel else 1
		raw.upgrades = if type(raw.upgrades) == "table" then raw.upgrades else {}
		raw.offline = if type(raw.offline) == "table" then raw.offline else { accounted = 0, pending = 0, away = 0, claimedAt = 0 }
		local slots = Config.Economy.Slots[1]
		local n = 0
		if type(raw.inventory) == "table" then
			for _, item in raw.inventory do
				if type(item) == "table" and item.placed == true then
					if n < slots then
						n += 1
						raw.placements[tostring(n)] = item.id
					else
						item.placed = false -- no pad left: back to storage
					end
				end
			end
		end
	end,
	-- v3 -> v4: adds the index (every creature already owned counts as discovered, with its mutation),
	-- rebirth/prestige state. Nothing existing is changed.
	[3] = function(raw)
		raw.progression = if type(raw.progression) == "table" then raw.progression else DataService.defaultProgression()
		raw.discovered = if type(raw.discovered) == "table" then raw.discovered else {}
		if type(raw.inventory) == "table" then
			for _, item in raw.inventory do
				local e = type(item) == "table" and WorldData.entry(item.creature)
				if e then
					local rec = raw.discovered[e.id]
					if not rec then
						rec = { first = if type(item.acquired) == "number" then item.acquired else 0, mutations = {} }
						raw.discovered[e.id] = rec
					end
					rec.mutations[item.mutation or "Normal"] = true
				end
			end
		end
	end,
}

-- v4 -> v5: social fields. The records start from what the profile already proves: the best spit and
-- the creatures owned; every existing field is kept as it is.
migrations[4] = function(raw)
	SocialMath.clean(raw)
	if type(raw.inventory) == "table" then
		for _, item in raw.inventory do
			if type(item) == "table" and Util.isFiniteNumber(item.distance) then
				raw.records.longestSpit = math.max(raw.records.longestSpit, item.distance)
			end
		end
	end
end

-- v5 -> v6: events state (claims, streaks, missions, calendar) and cosmetics.
migrations[5] = function(raw)
	EventsMath.clean(raw)
end

-- v6 -> v7: entitlements (passes, timed boosts) and the receipt log.
migrations[6] = function(raw)
	StoreLogic.clean(raw)
end

-- v7 -> v8 (ASK-47): the training tiers. Power and speed are kept exactly; each save starts on the highest tier its
-- stat already meets (TrainingMath.qualifiedTier). The retired Power/Speed shop levels stay in `upgrades`, unused.
migrations[7] = function(raw)
	local speed = if Util.isFiniteNumber(raw.speedLevel) then raw.speedLevel else Config.Balance.StartSpeedLevel
	local power = if Util.isFiniteNumber(raw.power) then raw.power else Config.Balance.StartPower
	raw.treadmillTier = TrainingMath.qualifiedTier("Treadmill", speed)
	raw.spitPlatformTier = TrainingMath.qualifiedTier("SpitPlatform", power)
end

function DataService.migrate(raw: any): Types.Profile?
	if type(raw) ~= "table" then
		return nil
	end
	local version = raw.version
	if not Util.isFiniteNumber(version) or version > Config.Data.Version then
		return nil -- unknown / future data: refuse rather than mangle
	end
	for v = version, Config.Data.Version - 1 do
		local step = migrations[v]
		if step then
			step(raw)
		end
		raw.version = v + 1
	end
	-- A profile saved before the guide existed that already has progress never sees it.
	if raw.tutorial == nil and ((type(raw.inventory) == "table" and #raw.inventory > 0) or (type(raw.bestDistance) == "number" and raw.bestDistance > 0)) then
		raw.tutorial = TutorialLogic.forVeteran()
	end
	-- Fill any missing fields without discarding existing ones.
	local base = DataService.defaultProfile()
	for k, v in pairs(base) do
		if raw[k] == nil then
			raw[k] = Util.deepCopy(v)
		end
	end
	SocialMath.clean(raw)
	EventsMath.clean(raw)
	StoreLogic.clean(raw)
	raw.settings = SettingsLogic.clean(raw.settings)
	raw.tutorial = TutorialLogic.clean(raw.tutorial)
	local pr = raw.progression
	local dp = DataService.defaultProgression()
	if type(pr) ~= "table" then
		pr = dp
		raw.progression = pr
	end
	for k, v in dp do
		if type(pr[k]) ~= type(v) then
			pr[k] = v
		end
	end
	if type(raw.discovered) ~= "table" then
		raw.discovered = {}
	end
	if type(raw.inventory) ~= "table" then
		raw.inventory = {}
	end
	for _, k in { "placements", "padCash", "upgrades", "spitSeen" } do
		if type(raw[k]) ~= "table" then
			raw[k] = {}
		end
	end
	if type(raw.offline) ~= "table" then
		raw.offline = Util.deepCopy(base.offline)
	end
	for k, v in pairs(base.offline) do
		if type(raw.offline[k]) ~= "number" then
			raw.offline[k] = v
		end
	end
	if not Util.isFiniteNumber(raw.baseLevel) then
		raw.baseLevel = 1
	end
	raw.treadmillTier = TrainingMath.cleanTier("Treadmill", raw.treadmillTier)
	raw.spitPlatformTier = TrainingMath.cleanTier("SpitPlatform", raw.spitPlatformTier)
	return raw :: Types.Profile
end

local function keyFor(userId: number): string
	return Config.Data.KeyPrefix .. userId
end

local function lockedByOther(stored: any, jobId: string, now: number): boolean
	local lock = stored and stored.lock
	return lock ~= nil and lock.jobId ~= jobId and now - lock.at < Config.Data.LockSeconds
end

-- Every write stamps the record with a fresh value. A write counts as committed only when the
-- record UpdateAsync hands back carries our stamp; a cancelled callback (return nil) or a
-- retried callback can therefore never be mistaken for success.
local stampCounter = 0
local function newStamp(jobId: string): string
	stampCounter += 1
	return ("%s:%d:%d:%f"):format(jobId, os.time(), stampCounter, os.clock())
end

local function committed(ok: boolean, result: any, stamp: string?): boolean
	return ok and type(result) == "table" and stamp ~= nil and result.stamp == stamp
end

-- Loads (and locks) a profile. Returns the entry; `loadFailed` entries are read-only.
function DataService.load(player: Player): Entry
	local b = backend or realBackend()
	local key = keyFor(player.UserId)
	local jobId = game.JobId
	local session = newStamp(jobId) -- a distinct fence for each load, even on the same server
	local lastErr: any = nil
	for attempt = 1, Config.Data.LoadRetries do
		local stamp: string? = nil
		local profile: Types.Profile? = nil
		local ok, result = b.update(key, function(old)
			-- UpdateAsync may run this callback several times: reset all captured state.
			stamp, profile = nil, nil
			if old ~= nil and lockedByOther(old, jobId, os.time()) then
				return nil
			end
			local p = if old == nil then DataService.defaultProfile() else DataService.migrate(old.profile)
			if p == nil then
				return nil
			end
			stamp, profile = newStamp(jobId), p
			return { profile = p, lock = { jobId = jobId, session = session, at = os.time() }, stamp = stamp }
		end)
		if committed(ok, result, stamp) and profile then
			local e: Entry = { profile = profile, key = key, session = session, locked = true, loadFailed = false, dirty = false, lost = false, memory = backend == nil and studioMemory }
			entries[player] = e
			return e
		end
		lastErr = if not ok then result else "locked by another server or unreadable"
		if attempt < Config.Data.LoadRetries then
			task.wait(Config.Data.RetryDelay)
		end
	end
	warn(("[Spit] profile load failed for %d: %s (session is read-only, nothing will be saved)"):format(player.UserId, tostring(lastErr)))
	-- Temporary defaults let the player play, but loadFailed blocks every save.
	local e: Entry = { profile = DataService.defaultProfile(), key = key, session = session, locked = false, loadFailed = true, dirty = false, lost = false, memory = false }
	entries[player] = e
	return e
end

function DataService.get(player: Player): Types.Profile?
	local e = entries[player]
	return e and e.profile or nil
end

-- Reads another player's stored profile without writing or locking (used to see how a transfer ended).
-- Returns the migrated profile, nil when there is none, or false when the read failed.
function DataService.peek(userId: number): any
	local b = backend or realBackend()
	local seen: any = nil
	local ok = b.update(keyFor(userId), function(old)
		seen = old
		return nil -- cancel: a peek never writes
	end)
	if not ok then
		return false
	end
	if type(seen) ~= "table" or type(seen.profile) ~= "table" then
		return nil
	end
	return DataService.migrate(Util.deepCopy(seen.profile)) or false
end

function DataService.isReadOnly(player: Player): boolean
	local e = entries[player]
	return e == nil or e.loadFailed or e.lost
end

-- What happens to this player's progress: "saved" (DataStore), "studio_memory" (Studio session store, lost when the
-- playtest stops), "readonly" (load failed or ownership lost: nothing is saved, so nothing may be earned) or "loading".
function DataService.mode(player: Player): string
	local e = entries[player]
	if e == nil then
		return "loading"
	elseif e.loadFailed or e.lost then
		return "readonly"
	elseif e.memory then
		return "studio_memory"
	end
	return "saved"
end

-- Studio specs only: the session store, or nil when this server is not using it.
function DataService.studioStore(): { [string]: any }?
	return if studioMemory and RunService:IsStudio() then memoryStore else nil
end

function DataService.markDirty(player: Player)
	local e = entries[player]
	if e then
		e.dirty = true
	end
end

-- Writes the profile and renews our lease. Only the server that currently owns the lock may
-- write; if another server took over, we stop saving for good (lost) instead of overwriting it.
-- Returns true only when the write was actually committed. Pending changes stay dirty otherwise.
local function saveUnlocked(player: Player, release: boolean?): boolean
	local e = entries[player]
	if not e or e.loadFailed or not e.locked or e.lost then
		return false -- never overwrite after a failed load or lost ownership
	end
	local b = backend or realBackend()
	local jobId = game.JobId
	local stamp: string? = nil
	local owned = true
	local ok, result = b.update(e.key, function(old)
		stamp = nil
		owned = old ~= nil and old.lock ~= nil and old.lock.jobId == jobId and old.lock.session == e.session
		if not owned then
			return nil -- someone else owns it (or it is gone): cancel the write
		end
		stamp = newStamp(jobId)
		if release then
			e.profile.lastLogout = os.time()
		end
		return { profile = Util.deepCopy(e.profile), lock = if release then nil else { jobId = jobId, session = e.session, at = os.time() }, stamp = stamp }
	end)
	if committed(ok, result, stamp) then
		e.dirty = false
		if release then
			e.locked = false
		end
		return true
	end
	if ok and not owned then
		e.lost = true
		warn(("[Spit] lost profile ownership for key %s; saving stopped"):format(e.key))
	end
	return false
end

-- Serialize autosave, receipt saves and release; stale in-flight writes cannot overwrite receipts.
local saving: { [Player]: boolean } = {}
local receiptDirty: { [Player]: number } = {}
function DataService.receiptPending(player: Player): boolean
	return receiptDirty[player] ~= nil
end
function DataService.markReceipt(player: Player)
	receiptDirty[player] = (receiptDirty[player] or 0) + 1
end
-- Waits for any write already in flight, then writes. saving[player] stays held until the backend call
-- truly returns: a hung UpdateAsync can still land later, so it is never abandoned or overlapped.
function DataService.save(player: Player, release: boolean?): boolean
	while saving[player] do task.wait() end
	saving[player] = true
	local receiptGeneration = receiptDirty[player]
	local ok, result = pcall(saveUnlocked, player, release)
	saving[player] = nil
	if ok and result and receiptDirty[player] == receiptGeneration then receiptDirty[player] = nil end
	return ok and result == true
end

-- Bounds only the caller's wait. The save runs in its own thread and keeps the lock until it finishes,
-- so a timeout means "not known to be stored yet" and the caller must not acknowledge anything.
function DataService.saveWithin(player: Player, seconds: number, release: boolean?): boolean
	local done, result = false, false
	task.spawn(function()
		result = DataService.save(player, release)
		done = true
	end)
	local deadline = os.clock() + seconds
	while not done and os.clock() < deadline do task.wait(0.05) end
	return done and result
end

function DataService.release(player: Player)
	DataService.save(player, true)
	entries[player] = nil
	receiptDirty[player] = nil
end

-- Renews every owned lease (dirty or not) and flushes dirty data. Each player saves in its own thread
-- (a hung write must not stall the others) and a player whose write is still in flight is skipped.
function DataService.renewAll()
	for p, e in pairs(entries) do
		if e.locked and not e.loadFailed and not e.lost and not saving[p] then
			task.spawn(DataService.save, p)
		end
	end
end

function DataService.start()
	Players.PlayerRemoving:Connect(function(p)
		DataService.release(p)
	end)
	game:BindToClose(function()
		local pending = 0
		for p in pairs(entries) do
			pending += 1
			task.spawn(function()
				DataService.save(p, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + Config.Data.CloseWait
		while pending > 0 and os.clock() < deadline do task.wait(0.1) end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveSeconds)
			DataService.renewAll()
		end
	end)
end

return DataService
