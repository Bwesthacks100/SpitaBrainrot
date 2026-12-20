--!strict
-- Studio only: tests/ is not Rojo-mapped. Paste this file into a temporary ModuleScript under
-- ServerScriptService, then in the command bar: require(game.ServerScriptService.LaunchSpec)()
-- Returns number of failures. Mirrors tests/node/run.js against the REAL Luau modules.
-- STATUS: not yet run (no Studio session available to this task); see state/TESTS.md.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local LaunchMath = require(RS.Shared.LaunchMath)
local Config = require(RS.Shared.Config)
local ShotLogic = require(SSS.Server.ShotLogic)
local DataService = require(SSS.Server.DataService)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end

	local function shot(meter: number)
		local st = ShotLogic.newState()
		ShotLogic.begin(st, 0, true)
		local t = meter * Config.Shot.MeterPeriod / 2
		return ShotLogic.release(st, t, t, true, 10, 0)
	end

	local weak, normal, perfect = shot(0.2), shot(0.65), shot(0.93)
	check("tiers", weak.tier == "Weak" and normal.tier == "Good" and perfect.tier == "Perfect")
	check("distance increases with tier", (weak.distance :: number) < (normal.distance :: number) and (normal.distance :: number) < (perfect.distance :: number))

	local st = ShotLogic.newState()
	check("begin off-pad rejected", ShotLogic.begin(st, 0, true).ok and ShotLogic.cancel(st) and ShotLogic.begin(st, 0, false).reason == "out_of_pad")
	ShotLogic.begin(st, 0, true)
	check("release off-pad rejected", ShotLogic.release(st, 1, 1, false, 10, 0).reason == "out_of_pad")

	local c = ShotLogic.newState()
	ShotLogic.begin(c, 0, true)
	ShotLogic.cancel(c)
	check("cancelled input yields no shot", ShotLogic.release(c, 1, 1, true, 10, 0).reason == "not_charging")

	check("rarity inclusive", LaunchMath.rarityFor(100) == "Common" and LaunchMath.rarityFor(100.001) == "Uncommon")
	check("balance example", math.abs(LaunchMath.runnerSpeed(6) - 32) < 1e-9 and math.abs(250 / 32 - 7.8125) < 1e-9)

	-- DataService lease: a foreign lock must make save/release fail, keep data dirty, and never overwrite.
	do
		local store: any = {}
		local cancelReturnsOld = true
		DataService.setBackend({
			update = function(key, fn)
				local old = store[key]
				local new = fn(old)
				if new == nil then
					return true, if cancelReturnsOld then old else nil
				end
				store[key] = new
				return true, new
			end,
		})
		local p = { UserId = -2 } :: any
		local e = DataService.load(p)
		check("lease: load commits", e.locked and not e.loadFailed)
		e.profile.bestDistance = 28
		DataService.markDirty(p)
		store["player_-2"].lock = { jobId = "OTHER", at = os.time() } -- another server took over
		store["player_-2"].profile.bestDistance = 54
		check("lease: stale save fails", DataService.save(p) == false)
		check("lease: newer progress kept", store["player_-2"].profile.bestDistance == 54)
		check("lease: ownership lost stops saving", DataService.isReadOnly(p) and DataService.save(p, true) == false)
		DataService.release(p)
		DataService.setBackend(nil)
	end

	-- A delayed save from a previous same-server session must not overwrite a later rejoin.
	do
		local HttpService = game:GetService("HttpService")
		local store: any = {}
		local pause, entered, resume = false, false, false
		local function copy(value: any): any
			return if value == nil then nil else HttpService:JSONDecode(HttpService:JSONEncode(value))
		end
		DataService.setBackend({ update = function(key, fn)
			if pause then
				pause, entered = false, true
				while not resume do task.wait() end
			end
			local old = copy(store[key])
			local value = fn(old)
			if value ~= nil then store[key] = copy(value) end
			return true, copy(store[key])
		end })
		local first, second = { UserId = -3 } :: any, { UserId = -3 } :: any
		DataService.load(first)
		DataService.get(first).money = 111
		pause = true
		local oldResult: boolean? = nil
		task.spawn(function() oldResult = DataService.save(first) end)
		while not entered do task.wait() end
		DataService.load(second)
		DataService.get(second).money = 222
		local newResult = DataService.save(second)
		resume = true
		while oldResult == nil do task.wait() end
		check("lease: delayed old same-server session cannot overwrite a rejoin", newResult and not oldResult and store["player_-3"].profile.money == 222 and DataService.isReadOnly(first))
		local legacy = { UserId = -4 } :: any
		local legacyProfile = DataService.defaultProfile()
		legacyProfile.money = 88
		store["player_-4"] = { profile = legacyProfile, lock = { jobId = game.JobId, at = os.time() } }
		local migrated = DataService.load(legacy)
		local migratedSave = DataService.save(legacy)
		check("lease: existing same-server lock gains a session fence without losing data", migratedSave and migrated.profile.money == 88 and type(store["player_-4"].lock.session) == "string")
		DataService.release(legacy)
		DataService.release(first)
		DataService.release(second)
		DataService.setBackend(nil)
	end

	-- DataService: a failed load must never be saved over.
	local writes = 0
	DataService.setBackend({
		update = function(_key, _fn)
			writes += 1
			return false, "simulated outage"
		end,
	})
	local fake = { UserId = -1 } :: any
	Config.Data.RetryDelay = 0
	local entry = DataService.load(fake)
	local before = writes
	check("failed load is read-only", entry.loadFailed and DataService.save(fake) == false and writes == before)
	DataService.setBackend(nil)

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	return failures
end
