--!strict
-- Pure social rules, server authority. Three parts:
--  * records and achievements (win streak, escapes, lifetime money, ...)
--  * the trade session state machine (invite -> open -> two approvals on one revision -> countdown)
--  * durable transfers between two owners (trade and gift) and the mailbox
-- A transfer is two-phase: `prepare` writes a recovery record on EACH owner and reserves the items,
-- `decide` makes the commit durable on one owner, `apply` moves things once per owner (the txn is
-- remembered in trades.done), and `reconcile` finishes or rolls back a record found after a crash or
-- a rejoin. Nothing here yields; SocialService saves between the steps.
-- tests/node/socialmirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local SocialMath = require(Shared:WaitForChild("SocialMath"))
local Types = require(Shared:WaitForChild("Types"))
local Util = require(Shared:WaitForChild("Util"))
local ProgressionLogic = require(script.Parent:WaitForChild("ProgressionLogic"))
local StoreLogic = require(script.Parent:WaitForChild("StoreLogic"))

local S = Config.Social
local SocialLogic = {}

export type Result = { ok: boolean, reason: string?, [string]: any }
export type Ctx = { now: number, newId: () -> string, fault: (() -> ())? }

local function fail(reason: string): Result
	return { ok = false, reason = reason }
end

local function findItem(profile: Types.Profile, id: any): (Types.InventoryItem?, number?)
	if type(id) ~= "string" then
		return nil, nil
	end
	for i, item in profile.inventory do
		if item.id == id then
			return item, i
		end
	end
	return nil, nil
end

-- Room for `extra` more creatures after `leaving` have gone.
function SocialLogic.capacity(profile: Types.Profile): number
	return EconomyMath.storageCapacity(profile.upgrades.Storage or 0) + StoreLogic.storageBonus(profile)
end

local function hasRoomFor(profile: Types.Profile, leaving: number, arriving: number): boolean
	return arriving <= leaving or #profile.inventory - leaving + arriving <= SocialLogic.capacity(profile)
end

-- Runs `fn`; if it errors every field is put back and the call fails with "failed".
local function transact(profile: Types.Profile, fn: () -> Result): Result
	local backup = Util.deepCopy(profile)
	local ok, result = pcall(fn)
	if ok then
		return result :: Result
	end
	Util.restoreInto(profile, backup)
	return fail("failed")
end

-- ---- records and achievements ----

-- Called once per resolved run. A success is an escape (it extends the streak, records the spit);
-- a capture ends the streak; an abort (disconnect, reset) changes nothing.
function SocialLogic.noteRun(profile: Types.Profile, outcome: string, item: Types.InventoryItem?)
	local r = profile.records
	if not r then
		return
	end
	if outcome == "success" then
		r.escapes += 1
		r.winStreak += 1
		r.bestStreak = math.max(r.bestStreak, r.winStreak)
		if item then
			r.longestSpit = math.max(r.longestSpit, item.distance)
		end
	elseif outcome == "captured" then
		r.captures += 1
		r.winStreak = 0
	end
end

function SocialLogic.noteMoney(profile: Types.Profile, amount: number)
	if Util.isFiniteNumber(amount) and amount > 0 then
		profile.records.lifetimeMoney += amount
	end
end

-- Unlocks every achievement whose stat has reached its goal; each unlocks and pays once.
function SocialLogic.checkAchievements(profile: Types.Profile, stats: { [string]: number }, now: number): { any }
	local out = {}
	for _, a in Config.Achievements do
		if profile.achievements[a.Id] == nil and (stats[a.Stat] or 0) >= a.Goal then
			profile.achievements[a.Id] = now
			profile.money += a.Reward
			table.insert(out, { id = a.Id, name = a.Name, reward = a.Reward, title = a.Title })
		end
	end
	return out
end

-- A visit counts for both players when the host allows visitors.
function SocialLogic.visit(visitor: Types.Profile, target: Types.Profile): Result
	if not target.social.visitsOpen then
		return fail("closed")
	end
	visitor.records.visitsMade += 1
	target.records.visitsReceived += 1
	return { ok = true }
end

-- ---- trade sessions ----

export type Session = {
	id: string, a: number, b: number, state: string, reason: string?,
	startedAt: number, touchedAt: number, rev: number,
	offers: { [number]: { string } }, approved: { [number]: boolean }, countdownEnd: number,
}

local function other(s: Session, userId: number): number
	return if userId == s.a then s.b else s.a
end

function SocialLogic.partnerOf(s: Session, userId: number): number
	return other(s, userId)
end

function SocialLogic.isLive(s: Session): boolean
	return s.state == "invited" or s.state == "open" or s.state == "countdown"
end

