--!strict
-- Small dependency-free helpers.

local Util = {}

local ran: { [string]: boolean } = {}

-- Returns true only the first time `key` is seen in this Lua VM (per server / per client).
function Util.runOnce(key: string): boolean
	if ran[key] then
		return false
	end
	ran[key] = true
	return true
end

function Util.clamp(x: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, x))
end

function Util.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Util.isFiniteNumber(x: any): boolean
	return type(x) == "number" and x == x and x > -math.huge and x < math.huge
end

function Util.deepCopy<T>(t: T): T
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t :: any) do
		out[k] = Util.deepCopy(v)
	end
	return out :: any
end

-- Puts `target` back to the contents of `backup` (a deepCopy taken earlier) in place, so every
-- reference to the profile or its sub-tables stays valid. Used to roll a failed commit back.
function Util.restoreInto(target: any, backup: any)
	for k in pairs(target) do
		if backup[k] == nil then
			target[k] = nil
		end
	end
	for k, v in pairs(backup) do
		if type(v) == "table" and type(target[k]) == "table" then
			Util.restoreInto(target[k], v)
		else
			target[k] = Util.deepCopy(v)
		end
	end
end

export type RateLimiter = {
	allow: (self: RateLimiter, key: any, now: number) -> boolean,
	forget: (self: RateLimiter, key: any) -> (),
}

-- Fixed-window limiter: at most `count` calls per `window` seconds per key.
local RateLimiter = {}
RateLimiter.__index = RateLimiter

function Util.newRateLimiter(count: number, window: number): RateLimiter
	local self = setmetatable({ count = count, window = window, buckets = {} }, RateLimiter)
	return self :: any
end

function RateLimiter:allow(key: any, now: number): boolean
	local b = self.buckets[key]
	if not b or now - b.start >= self.window then
		self.buckets[key] = { start = now, n = 1 }
		return true
	end
	if b.n >= self.count then
		return false
	end
	b.n += 1
	return true
end

function RateLimiter:forget(key: any)
	self.buckets[key] = nil
end

return Util
