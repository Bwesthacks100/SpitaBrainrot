--!strict
-- Studio only (npm run build:place adds it as SocialSpec): require(ServerScriptService.SocialSpec)().
-- Runs the REAL SocialMath / SocialLogic / DataService against profiles: migration to v5, opt-in
-- trade sessions, changed offers, a crash at every step of a transfer, retries, gifts and
-- simultaneous claims, leaderboards. Returns the failure count.

local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Config = require(RS.Shared.Config)
local SocialMath = require(RS.Shared.SocialMath)
local DataService = require(SSS.Server.DataService)
local EconomyLogic = require(SSS.Server.EconomyLogic)
local ProgressionLogic = require(SSS.Server.ProgressionLogic)
local SocialLogic = require(SSS.Server.SocialLogic)
local SocialService = require(SSS.Server.SocialService)

return function(): number
	local failures = 0
	local function check(name: string, cond: boolean)
		if not cond then
			failures += 1
		end
		print((cond and "PASS " or "FAIL ") .. name)
	end
	local function copy(t: any): any
		return HttpService:JSONDecode(HttpService:JSONEncode(t))
	end
	local n = 0
	local function ctx(now: number?, fault: (() -> ())?): SocialLogic.Ctx
		return { now = now or 1000, newId = function()
			n += 1
			return "mail" .. n
		end, fault = fault }
	end
	local function item(id: string, extra: any?): any
		local it: any = { id = id, creature = "Toasty Toado", rarity = "Common", distance = 50, acquired = 1 }
		for k, v in extra or {} do
			it[k] = v
		end
		return it
	end
	local function prof(items: { any }?, optIn: boolean?): any
		local p: any = DataService.defaultProfile()
		p.inventory = items or {}
		p.social.tradeOptIn = optIn ~= false
		return p
	end
	local function ids(p: any): string
		local out = {}
		for _, i in p.inventory do
			table.insert(out, i.id)
		end
		table.sort(out)
		return table.concat(out, ",")
	end
	local function hasKeys(t: any): boolean
		return next(t) ~= nil
	end

	-- profile v5
	local v4 = { version = 4, money = 7, inventory = { item("a", { distance = 900 }), item("b", { distance = 120 }) }, bestDistance = 5000, extra = { keep = 1 } }
	local m: any = DataService.migrate(copy(v4))
	check("migration v4 -> v5 adds the social fields and keeps existing ones", m ~= nil and m.version == Config.Data.Version and #m.mailbox == 0 and m.social.tradeOptIn == false and m.records.longestSpit == 900 and m.extra.keep == 1 and m.money == 7)
	check("default profile is v5 and trading is opt-in", Config.Data.Version >= 5 and DataService.defaultProfile().social.tradeOptIn == false and DataService.defaultProfile().social.visitsOpen == true)
	local broken: any = DataService.migrate({ version = 5, mailbox = "x", records = { escapes = "many" }, social = 5 })
	check("a damaged social block is repaired, not trusted", broken ~= nil and #broken.mailbox == 0 and broken.records.escapes == 0 and broken.social.tradeOptIn == false)

	-- records
	local r: any = prof()
	SocialLogic.noteRun(r, "success", item("x", { distance = 700 }))
	SocialLogic.noteRun(r, "success", item("y", { distance = 300 }))
	SocialLogic.noteRun(r, "aborted", nil)
	check("records: escapes and streak grow, an abort changes nothing", r.records.escapes == 2 and r.records.winStreak == 2 and r.records.longestSpit == 700)
	SocialLogic.noteRun(r, "captured", nil)
	check("records: a capture ends the streak and keeps the best", r.records.winStreak == 0 and r.records.bestStreak == 2 and r.records.captures == 1)
	local e: any = prof({ item("p", { rarity = "Rare" }) })
	e.placements = { ["1"] = "p" }
	e.padCash = { ["1"] = 40 }
	EconomyLogic.collect(e, 1)
	check("lifetime money counts a collection", e.records.lifetimeMoney == 40)

	-- sessions
	local a, b = prof({ item("a1"), item("a2") }), prof({ item("b1") })
	local off = prof({}, false)
	local s0, why0 = SocialLogic.invite("t", a, off, 1, 2, 0)
	check("an invitation needs both players opted in", s0 == nil and why0 == "not_opted_in")
	local s = SocialLogic.invite("t", a, b, 1, 2, 0) :: SocialLogic.Session
	check("an unanswered invite does not block rebirth", not SocialLogic.hasTradeOffer(s, 2, b))
	SocialLogic.accept(s, 2, 1)
	local fav = prof({ item("f", { favorite = true }), item("l", { locked = true }), item("ok") })
	local blocked = {}
	for _, id in { "f", "l", "nope" } do
		blocked[id] = SocialLogic.offerProblem(fav, { id })
	end
	check("favorites, locked and unknown items cannot be offered", blocked.f == "favorite" and blocked.l == "locked" and blocked.nope == "unknown_item" and SocialLogic.offerProblem(fav, { "ok" }) == nil)
	SocialLogic.setOffer(s, 1, a, { "a1" }, 3)
	check("only the player offering a creature is blocked", SocialLogic.hasTradeOffer(s, 1, a) and not SocialLogic.hasTradeOffer(s, 2, b))
	check("an approval of an old revision is refused", SocialLogic.approve(s, 1, 0, 4).reason == "changed")
	SocialLogic.approve(s, 1, s.rev, 4)
	SocialLogic.approve(s, 2, s.rev, 5)
	check("two approvals start the countdown", s.state == "countdown" and s.countdownEnd == 5 + Config.Social.TradeCountdownSeconds)
	SocialLogic.setOffer(s, 2, b, { "b1" }, 6)
	check("changing an offer resets both approvals and the countdown", s.state == "open" and not s.approved[1] and not s.approved[2])
	SocialLogic.approve(s, 1, s.rev, 7)
	SocialLogic.approve(s, 2, s.rev, 7)
	check("the countdown finishes into ready", SocialLogic.tick(s, 7 + Config.Social.TradeCountdownSeconds) == "ready")
	EconomyLogic.sell(a, "a1")
	check("a sold creature no longer blocks rebirth", not SocialLogic.hasTradeOffer(s, 1, a))
	check("a sold item fails validation at commit", not SocialLogic.validate(s, a, b).ok)

	-- crash at every step of a transfer
	local STEPS = { "prepA", "prepB", "savePrep", "decideA", "saveA", "applyA", "applyB", "saveAfterA", "saveAfterB" }
	local function spec(txn: string, partner: number, give: { string }, get: { any }): SocialLogic.Spec
		return { txn = txn, partner = partner, kind = "trade", give = give, get = get, deliver = "inventory", note = "", fromName = "x" }
	end
	local function world(): any
		local w: any = { A = prof({ item("a1", { creature = "Banana Bandito" }), item("a2") }), B = prof({ item("b1", { creature = "Pickle Pigeon" }) }), store = {} }
		w.save = function(k: string)
			w.store[k] = HttpService:JSONEncode(w[k])
		end
		w.save("A")
		w.save("B")
		return w
	end
	local function run(w: any, txn: string, crashAfter: string?)
		local pa, pb = w.A, w.B
		local getA, getB = { copy(pb.inventory[1]) }, { copy(pa.inventory[1]) }
		local function stop(step: string): boolean
			return crashAfter == step
		end
		SocialLogic.prepare(pa, spec(txn, 2, { "a1" }, getA), 1000)
		if stop("prepA") then return end
		SocialLogic.prepare(pb, spec(txn, 1, { "b1" }, getB), 1000)
		if stop("prepB") then return end
		w.save("A")
		w.save("B")
		if stop("savePrep") then return end
		SocialLogic.decide(pa, txn, 1001)
		if stop("decideA") then return end
		w.save("A")
		if stop("saveA") then return end
		SocialLogic.apply(pa, txn, ctx(1002))
		if stop("applyA") then return end
		SocialLogic.apply(pb, txn, ctx(1002))
		if stop("applyB") then return end
		w.save("A")
		if stop("saveAfterA") then return end
		w.save("B")
	end
	local LATE = 1000 + Config.Social.TransferTimeoutSeconds + 1
	local allOk = true
	for _, step in STEPS do
		for _, order in { { "A", "B" }, { "B", "A" } } do
			local w = world()
			run(w, "T9", step)
			for _, now in { 1005, LATE } do
				local mem: any = { A = DataService.migrate(HttpService:JSONDecode(w.store.A)), B = DataService.migrate(HttpService:JSONDecode(w.store.B)) }
				for _, k in order do
					local other = if k == "A" then "B" else "A"
					SocialLogic.reconcile(mem[k], function(_, txn)
						return SocialLogic.stateIn(mem[other], txn)
					end, ctx(now))
					w.store[k] = HttpService:JSONEncode(mem[k])
				end
			end
			local A: any, B: any = HttpService:JSONDecode(w.store.A), HttpService:JSONDecode(w.store.B)
			local swapped = ids(A) == "a2,b1" and ids(B) == "a1"
			local untouched = ids(A) == "a1,a2" and ids(B) == "b1"
			local committed = step == "saveA" or step == "applyA" or step == "applyB" or step == "saveAfterA" or step == "saveAfterB"
			local clean = not hasKeys(A.transfers) and not hasKeys(B.transfers)
			if not (clean and (if committed then swapped else untouched)) then
				allOk = false
				print("  crash step " .. step .. " -> A " .. ids(A) .. " B " .. ids(B))
			end
		end
	end
	check("a crash at every step ends all-or-nothing, with no loss, no duplicate and nothing left reserved", allOk)
	local w2 = world()
	run(w2, "T1", nil)
	local before = copy({ w2.A, w2.B })
	SocialLogic.apply(w2.A, "T1", ctx(2000))
	SocialLogic.apply(w2.B, "T1", ctx(2000))
	check("a retried apply changes nothing; each owner counted the trade once", copy({ w2.A, w2.B })[1].trades.done.T1 == before[1].trades.done.T1 and w2.A.records.trades == 1 and w2.B.records.trades == 1 and SocialLogic.prepare(w2.A, spec("T1", 2, {}, {}), 1).reason == "repeat")
	local w3 = world()
	run(w3, "T3", "savePrep")
	check("reserved creatures cannot be sold, placed or offered during a transfer", EconomyLogic.sell(w3.A, "a1").reason == "reserved" and EconomyLogic.place(w3.A, "a1", 1).reason == "reserved" and SocialLogic.offerProblem(w3.A, { "a1" }) == "reserved" and ProgressionLogic.machine(w3.A, "a1", 0.5, { now = 0, newId = function() return "x" end }).reason == "reserved")
	local pf = prof({ item("g1") })
	SocialLogic.prepare(pf, spec("F", 2, { "g1" }, {}), 1000)
	SocialLogic.decide(pf, "F", 1000)
	local backup = copy(pf)
	local bad = SocialLogic.apply(pf, "F", ctx(1001, function()
		error("boom")
	end))
	check("a fault in the middle of apply restores the profile; the retry works", bad.reason == "failed" and ids(pf) == ids(backup) and pf.transfers.F ~= nil and SocialLogic.apply(pf, "F", ctx(1002)).ok and ids(pf) == "")

	-- review: evidence outlives 150 later transfers; a failed-load partner is never proof
	local wl = world()
	run(wl, "LATE1", "saveAfterA")
	local a2: any = DataService.migrate(HttpService:JSONDecode(wl.store.A))
	local b2: any = DataService.migrate(HttpService:JSONDecode(wl.store.B))
	for i = 1, 150 do
		local t = "N" .. i
		a2.transfers[t] = { txn = t, partner = 9, kind = "gift", give = {}, get = {}, deliver = "mailbox", note = "", fromName = "x", state = "decided", at = 1500 + i }
		SocialLogic.apply(a2, t, ctx(1500 + i))
	end
	check("commit evidence survives 150 later transfers, so the late partner completes", a2.trades.done.LATE1 ~= nil and SocialLogic.reconcileAction(b2, "LATE1", SocialLogic.stateIn(a2, "LATE1"), LATE) == "apply")
	-- An expired committed proof and a rolled-back partner both appear gone to the same prepared side.
	local wa, wu = world(), world()
	run(wa, "OLD", "saveAfterA")
	run(wu, "OLD", "savePrep")
	local ca, cb = HttpService:JSONDecode(wa.store.A), HttpService:JSONDecode(wa.store.B)
	local ua, ub = HttpService:JSONDecode(wu.store.A), HttpService:JSONDecode(wu.store.B)
	local age = 1003 + Config.Social.DoneKeepSeconds + 1
	ca.transfers.PRUNE = { txn = "PRUNE", partner = 9, kind = "gift", give = {}, get = {}, deliver = "mailbox", note = "", fromName = "x", state = "decided", at = age }
	SocialLogic.apply(ca, "PRUNE", ctx(age))
	SocialLogic.rollback(ua, "OLD")
	local stateA, stateU = SocialLogic.stateIn(ca, "OLD"), SocialLogic.stateIn(ua, "OLD")
	local actionA = SocialLogic.reconcile(cb, function() return stateA end, ctx(age))
	local actionU = SocialLogic.reconcile(ub, function() return stateU end, ctx(age))
	local forcedRollback, forcedApply = copy(cb), copy(ub)
	SocialLogic.rollback(forcedRollback, "OLD")
	SocialLogic.apply(forcedApply, "OLD", ctx(age))
	check("expired evidence leaves ambiguous histories waiting: forced outcomes duplicate items", stateA == "gone" and stateU == "gone" and actionA.OLD == "waiting" and actionU.OLD == "waiting" and cb.inventory[1].reserved == "OLD" and ub.inventory[1].reserved == "OLD" and ids(ca) == "a2,b1" and ids(forcedRollback) == "b1" and ids(ua) == "a1,a2" and ids(forcedApply) == "a1")
	local defaults = prof()
	check("a failed-load partner's default profile is not proof (wait or use the stored profile)", SocialLogic.stateIn(defaults, "LATE1") == "gone" and SocialLogic.lookupState(defaults, true, false, "LATE1") == "unknown" and SocialLogic.lookupState(defaults, true, a2, "LATE1") == "applied" and SocialLogic.reconcileAction(b2, "LATE1", "unknown", LATE) == "wait")

	-- gifts and the mailbox
	local g1, g2 = prof({ item("a1") }), prof({})
	local gs = { txn = "G1", partner = 2, kind = "gift", give = { "a1" }, get = {}, deliver = "mailbox", note = "", fromName = "Ann" }
	local gr = { txn = "G1", partner = 1, kind = "gift", give = {}, get = { copy(g1.inventory[1]) }, deliver = "mailbox", note = "", fromName = "Ann" }
	SocialLogic.prepare(g1, gs, 1000)
	SocialLogic.prepare(g2, gr, 1000)
	SocialLogic.decide(g1, "G1", 1000)
	SocialLogic.apply(g1, "G1", ctx())
	SocialLogic.apply(g2, "G1", ctx())
	SocialLogic.apply(g2, "G1", ctx())
	check("a gift lands in the mailbox once and leaves the sender once", #g1.inventory == 0 and #g2.mailbox == 1 and #g2.inventory == 0 and g1.records.gifts == 1)
	local mailId = g2.mailbox[1].id
	local c1, c2 = SocialLogic.claim(g2, mailId, ctx()), SocialLogic.claim(g2, mailId, ctx())
	check("simultaneous claims give the creature once", c1.ok and c2.reason == "unknown_mail" and ids(g2) == "a1" and #g2.mailbox == 0)

	-- achievements, titles, boards
	local ach = prof()
	ach.records.escapes = 10
	local got = SocialLogic.checkAchievements(ach, SocialMath.stats(ach, 0), 5)
	local again = SocialLogic.checkAchievements(ach, SocialMath.stats(ach, 0), 6)
	check("achievements pay once and unlock their title", #got == 2 and #again == 0 and ProgressionLogic.setTitle(ach, "Escape Artist").ok and ProgressionLogic.setTitle(ach, "Curator").reason == "locked")
	check("alert levels", SocialMath.alertLevel("Epic") == nil and SocialMath.alertLevel("Legendary") == "server" and SocialMath.alertLevel("Divine") == "global")
	local store: { [string]: { SocialMath.Entry } } = { power = { { userId = 1, name = "one", score = 10 }, { userId = 7, name = "seven", score = 4 } } }
	SocialService.setBoardBackend({
		set = function(id, uid, score)
			store[id] = store[id] or {}
			table.insert(store[id], { userId = uid, name = "p" .. uid, score = score })
			return true
		end,
		top = function(id)
			return store[id]
		end,
	})
	-- Online players are merged into a board, so on a live server look only at the two stored entries.
	local top = {}
	for _, e in SocialService.board("power") do
		if e.userId == 1 or e.userId == 7 then
			table.insert(top, e)
		end
	end
	check("a leaderboard ranks the stored scores best first", #top == 2 and top[1].userId == 1 and top[2].userId == 7)
	local order = SocialMath.rank({ { userId = 3, name = "c", score = 5 }, { userId = 1, name = "a", score = 9 }, { userId = 2, name = "b", score = 5 } }, 3)
	check("ranking is stable on ties and scores are whole numbers", order[1].userId == 1 and order[2].userId == 2 and SocialMath.boardScore(12.9) == 12 and SocialMath.boardScore(-1) == 0)
	SocialService.setBoardBackend(nil)

	print(failures == 0 and "ALL PASS" or (failures .. " FAILED"))
	SocialService.setBoardBackend(nil) -- back to the real leaderboards
	return failures
end