function SocialLogic.invite(id: string, from: Types.Profile, to: Types.Profile, fromId: number, toId: number, now: number): (Session?, string?)
	if fromId == toId then
		return nil, "self"
	end
	if not from.social.tradeOptIn or not to.social.tradeOptIn then
		return nil, "not_opted_in"
	end
	local s: Session = {
		id = id, a = fromId, b = toId, state = "invited", startedAt = now, touchedAt = now, rev = 0,
		offers = { [fromId] = {}, [toId] = {} }, approved = { [fromId] = false, [toId] = false }, countdownEnd = 0,
	}
	return s, nil
end

local function close(s: Session, reason: string): Result
	s.state = "closed"
	s.reason = reason
	return { ok = true, closed = reason }
end

function SocialLogic.accept(s: Session, userId: number, now: number): Result
	if s.state ~= "invited" or userId ~= s.b then
		return fail("not_invited")
	end
	if now - s.startedAt > S.InviteSeconds then
		return close(s, "expired")
	end
	s.state = "open"
	s.touchedAt = now
	return { ok = true }
end

function SocialLogic.decline(s: Session, userId: number): Result
	if s.state ~= "invited" or userId ~= s.b then
		return fail("not_invited")
	end
	return close(s, "declined")
end

function SocialLogic.cancel(s: Session, userId: number, reason: string?): Result
	if not SocialLogic.isLive(s) or (userId ~= s.a and userId ~= s.b) then
		return fail("not_live")
	end
	return close(s, reason or "cancelled")
end

local function changed(s: Session, now: number)
	s.rev += 1
	s.approved[s.a], s.approved[s.b] = false, false
	s.countdownEnd = 0
	s.state = "open" -- any change drops the countdown
	s.touchedAt = now
end

-- An invitation or the other player's offer does not put this player's creatures at risk.
function SocialLogic.hasTradeOffer(s: Session, userId: number, profile: Types.Profile): boolean
	for _, id in s.offers[userId] do
		if findItem(profile, id) then
			return true
		end
	end
	return false
end

-- Validates one side's offered ids against the owner's profile. Returns the reason or nil.
function SocialLogic.offerProblem(profile: Types.Profile, ids: { string }): string?
	if #ids > S.MaxOffer then
		return "too_many"
	end
	local seen: { [string]: boolean } = {}
	for _, id in ids do
		if seen[id] then
			return "duplicate"
		end
		seen[id] = true
		local item = findItem(profile, id)
		if not item then
			return "unknown_item"
		end
		local why = SocialMath.blockReason(profile, item)
		if why then
			return why
		end
	end
	return nil
end

-- Replaces one side's offer. Every change resets both approvals and the countdown.
function SocialLogic.setOffer(s: Session, userId: number, profile: Types.Profile, ids: any, now: number): Result
	if (s.state ~= "open" and s.state ~= "countdown") or (userId ~= s.a and userId ~= s.b) then
		return fail("not_open")
	end
	if type(ids) ~= "table" then
		return fail("bad_offer")
	end
	local clean: { string } = {}
	for _, id in ids do
		if type(id) ~= "string" or #id > 64 then
			return fail("bad_offer")
		end
		table.insert(clean, id)
	end
	local why = SocialLogic.offerProblem(profile, clean)
	if why then
		return fail(why)
	end
	s.offers[userId] = clean
	changed(s, now)
	return { ok = true, rev = s.rev }
end

-- An approval names the revision the player saw: if the offers changed since, it is refused.
function SocialLogic.approve(s: Session, userId: number, rev: any, now: number): Result
	if s.state ~= "open" or (userId ~= s.a and userId ~= s.b) then
		return fail("not_open")
	end
	if rev ~= s.rev then
		return fail("changed")
	end
	if #s.offers[s.a] == 0 and #s.offers[s.b] == 0 then
		return fail("empty")
	end
	s.approved[userId] = true
	s.touchedAt = now
	if s.approved[s.a] and s.approved[s.b] then
		s.state = "countdown"
		s.countdownEnd = now + S.TradeCountdownSeconds
	end
	return { ok = true, countdown = s.state == "countdown" }
end

function SocialLogic.unapprove(s: Session, userId: number, now: number): Result
	if (s.state ~= "open" and s.state ~= "countdown") or (userId ~= s.a and userId ~= s.b) then
		return fail("not_open")
	end
	s.approved[userId] = false
	s.countdownEnd = 0
	s.state = "open"
	s.touchedAt = now
	return { ok = true }
end

-- "ready" once the countdown has run out; invitations and idle trades close themselves.
function SocialLogic.tick(s: Session, now: number): string?
	if s.state == "invited" and now - s.startedAt > S.InviteSeconds then
		close(s, "expired")
		return "expired"
	end
	if (s.state == "open" or s.state == "countdown") and now - s.touchedAt > S.TradeIdleSeconds then
		close(s, "idle")
		return "idle"
	end
	if s.state == "countdown" and now >= s.countdownEnd then
		return "ready"
	end
	return nil
