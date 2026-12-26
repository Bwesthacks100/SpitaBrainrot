--!strict
-- Isolated Studio only. No Marketplace prompts or production DataStore writes.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Config = require(RS.Shared.Config)
local Util = require(RS.Shared.Util)
local D = require(SSS.Server.DataService)
local S = require(SSS.Server.StoreLogic)
local Service = require(SSS.Server.StoreService)
local T = require(SSS.Server.TrainingLogic)
local P = require(SSS.Server.ProgressionLogic)
local WB = require(SSS.Server.WorldBuilder)
return function()
	local failures = 0
	local function check(name, condition)
		print((if condition then "PASS " else "FAIL ") .. name)
		if not condition then failures += 1 end
	end
	local saved = Util.deepCopy(Config.Products)
	local rules = Config.Store.RulesVerified
	Config.Store.RulesVerified = 1
	for i, p in Config.Products do p.Enabled = true; p.Id = -1000 - i end -- fixture IDs never sent to Roblox
	local function receipt(key, id, player)
		return {ProductId = S.product(key).Id, PurchaseId = id, PlayerId = player and player.UserId or 1}
	end
	local function grant(p, key, id) return S.processReceipt(p, receipt(key, id), {now=1, eligible=true}) end
	local function rich(p)
		p.money = 1e15
		p.inventory = {{id="zone12",creature="Turbo Turtello",rarity="Transcendent",distance=60000,acquired=1}}
	end
	local ok, err = pcall(function()
		local st = WB.trainingStation(1, "Treadmill")
		if st then
			local belt = (st:FindFirstChild("Visual") :: Instance):FindFirstChild("Conveyor") :: BasePart
			local plain, plainMaterial = belt.Color, belt.Material
			WB.setTrainingTier(1, "Treadmill", 1, true)
			local rails = {}
			for _, r in (st:FindFirstChild("QuantumVisual") :: Instance):GetChildren() do table.insert(rails, r) end
			check("quantum rails match the belt", #rails == 2 and math.abs((rails[1] :: BasePart).Size.X - belt.Size.X) < 1e-3
				and math.abs(((rails[1] :: BasePart).Position - belt.Position):Dot(belt.CFrame.RightVector)) < 1e-3 and belt.Color ~= plain and st:GetAttribute("Quantum") == true)
			WB.setTrainingTier(1, "Treadmill", 1, false)
			check("quantum look restores", st:FindFirstChild("QuantumVisual") == nil and st:GetAttribute("Quantum") == false
				and belt.Color == plain and belt.Material == plainMaterial)
		end
		local p = D.defaultProfile()
		p.progression.rebirths = 3
		local plain = T.tick(p)
		S.syncPass(p, "quantum", true)
		check("Quantum stacks with rebirth and only doubles treadmill gain", T.tick(p) == plain * 2 and S.speed(p) == 1 and S.power(p) == 1)
		local qp = S.product("quantum")
		check("Quantum text is built from Value", string.find(S.describe(qp), tostring(qp.Value) .. "x treadmill", 1, true) ~= nil and not string.find(S.describe(qp), "{value}", 1, true))
		local q = D.defaultProfile()
		q.progression.rebirths = 3
		check("spit gain unchanged", T.hit(p, 1, 0).added == T.hit(q, 1, 0).added)
		p = D.defaultProfile()
		check("paid tier bypasses cash and stat", grant(p,"tier_4","a").ok and p.treadmillTier == 5 and p.money == 0 and p.speedLevel == Config.Balance.StartSpeedLevel)
		check("duplicate receipt grants once", grant(p,"tier_4","a").duplicate and p.treadmillTier == 5)
		check("repeat purchase grants again", grant(p,"tier_4","b").ok and p.treadmillTier == 9)
		local before = p.treadmillTier
		S.promptFinished(p,"tier_4",false)
		check("cancel changes nothing", p.treadmillTier == before)
		p.treadmillTier = 18
		check("over-cap prompt rejected", not S.canPrompt(p,S.product("tier_3")) and S.canPrompt(p,S.product("tier_1")))
		grant(p,"tier_4","late")
		check("delayed overflow preserved", p.treadmillTier == 20 and p.store.pendingTiers == 2)
		grant(p,"tier_3","concurrent")
		check("second paid receipt at cap preserved", p.treadmillTier == 20 and p.store.pendingTiers == 5)
		S.syncPass(p,"quantum",true)
		rich(p)
		local _, ids = P.rebirthPreview(p)
		local ctx = {now=1,newId=function() return "exclusive" end, fault=function() error("injected reset failure") end}
		check("failed reset restores pending credit", not P.rebirth(p,"failed",ctx,ids).ok and p.store.pendingTiers == 5 and p.treadmillTier == 20)
		ctx.fault = nil
		check("rebirth resets applied tiers and delivers unconsumed credit", P.rebirth(p,"reset",ctx,ids).ok and p.treadmillTier == 6 and p.store.pendingTiers == 0 and S.quantum(p) == 2)
		rich(p); local _, nextIds = P.rebirthPreview(p)
		check("next rebirth resets all consumed tiers", P.rebirth(p,"reset2",ctx,nextIds).ok and p.treadmillTier == 1 and S.quantum(p) == 2)
		local player = game:GetService("Players"):GetPlayers()[1]
		assert(player, "run in solo Play")
		local stored = nil
		local fail, uncertain, pause = false, false, false
		local entered, resume = false, false
		local hang, freed, calls = false, false, 0
		D.setBackend({update=function(_, fn)
			calls += 1
			local value = fn(Util.deepCopy(stored))
			if hang then while not freed do task.wait() end end -- a write that returns only when released
			if pause then entered = true; while not resume do task.wait() end end
			if fail then return false, "injected save failure" end
			if value then stored = Util.deepCopy(value) end
			if uncertain then return false, "lost acknowledgement" end
			return true, Util.deepCopy(stored)
		end})
		D.load(player)
		fail = true
		local r = receipt("tier_3","savefailure",player)
		check("save failure never acknowledges", Service.process(r) == Enum.ProductPurchaseDecision.NotProcessedYet and D.receiptPending(player))
		fail = false
		check("retry persists once", Service.process(r) == Enum.ProductPurchaseDecision.PurchaseGranted and stored.profile.treadmillTier == 4 and not D.receiptPending(player))
		uncertain = true
		local r2 = receipt("tier_1","uncertain",player)
		check("uncertain write not acknowledged", Service.process(r2) == Enum.ProductPurchaseDecision.NotProcessedYet)
		uncertain = false
		D.release(player); D.load(player)
		check("rejoin after uncertain write does not duplicate", Service.process(r2) == Enum.ProductPurchaseDecision.PurchaseGranted and D.get(player).treadmillTier == 5)
		-- Hold an old autosave snapshot in flight, then deliver two receipts concurrently.
		pause, entered, resume = true, false, false
		local done, a, b = false, nil, nil
		task.spawn(function() D.save(player); done = true end)
		while not entered do task.wait() end
		task.spawn(function() a = Service.process(receipt("tier_3","parallel-a",player)) end)
		task.spawn(function() b = Service.process(receipt("tier_4","parallel-b",player)) end)
		task.wait()
		check("receipt guard survives an older autosave", D.receiptPending(player))
		pause, resume = false, true
		while not done or not a or not b do task.wait() end
		check("serialized saves retain both paid grants", a == Enum.ProductPurchaseDecision.PurchaseGranted and b == a and stored.profile.treadmillTier == 12)
		S.syncPass(D.get(player),"quantum",true)
		D.release(player); D.load(player)
		check("rejoin retains pass and paid tiers", S.quantum(D.get(player)) == 2 and D.get(player).treadmillTier == 12)
		-- A hung UpdateAsync: the wait is bounded, the write is never abandoned or overlapped, and it may land late.
		local oldWait = Config.Data.ReceiptSaveWait
		Config.Data.ReceiptSaveWait = 0.5
		local baseTier = D.get(player).treadmillTier
		hang, freed = true, false
		local hungReceipt = receipt("tier_1", "hung", player)
		local callsBefore = calls
		check("hung write: receipt waits a bounded time and is not acknowledged", Service.process(hungReceipt) == Enum.ProductPurchaseDecision.NotProcessedYet and D.receiptPending(player))
		local laterDone = false
		task.spawn(function() D.save(player); laterDone = true end)
		task.wait(0.3)
		check("hung write: a later save does not overlap it", calls == callsBefore + 1 and not laterDone)
		hang, freed = false, true
		while not laterDone do task.wait() end
		check("late-landing write stored the grant once", stored.profile.treadmillTier == baseTier + 1 and stored.profile.store.receipts ~= nil)
		check("retried receipt is a duplicate: acknowledged, not granted twice", Service.process(hungReceipt) == Enum.ProductPurchaseDecision.PurchaseGranted and D.get(player).treadmillTier == baseTier + 1 and stored.profile.treadmillTier == baseTier + 1 and not D.receiptPending(player))
		Config.Data.ReceiptSaveWait = oldWait
		D.release(player)
	end)
	D.setBackend(nil)
	for i, p in Config.Products do p.Enabled, p.Id = saved[i].Enabled, saved[i].Id end
	Config.Store.RulesVerified = rules
	check("spec completes", ok)
	if not ok then warn(err) end
	return failures
end
