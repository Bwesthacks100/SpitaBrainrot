--!strict
-- Versioned profiles. Rules (persistence.md):
--  * dev/Studio use an isolated store name, never the production key space
--  * a failed load NEVER falls back to defaults that can be saved over real data
--  * session lock stops two servers writing one profile

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = {}

type Entry = { profile: Types.Profile, key: string, locked: boolean, loadFailed: boolean, dirty: boolean }
local entries: { [Player]: Entry } = {}

-- Backend is injectable so specs can run without DataStore access.
export type Backend = {
	update: (key: string, fn: (old: any) -> any) -> (boolean, any),
}

local function realBackend(): Backend
	local store = DataStoreService:GetDataStore(DataService.storeName())
	return {
		update = function(key, fn)
			return pcall(function()
				return store:UpdateAsync(key, fn)
			end)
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

function DataService.defaultProfile(): Types.Profile
	return {
		version = Config.Data.Version,
		money = 0,
		power = Config.Balance.StartPower,
		speedLevel = Config.Balance.StartSpeedLevel,
		bestDistance = 0,
		settings = { reducedCameraMotion = false },
		lastLogout = 0,
	}
end

-- Ordered migrations: migrations[n] upgrades version n to n+1.
local migrations: { [number]: (any) -> () } = {}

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
	-- Fill any missing fields without discarding existing ones.
	local base = DataService.defaultProfile()
	for k, v in pairs(base) do
		if raw[k] == nil then
			raw[k] = Util.deepCopy(v)
		end
	end
	if type(raw.settings) ~= "table" then
		raw.settings = Util.deepCopy(base.settings)
	end
	return raw :: Types.Profile
end

local function keyFor(userId: number): string
	return Config.Data.KeyPrefix .. userId
end

local function lockedByOther(stored: any, jobId: string, now: number): boolean
	local lock = stored and stored.lock
	return lock ~= nil and lock.jobId ~= jobId and now - lock.at < Config.Data.LockSeconds
end

-- Loads (and locks) a profile. Returns the entry; `loadFailed` entries are read-only.
function DataService.load(player: Player): Entry
	local b = backend or realBackend()
	local key = keyFor(player.UserId)
	local jobId = game.JobId
	local lastErr: any = nil
	for attempt = 1, Config.Data.LoadRetries do
		local loaded: any = nil
		local refused = false
		local ok, err = b.update(key, function(old)
			if old ~= nil and lockedByOther(old, jobId, os.time()) then
				refused = true
				return nil -- nil from UpdateAsync cancels the write
			end
			local profile = if old == nil then DataService.defaultProfile() else DataService.migrate(old.profile)
			if profile == nil then
				refused = true
				return nil
			end
			loaded = profile
			return { profile = profile, lock = { jobId = jobId, at = os.time() } }
		end)
		if ok and loaded then
			local e: Entry = { profile = loaded, key = key, locked = true, loadFailed = false, dirty = false }
			entries[player] = e
			return e
		end
		lastErr = if ok then (if refused then "locked or unreadable" else "no result") else err
		if attempt < Config.Data.LoadRetries then
			task.wait(Config.Data.RetryDelay)
		end
	end
	warn(("[Spit] profile load failed for %d: %s (session is read-only, nothing will be saved)"):format(player.UserId, tostring(lastErr)))
	-- Temporary defaults let the player play, but loadFailed blocks every save.
	local e: Entry = { profile = DataService.defaultProfile(), key = key, locked = false, loadFailed = true, dirty = false }
	entries[player] = e
	return e
end

function DataService.get(player: Player): Types.Profile?
	local e = entries[player]
	return e and e.profile or nil
end

function DataService.isReadOnly(player: Player): boolean
	local e = entries[player]
	return e == nil or e.loadFailed
end

function DataService.markDirty(player: Player)
	local e = entries[player]
	if e then
		e.dirty = true
	end
end

function DataService.save(player: Player, release: boolean?): boolean
	local e = entries[player]
	if not e or e.loadFailed or not e.locked then
		return false -- never overwrite after a failed load
	end
	local b = backend or realBackend()
	local jobId = game.JobId
	local ok = b.update(e.key, function(old)
		if old ~= nil and lockedByOther(old, jobId, os.time()) then
			return nil
		end
		if release then
			e.profile.lastLogout = os.time()
		end
		return { profile = e.profile, lock = if release then nil else { jobId = jobId, at = os.time() } }
	end)
	if ok then
		e.dirty = false
		if release then
			e.locked = false
		end
	end
	return ok
end

function DataService.release(player: Player)
	DataService.save(player, true)
	entries[player] = nil
end

function DataService.start()
	Players.PlayerRemoving:Connect(function(p)
		DataService.release(p)
	end)
	game:BindToClose(function()
		for p in pairs(entries) do
			DataService.save(p, true)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Data.AutosaveSeconds)
			for p, e in pairs(entries) do
				if e.dirty then
					DataService.save(p)
				end
			end
		end
	end)
end

return DataService