end

-- Re-checks both offers at the moment of commit (ownership, blocks, room). Changes nothing.
function SocialLogic.validate(s: Session, pa: Types.Profile, pb: Types.Profile): Result
	local ida, idb = s.offers[s.a], s.offers[s.b]
	local why = SocialLogic.offerProblem(pa, ida)
	if why then
		return { ok = false, reason = why, side = s.a }
	end
	why = SocialLogic.offerProblem(pb, idb)
	if why then
		return { ok = false, reason = why, side = s.b }
	end
	if not hasRoomFor(pa, #ida, #idb) then
		return { ok = false, reason = "no_room", side = s.a }
	end
	if not hasRoomFor(pb, #idb, #ida) then
		return { ok = false, reason = "no_room", side = s.b }
	end
	return { ok = true }
end

-- ---- durable transfers ----

export type Spec = { txn: string, partner: number, kind: string, give: { string }, get: { Types.InventoryItem }, deliver: string, note: string, fromName: string }

local function trim(list: { any }, max: number)
	while #list > max do
		table.remove(list, 1)
	end
end

-- Step 1, once per owner: validates, reserves the given items and writes the recovery record.
function SocialLogic.prepare(profile: Types.Profile, spec: Spec, now: number): Result
	if type(spec.txn) ~= "string" or spec.txn == "" then
		return fail("bad_txn")
	end
	if profile.trades.done[spec.txn] ~= nil or profile.transfers[spec.txn] ~= nil then
		return fail("repeat")
	end
	local why = SocialLogic.offerProblem(profile, spec.give)
	if why then
		return fail(why)
	end
	if spec.deliver == "mailbox" then
		if #profile.mailbox + #spec.get > S.MailboxMax then
			return fail("mailbox_full")
		end
	elseif not hasRoomFor(profile, #spec.give, #spec.get) then
		return fail("no_room")
	end
	for _, id in spec.give do
		local item = findItem(profile, id)
		if item then
			item.reserved = spec.txn
		end
	end
	profile.transfers[spec.txn] = {
		txn = spec.txn, partner = spec.partner, kind = spec.kind, give = table.clone(spec.give), get = Util.deepCopy(spec.get),
		deliver = spec.deliver, note = spec.note, fromName = spec.fromName, state = "prepared", at = now,
	}
	return { ok = true }
end

-- Step 2, on one owner: makes the commit durable (once saved, both sides must finish).
function SocialLogic.decide(profile: Types.Profile, txn: string, now: number): Result
	local t = profile.transfers[txn]
	if not t then
		return fail("unknown")
	end
	if t.state == "decided" then
		return { ok = true }
	end
	if now - t.at > S.TransferTimeoutSeconds then
		return fail("too_late") -- a partner may already have rolled back
	end
	t.state = "decided"
	return { ok = true }
end

-- Undoes a prepared transfer: the items are free again. A decided transfer is never rolled back.
function SocialLogic.rollback(profile: Types.Profile, txn: string): Result
	local t = profile.transfers[txn]
	if not t then
		return fail("unknown")
	end
	if t.state == "decided" then
		return fail("decided")
	end
	for _, id in t.give do
		local item = findItem(profile, id)
		if item and item.reserved == txn then
			item.reserved = nil
		end
	end
	profile.transfers[txn] = nil
	return { ok = true }
end

local function received(item: Types.InventoryItem): Types.InventoryItem
	local copy = Util.deepCopy(item)
	copy.placed, copy.favorite, copy.reserved, copy.locked = nil, nil, nil, nil
	return copy
end

-- Step 3, once per owner (a repeat is a no-op): the given items leave, the received ones arrive.
function SocialLogic.apply(profile: Types.Profile, txn: string, ctx: Ctx): Result
	if profile.trades.done[txn] ~= nil then
		return { ok = true, already = true }
	end
	local t = profile.transfers[txn]
	if not t then
		return fail("unknown")
	end
	return transact(profile, function()
		for _, id in t.give do
			local _, i = findItem(profile, id)
			if i then
				table.remove(profile.inventory, i)
			end
			for k, v in profile.placements do
				if v == id then
					profile.placements[k] = nil
				end
			end
		end
		local names = {}
		for _, it in t.get do
			local item = received(it)
			table.insert(names, item.creature)
			if t.deliver == "mailbox" then
				table.insert(profile.mailbox, { id = ctx.newId(), from = t.partner, fromName = t.fromName, item = item, note = t.note, at = ctx.now })
			else
				table.insert(profile.inventory, item)
				ProgressionLogic.discover(profile, item, ctx.now)
			end
		end
		if ctx.fault then
			ctx.fault()
		end
		profile.trades.done[txn] = ctx.now
		profile.transfers[txn] = nil
		if t.kind == "trade" then
			profile.records.trades += 1
		elseif #t.give > 0 then
			profile.records.gifts += 1
		end
		table.insert(profile.trades.log, { txn = txn, kind = t.kind, partner = t.partner, gave = #t.give, got = names, at = ctx.now })
		trim(profile.trades.log, S.TradeLogMax)
		-- Applied ids are the proof a partner with a still-prepared record relies on, so they are never
		-- evicted by count, only after DoneKeepSeconds (and a record older than that never rolls back).
		for k, at in profile.trades.done do
			if ctx.now - at > S.DoneKeepSeconds then
				profile.trades.done[k] = nil
			end
		end
		return { ok = true, got = #t.get, gave = #t.give }
	end)
end

-- What the partner's profile says about a transfer: "applied" | "decided" | "prepared" | "gone" | "unknown".
function SocialLogic.stateIn(partner: Types.Profile?, txn: string): string
	if partner == nil then
		return "unknown"
	end
	if partner.trades.done[txn] ~= nil then
		return "applied"
	end
	local t = partner.transfers[txn]
	if t then
		return t.state
	end
	return "gone"
end

-- The partner's state for reconcile, from what is trustworthy: a loaded, writable profile in memory,
-- else the stored profile read without a lock. A failed-load or lost-ownership session holds a
-- temporary DEFAULT profile that proves nothing, so it is never consulted; an unreadable store waits.
-- `peeked` is the stored profile, nil when none exists, or false when the read failed.
function SocialLogic.lookupState(online: Types.Profile?, onlineReadOnly: boolean, peeked: any, txn: string): string
	if online ~= nil and not onlineReadOnly then
		return SocialLogic.stateIn(online, txn)
	end
	if peeked == false then
		return "unknown"
	end
	if peeked == nil then
		return "gone"
	end
	return SocialLogic.stateIn(peeked, txn)
end

-- Decides what to do with an unfinished record: "apply" (the commit is durable somewhere),
-- "rollback" (nobody committed and the record is old enough that nobody will) or "wait".
function SocialLogic.reconcileAction(profile: Types.Profile, txn: string, partnerState: string, now: number): string
	local t = profile.transfers[txn]
	if not t then
		return "none"
	end
	if t.state == "decided" or partnerState == "decided" or partnerState == "applied" then
		return "apply"
	end
	if partnerState == "unknown" then
		return "wait"
	end
	if now - t.at > S.DoneKeepSeconds then
		return "wait" -- the partner's proof may have expired: never guess a rollback
	end
	if now - t.at > S.TransferTimeoutSeconds then
		return "rollback"
	end
	return "wait"
end

-- Walks every unfinished record of a profile (used on join and periodically). `lookup(partnerId, txn)`
-- returns the partner's state. Returns what was done per txn.
function SocialLogic.reconcile(profile: Types.Profile, lookup: (number, string) -> string, ctx: Ctx): { [string]: string }
	local out = {}
	local txns = {}
	for txn in profile.transfers do
		table.insert(txns, txn)
	end
	for _, txn in txns do
		local t = profile.transfers[txn]
		local action = SocialLogic.reconcileAction(profile, txn, lookup(t.partner, txn), ctx.now)
		if action == "apply" then
			local r = SocialLogic.apply(profile, txn, ctx)
			out[txn] = if r.ok then "applied" else "failed"
		elseif action == "rollback" then
			SocialLogic.rollback(profile, txn)
			out[txn] = "rolledback"
		else
			out[txn] = "waiting"
		end
	end
	return out
end

-- ---- mailbox ----

-- Claims one entry. The entry is removed in the same step that adds the item, so two claims of the
-- same id (a double click, two requests in one frame) give the item once.
function SocialLogic.claim(profile: Types.Profile, entryId: any, ctx: Ctx): Result
	if type(entryId) ~= "string" then
		return fail("unknown_mail")
	end
	local index: number? = nil
	for i, m in profile.mailbox do
		if m.id == entryId then
			index = i
		end
	end
	if not index then
		return fail("unknown_mail")
	end
	if #profile.inventory >= SocialLogic.capacity(profile) then
		return fail("storage_full")
	end
	return transact(profile, function()
		local entry = table.remove(profile.mailbox, index :: number)
		local item = received(entry.item)
		table.insert(profile.inventory, item)
		ProgressionLogic.discover(profile, item, ctx.now)
		if ctx.fault then
			ctx.fault()
		end
		return { ok = true, item = item }
	end)
end

return SocialLogic
