--!strict
-- Pure social numbers and rules shared by the server and the interface: profile defaults, what may
-- be traded, item details, leaderboard scores and ranking, achievements, friends luck and alert
-- levels. tests/node/socialmirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local EconomyMath = require(Shared:WaitForChild("EconomyMath"))
local Types = require(Shared:WaitForChild("Types"))
local Util = require(Shared:WaitForChild("Util"))

local S = Config.Social
local SocialMath = {}

export type Entry = { userId: number, name: string, score: number }

function SocialMath.defaultRecords(): Types.Records
	return {
		lifetimeMoney = 0, escapes = 0, captures = 0, winStreak = 0, bestStreak = 0, longestSpit = 0,
		trades = 0, gifts = 0, visitsMade = 0, visitsReceived = 0,
	}
end

-- The profile fields version 5 adds.
function SocialMath.defaults(): { [string]: any }
	return {
		records = SocialMath.defaultRecords(), achievements = {}, mailbox = {}, transfers = {},
		trades = { done = {}, log = {} }, social = { tradeOptIn = false, visitsOpen = true },
	}
end

-- Fills and repairs the social fields of a loaded profile without dropping anything valid.
function SocialMath.clean(raw: any)
	local d = SocialMath.defaults()
	if type(raw.records) ~= "table" then
		raw.records = d.records
	end
	for k, v in d.records do
		if not Util.isFiniteNumber(raw.records[k]) then
			raw.records[k] = v
		end
	end
	for _, k in { "achievements", "mailbox", "transfers" } do
		if type(raw[k]) ~= "table" then
			raw[k] = d[k]
		end
	end
	if type(raw.trades) ~= "table" then
		raw.trades = d.trades
	end
	if type(raw.trades.done) ~= "table" then
		raw.trades.done = {}
	end
	if type(raw.trades.log) ~= "table" then
		raw.trades.log = {}
	end
	if type(raw.social) ~= "table" then
		raw.social = d.social
	end
	if type(raw.social.tradeOptIn) ~= "boolean" then
		raw.social.tradeOptIn = false
	end
	if type(raw.social.visitsOpen) ~= "boolean" then
		raw.social.visitsOpen = true
	end
end

local function isPlaced(profile: Types.Profile, id: string): boolean
	for _, v in profile.placements do
		if v == id then
			return true
		end
	end
	return false
end

-- Why an owned item cannot be traded or gifted, or nil. Order: the strongest reason first.
function SocialMath.blockReason(profile: Types.Profile, item: Types.InventoryItem): string?
	if item.reserved ~= nil then
		return "reserved"
	end
	if item.favorite then
		return "favorite"
	end
	if item.locked or item.exclusive then
		return "locked"
	end
	if item.placed or isPlaced(profile, item.id) then
		return "placed"
	end
	return nil
end

-- Item details shown to both sides of a trade and in the mailbox.
function SocialMath.itemView(item: Types.InventoryItem): { [string]: any }
	return {
		id = item.id, creature = item.creature, rarity = item.rarity, mutation = item.mutation or "Normal",
		income = EconomyMath.itemIncome(item.rarity, item.mutation), sale = EconomyMath.sellPrice(item.rarity, item.mutation),
	}
end

function SocialMath.rarityIndex(name: string): number
	for i, r in Config.Rarity do
		if r.Name == name then
			return i
		end
	end
	return 0
end

-- "global" | "server" | nil: how far a find of this rarity is announced.
function SocialMath.alertLevel(rarity: string): string?
	local i = SocialMath.rarityIndex(rarity)
	if i == 0 then
		return nil
	end
	if i >= SocialMath.rarityIndex(S.AlertGlobalRarity) then
		return "global"
	end
	if i >= SocialMath.rarityIndex(S.AlertServerRarity) then
		return "server"
	end
	return nil
end

function SocialMath.friendsLuck(friends: number): number
	if not Util.isFiniteNumber(friends) or friends <= 0 then
		return 0
	end
	return math.min(S.FriendsLuckCap, S.FriendsLuckPerFriend * math.floor(friends))
end

-- Every figure a board or an achievement reads, from one profile and its current income per second.
function SocialMath.stats(profile: Types.Profile, income: number): { [string]: number }
	local found = 0
	for _ in profile.discovered do
		found += 1
	end
	local r = profile.records
	return {
		power = profile.power, speed = profile.speedLevel, longestSpit = r.longestSpit, lifetimeMoney = r.lifetimeMoney, income = income,
		rebirths = profile.progression.totalRebirths, discoveries = found, escapes = r.escapes, bestStreak = r.bestStreak,
		runs = r.escapes + r.captures, tradeActions = r.trades + r.gifts, trades = r.trades, gifts = r.gifts, visitsMade = r.visitsMade, visitsReceived = r.visitsReceived,
	}
end

-- Leaderboard scores are whole, non-negative and inside the store's range.
function SocialMath.boardScore(value: any): number
	if not Util.isFiniteNumber(value) or value <= 0 then
		return 0
	end
	return math.min(S.BoardScoreMax, math.floor(value))
end

-- Best first; equal scores are ordered by user id so the list is stable.
function SocialMath.rank(entries: { Entry }, n: number): { Entry }
	local list = table.clone(entries)
	table.sort(list, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.userId < b.userId
	end)
	local out = {}
	for i = 1, math.min(n, #list) do
		out[i] = list[i]
	end
	return out
end

-- Stored (all-time best) entries and live scores of the players here; the larger score wins per player.
function SocialMath.merge(stored: { Entry }, live: { Entry }, n: number): { Entry }
	local by: { [number]: Entry } = {}
	for _, list in { stored, live } do
		for _, e in list do
			local cur = by[e.userId]
			if not cur or e.score > cur.score then
				by[e.userId] = { userId = e.userId, name = e.name, score = e.score }
			end
		end
	end
	local all = {}
	for _, e in by do
		table.insert(all, e)
	end
	return SocialMath.rank(all, n)
end

function SocialMath.boardById(id: any): any?
	for _, b in S.Boards do
		if b.Id == id then
			return b
		end
	end
	return nil
end

-- Achievements: progress, and the titles unlocked by the ones earned.
function SocialMath.achievementList(profile: Types.Profile, stats: { [string]: number }): { any }
	local out = {}
	for _, a in Config.Achievements do
		table.insert(out, {
			id = a.Id, name = a.Name, goal = a.Goal, reward = a.Reward, title = a.Title, stat = a.Stat,
			progress = math.min(a.Goal, stats[a.Stat] or 0), done = profile.achievements[a.Id] ~= nil,
		})
	end
	return out
end

function SocialMath.achievementTitles(achievements: { [string]: number }): { string }
	local out = {}
	for _, a in Config.Achievements do
		if a.Title and achievements[a.Id] ~= nil then
			table.insert(out, a.Title)
		end
	end
	return out
end

return SocialMath
