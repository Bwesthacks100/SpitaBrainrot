--!strict
-- Pure layout maths for the interface. Everything is computed in "design pixels": the UI canvas is
-- (viewport / scale) design pixels wide and a UIScale of `scale` maps it back onto the screen.
-- One function (`rects`) decides where every always-visible element sits so the HUD, the tests and
-- the device matrix all agree. tests/node/uimirror.js mirrors this file.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local UiLayout = {}

export type Class = "phone" | "tablet" | "desktop" | "console"
export type Rect = { x: number, y: number, w: number, h: number }
export type Rail = { size: number, perColumn: number, columns: number, width: number, height: number }
export type Layout = {
	class: Class,
	scale: number,
	designW: number,
	designH: number,
	margin: number,
	button: number, -- rail button side (design px)
	touchTargets: boolean,
	statsTop: boolean, -- true: compact strip at the top (touch); false: panel at the bottom-left
	stats: Rect,
	banner: Rect,
	left: Rect,
	right: Rect,
	leftRail: Rail,
	rightRail: Rail,
	reserved: { [string]: Rect }, -- areas the HUD must leave to Roblox / other HUD parts
}

local U = Config.Ui

function UiLayout.classify(w: number, h: number, touch: boolean, console: boolean): Class
	if console then
		return "console"
	end
	if touch then
		return if math.min(w, h) < U.PhoneShortSide then "phone" else "tablet"
	end
	return "desktop"
end

function UiLayout.scale(w: number, h: number, class: Class): number
	local s = math.min(w / U.DesignWidth, h / U.DesignHeight)
	if class == "phone" then
		s *= U.PhoneBoost
	end
	return math.clamp(s, U.ScaleMin, U.ScaleMax)
end

function UiLayout.margin(class: Class): number
	if class == "console" then
		return U.MarginConsole
	elseif class == "phone" or class == "tablet" then
		return U.MarginTouch
	end
	return U.MarginDesktop
end

-- Side of a rail button in design pixels: never below the touch minimum once scaled.
function UiLayout.button(scale: number): number
	return math.max(U.RailButton, math.ceil(U.TouchMinPixels / scale))
end

-- How `count` buttons of `size` fit a column `avail` design pixels tall; extra buttons start a column.
function UiLayout.rail(count: number, avail: number, size: number): Rail
	local gap = U.RailGap
	local perColumn = math.max(1, math.floor((avail + gap) / (size + gap)))
	local columns = if count <= 0 then 0 else math.ceil(count / perColumn)
	local rows = math.min(count, perColumn)
	return {
		size = size, perColumn = perColumn, columns = columns,
		width = if columns > 0 then columns * size + (columns - 1) * gap else 0,
		height = if rows > 0 then rows * size + (rows - 1) * gap else 0,
	}
end

-- Height of a menu header in design pixels: the close button (a touch target) plus its margins, never
-- below HeaderMinHeight. Content below the header starts here so nothing shares the close button's area.
function UiLayout.headerHeight(scale: number): number
	return math.max(U.HeaderMinHeight, UiLayout.button(scale) + 12)
end

-- A centred menu panel: at most the configured size, never closer than `margin` to an edge.
function UiLayout.panel(designW: number, designH: number, margin: number): Rect
	local w = math.min(U.PanelMaxWidth, designW - 2 * margin)
	local h = math.min(U.PanelMaxHeight, designH - 2 * margin)
	return { x = (designW - w) / 2, y = (designH - h) / 2, w = w, h = h }
end

function UiLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

function UiLayout.inside(a: Rect, w: number, h: number): boolean
	return a.x >= 0 and a.y >= 0 and a.x + a.w <= w + 1e-6 and a.y + a.h <= h + 1e-6
end

-- Every always-visible element. `leftCount`/`rightCount` are the menu buttons currently available.
function UiLayout.rects(w: number, h: number, touch: boolean, console: boolean, leftCount: number, rightCount: number): Layout
	local class = UiLayout.classify(w, h, touch, console)
	local scale = UiLayout.scale(w, h, class)
	local dw, dh = w / scale, h / scale
	local m = UiLayout.margin(class)
	local size = UiLayout.button(scale)
	local keyboard = class == "desktop" or class == "console"
	local statsTop = class == "phone" or class == "tablet"

	local stats: Rect
	if statsTop then
		stats = { x = m, y = m, w = math.min(U.StatsWidth * 2, dw - 2 * m), h = U.StatsCompactHeight }
	else
		stats = { x = m, y = dh - m - U.StatsHeight, w = U.StatsWidth, h = U.StatsHeight }
	end

	local reserved: { [string]: Rect } = {
		bottom = { x = (dw - U.CenterReserve) / 2, y = dh - U.BottomReserve - m, w = U.CenterReserve, h = U.BottomReserve + m },
	}
	local leftTop, rightTop = m, m
	if statsTop then
		leftTop = m + U.StatsCompactHeight + U.RailGap
		rightTop = leftTop
	end
	if class == "desktop" then
		leftTop = m + U.ChatReserveTop
		rightTop = m + U.LeaderboardReserve
		reserved.chat = { x = 0, y = 0, w = 0.4 * dw, h = leftTop - U.RailGap }
		reserved.players = { x = dw - 0.2 * dw, y = 0, w = 0.2 * dw, h = rightTop - U.RailGap }
	end
	local bottomEdge = dh - m - U.BottomReserve
	local leftRail = UiLayout.rail(leftCount, bottomEdge - leftTop, size)
	local rightRail = UiLayout.rail(rightCount, bottomEdge - rightTop, size)
	local left: Rect = { x = m, y = leftTop, w = leftRail.width, h = leftRail.height }
	local right: Rect = { x = dw - m - rightRail.width, y = rightTop, w = rightRail.width, h = rightRail.height }

	-- The banner sits between the rails; on keyboard devices it also stays clear of chat and the player list.
	local gap = U.RailGap
	local lo, hi = m + leftRail.width + gap, dw - m - rightRail.width - gap
	if class == "desktop" then
		lo, hi = math.max(lo, reserved.chat.x + reserved.chat.w + gap), math.min(hi, reserved.players.x - gap)
	end
	local bw = math.max(0, math.min(U.BannerMaxWidth, hi - lo))
	local bx = math.clamp((dw - bw) / 2, lo, math.max(lo, hi - bw))
	local banner: Rect = { x = bx, y = if statsTop then m + U.StatsCompactHeight + gap else m, w = bw, h = U.BannerHeight }
	return {
		class = class, scale = scale, designW = dw, designH = dh, margin = m, button = size,
		touchTargets = not keyboard or class == "console", statsTop = statsTop,
		stats = stats, banner = banner, left = left, right = right, leftRail = leftRail, rightRail = rightRail, reserved = reserved,
	}
end

return UiLayout
