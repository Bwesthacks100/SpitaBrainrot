--!strict
-- The Dimensional Rift zone glitches locally (Config.ZoneGlitch): the skins' and floor's layers scroll, the slices
-- jitter and some blink, the panels' colour-split ghosts shift. No physics or server writes; reduced motion holds
-- everything still at its base place. tryFlash is the zone's shared flash limiter (ZoneEffects' bursts use it too).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))

local G = Config.ZoneGlitch
local GlitchMotion = {}
-- Times (os.clock) of the sudden bright changes granted in the last second, and a longer log for the spec. A caller
-- passing a reserve leaves that many of the FlashCap slots free for others (the slices leave BurstReserve to bursts).
local recent: { number } = {}
local log: { number } = {}
function GlitchMotion.tryFlash(reserve: number?): boolean
	local now = os.clock()
	while recent[1] and now - recent[1] >= 1 do table.remove(recent, 1) end
	if #recent >= G.FlashCap - (reserve or 0) then return false end
	table.insert(recent, now)
	table.insert(log, now)
	if #log > 200 then table.remove(log, 1) end
	return true
end
function GlitchMotion.flashLog(): { number }
	return table.clone(log)
end
-- True while the zone is animating for this player (near it, reduced motion off); ZoneEffects reads it.
GlitchMotion.active = false
local started = false
function GlitchMotion.start()
	if started then return end
	started = true
	local zones = workspace:WaitForChild("Alley"):WaitForChild("Zones")
	local zone
	for _, z in zones:GetChildren() do
		if z:GetAttribute("Theme") == G.Theme then zone = z end
	end
	if not zone then return end
	local dressing = Config.ZoneDressing[G.Theme]
	local visuals = zone:WaitForChild("ImportedStaticVisuals", 10)
	local skins = visuals and visuals:WaitForChild("GlitchSkins", 10)
	local sliceFolder = visuals and visuals:WaitForChild("GlitchSlices", 10)
	local panelFolder = visuals and visuals:WaitForChild("GlitchPanels", 10)
	if not (skins and sliceFolder and panelFolder) then
		warn("GlitchMotion: missing glitch visuals")
		return
	end
	local lo, hi = zone:GetAttribute("LocalLo"), zone:GetAttribute("LocalHi")
	local zMid, span = Config.World.SafeLineZ - (lo + hi) / 2, hi - lo
	local centre = Vector3.new(0, 1, zMid)
	local rng = Random.new(G.Seed)
	-- Every scrolling layer with its speed; the walls' layers run in opposite directions on the two sides.
	local layers = {}
	for _, part in skins:GetChildren() do
		for _, t in part:GetChildren() do
			if t:IsA("Texture") then
				local speed = if part.Name == "GlitchFloor" then G.FloorScroll elseif t.Name == "Streaks" then -G.StreakScroll else G.PixelScroll
				if part:IsA("BasePart") and part.Position.X < 0 then speed = -speed end
				table.insert(layers, { texture = t, speed = speed, base = t.OffsetStudsU })
			end
		end
	end
	-- Slices: base frame, the bounds a jitter may reach, and when each next changes.
	local inner = Config.World.AlleyWidth / 2 - dressing.SkinDepth
	-- Slices stay 0.05 inside the zone's ends, like the server placed them.
	local zHi, zLo = zMid + span / 2 - 0.05, zMid - span / 2 + 0.05
	local slices = {}
	for _, kind in { { prefix = "WallSlice", count = dressing.WallSlices }, { prefix = "FloorSlice", count = dressing.FloorSlices } } do
		for i = 1, kind.count do
			local p = sliceFolder:WaitForChild(kind.prefix .. i, 10) :: BasePart?
			if p then
				table.insert(slices, { part = p, base = p.Position, floor = kind.prefix == "FloorSlice", index = i, transparency = p.Transparency, shown = false, hidden = false, nextAt = 0 })
			end
		end
	end
	local panels = {}
	for i = 1, dressing.PanelCount do
		local set = panelFolder:WaitForChild("GlitchPanel" .. i, 10)
		local panel = set and set:WaitForChild("Panel", 10) :: BasePart?
		if set and panel then
			local ghosts = {}
			for g = 1, #dressing.GhostColors do
				local ghost = set:WaitForChild("Ghost" .. g, 10) :: BasePart?
				if ghost then table.insert(ghosts, { part = ghost, base = ghost.Position, home = panel.Position + (ghost.Position - panel.Position) * Vector3.new(0, 0, 1) }) end
			end
			-- Textures draw even on an invisible part, so showing and hiding a set covers every part and its textures.
			local looks = {}
			for _, item in set:GetDescendants() do
				if item:IsA("BasePart") or item:IsA("Texture") then table.insert(looks, { item = item, transparency = item.Transparency }) end
			end
			table.insert(panels, { panel = panel, ghosts = ghosts, looks = looks, shown = false, nextAt = 0 })
		end
	end
	-- A new place for a slice inside its bounds: a wall slice along the alley, up and down and nearer or farther
	-- from the skin within SliceGap; a floor slice across the walkway. Always the whole slice inside the zone.
	local function jitter(s)
		local p, b = s.part, s.base
		local half = p.Size / 2
		if s.floor then
			local x = math.clamp(b.X + rng:NextNumber(-G.FloorJitter, G.FloorJitter), -inner + half.X, inner - half.X)
			local z = math.clamp(b.Z + rng:NextNumber(-G.FloorJitterAlong, G.FloorJitterAlong), zLo + half.Z, zHi - half.Z)
			p.Position = Vector3.new(x, b.Y, z)
		else
			local side = math.sign(b.X)
			local gap = rng:NextNumber(dressing.SliceGap[1], dressing.SliceGap[2])
			local y = math.clamp(b.Y + rng:NextNumber(-G.JitterUp, G.JitterUp), dressing.SliceBottom + half.Y, dressing.SliceTop - half.Y)
			local z = math.clamp(b.Z + rng:NextNumber(-G.JitterAlong, G.JitterAlong), zLo + half.Z, zHi - half.Z)
			p.Position = Vector3.new(side * (inner - gap - half.X), y, z)
		end
	end
	local state, pending, clock = "", 0, 0
	-- Graphics sets how many slices and panels show; reduced motion (or distance) puts every shown one back at its base.
	local function apply(moving: boolean)
		local g = ClientState.graphics
		for _, s in slices do
			local shown = s.index <= ((if s.floor then G.FloorSliceShown[g] else G.SliceShown[g]) or 0)
			s.shown, s.hidden, s.nextAt = shown, false, clock + rng:NextNumber(0, G.SliceEvery[2])
			s.part.Transparency = if shown then s.transparency else 1
			if not moving then s.part.Position = s.base end
		end
		for i, c in panels do
			c.shown = i <= (G.PanelShown[g] or 0)
			for _, l in c.looks do l.item.Transparency = if c.shown then l.transparency else 1 end
			for _, gh in c.ghosts do
				if not moving then gh.part.Position = gh.base end
			end
		end
		if not moving then
			for _, l in layers do l.texture.OffsetStudsU = l.base end
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local moving = root ~= nil and not ClientState.reducedMotion and (root.Position - centre).Magnitude <= G.Distance
		GlitchMotion.active = moving
		local key = tostring(ClientState.graphics) .. tostring(moving)
		if key ~= state then
			state = key
			apply(moving)
		end
		if not moving then
			pending = 0
			return
		end
		pending += math.min(dt, 0.1)
		if pending < 1 / G.UpdateHz then return end
		local step = pending
		pending = 0
		clock += step
		for _, l in layers do
			local tile = math.max(l.texture.StudsPerTileU, 0.1)
			l.texture.OffsetStudsU = (l.texture.OffsetStudsU + l.speed * step) % tile
		end
		for _, s in slices do
			if s.shown and clock >= s.nextAt then
				if s.hidden then
					-- Coming back is a sudden bright change: only when the flash limiter allows, else try again soon.
					if GlitchMotion.tryFlash(G.BurstReserve) then
						jitter(s)
						s.part.Transparency, s.hidden = s.transparency, false
						s.nextAt = clock + rng:NextNumber(G.SliceEvery[1], G.SliceEvery[2])
					else
						s.nextAt = clock + G.BlinkRetry
					end
				elseif rng:NextNumber() < G.BlinkShare then
					s.part.Transparency, s.hidden = 1, true
					s.nextAt = clock + rng:NextNumber(G.BlinkOff[1], G.BlinkOff[2])
				else
					jitter(s)
					s.nextAt = clock + rng:NextNumber(G.SliceEvery[1], G.SliceEvery[2])
				end
			end
		end
		local split = dressing.PanelSplit
		for _, c in panels do
			if c.shown and clock >= c.nextAt then
				c.nextAt = clock + rng:NextNumber(G.GhostEvery[1], G.GhostEvery[2])
				-- Each ghost lands within PanelSplit of the panel, on its own side of it.
				for g, gh in c.ghosts do
					local dir = if g == 1 then -1 else 1
					gh.part.Position = gh.home + Vector3.new(dir * rng:NextNumber(G.GhostShift[1], G.GhostShift[2]) * split, rng:NextNumber(-split, split), 0)
				end
			end
		end
	end)
end
return GlitchMotion
