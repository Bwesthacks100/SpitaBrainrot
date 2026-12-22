--!strict
-- A spit blows a hole in the Crystal Caves tunnel roof (Config.TunnelBreach). The server finds where the spit's
-- computed arc first enters a roof piece, hides the pieces near that point when the spit gets there, tells every
-- client to play the burst, and shows the pieces again after HealSeconds. Purely visual: the shot is decided and
-- sent before this runs, and nothing here touches players, the chase or any shot value. Hiding only changes
-- Transparency, so it replicates to everyone (late joiners included) without runtime CSG.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local LaunchMath = require(Shared:WaitForChild("LaunchMath"))

local B = Config.TunnelBreach
local TunnelBreach = {}

export type Hole = { parts: { BasePart }, at: Vector3, healed: boolean }

local pieces: { BasePart }? = nil
local boundsLo, boundsHi = Vector3.zero, Vector3.zero
local holes: { Hole } = {}
local hiddenBy: { [BasePart]: number } = {}
local original: { [BasePart]: number } = {}

-- World-axis half extents of a part's box.
local function reach(p: BasePart): Vector3
	local r, h = p.CFrame, p.Size / 2
	return Vector3.new(
		math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z,
		math.abs(r.XVector.Y) * h.X + math.abs(r.YVector.Y) * h.Y + math.abs(r.ZVector.Y) * h.Z,
		math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
	)
end

-- The roof: every tunnel piece that starts above the walkway's clear height (vault, roof snow, icicles and the
-- walls' snow caps). Found once the world is built; nil until then.
function TunnelBreach.roof(): { BasePart }?
	if pieces then
		return pieces
	end
	local alley = workspace:FindFirstChild("Alley")
	local zones = alley and alley:FindFirstChild("Zones")
	local dressing = Config.ZoneDressing[B.Theme]
	for _, zone in zones and zones:GetChildren() or {} do
		local visuals = zone:GetAttribute("Theme") == B.Theme and zone:FindFirstChild("ImportedStaticVisuals")
		local tunnel = visuals and visuals:FindFirstChild("IceTunnel")
		local floor = zone:FindFirstChild("Floor")
		if tunnel and floor and floor:IsA("BasePart") and dressing then
			local clear = floor.Position.Y + floor.Size.Y / 2 + dressing.TunnelClearHeight
			local list = {}
			local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, p in tunnel:GetDescendants() do
				if p:IsA("BasePart") then
					local e = reach(p)
					if p.Position.Y - e.Y >= clear then
						table.insert(list, p)
						lo, hi = lo:Min(p.Position - e), hi:Max(p.Position + e)
					end
				end
			end
			if #list > 0 then
				pieces, boundsLo, boundsHi = list, lo, hi
			end
		end
	end
	return pieces
end

-- Inside a part's solid: its box, and for a wedge the half under the slope (bottom face and back face solid).
local function inside(p: BasePart, at: Vector3): boolean
	local o, h = p.CFrame:PointToObjectSpace(at), p.Size / 2
	if math.abs(o.X) > h.X or math.abs(o.Y) > h.Y or math.abs(o.Z) > h.Z then
		return false
	end
	return not p:IsA("WedgePart") or (o.Y + h.Y) / (2 * h.Y) <= (o.Z + h.Z) / (2 * h.Z)
end

local function inRoof(list: { BasePart }, at: Vector3): boolean
	if at.X < boundsLo.X or at.Y < boundsLo.Y or at.Z < boundsLo.Z or at.X > boundsHi.X or at.Y > boundsHi.Y or at.Z > boundsHi.Z then
		return false
	end
	for _, p in list do
		if inside(p, at) then
			return true
		end
	end
	return false
end

-- Where a spit's arc (LaunchMath.arcPoint, exactly as clients draw it) first enters the roof, and the fraction
-- of its flight at that point; nil when it never does (it lands before the tunnel or passes over it).
function TunnelBreach.crossing(origin: Vector3, impact: Vector3, apex: number): (Vector3?, number?)
	local list = TunnelBreach.roof()
	if not list then
		return nil, nil
	end
	local steps = math.max(1, math.ceil((impact - origin).Magnitude / B.Step))
	local before = 0
	for i = 1, steps do
		local t = i / steps
		if inRoof(list, LaunchMath.arcPoint(origin, impact, apex, t)) then
			-- Narrow down between the last outside sample and this one.
			local a, b = before, t
			for _ = 1, 12 do
				local m = (a + b) / 2
				if inRoof(list, LaunchMath.arcPoint(origin, impact, apex, m)) then
					b = m
				else
					a = m
				end
			end
			return LaunchMath.arcPoint(origin, impact, apex, b), b
		end
		before = t
	end
	return nil, nil
end

function TunnelBreach.heal(hole: Hole)
	if hole.healed then
		return
	end
	hole.healed = true
	local index = table.find(holes, hole)
	if index then
		table.remove(holes, index)
	end
	for _, p in hole.parts do
		local n = (hiddenBy[p] or 1) - 1
		if n <= 0 then
			p.Transparency = original[p] or 0
			hiddenBy[p], original[p] = nil, nil
		else
			hiddenBy[p] = n
		end
	end
end

function TunnelBreach.healAll()
	while holes[1] do
		TunnelBreach.heal(holes[1])
	end
end

function TunnelBreach.openHoles(): { Hole }
	return table.clone(holes)
end

-- Hides the roof pieces within HoleRadius of the point, plays the burst on every client and heals after
-- HealSeconds. At the cap, the oldest hole heals first.
function TunnelBreach.breach(at: Vector3, healSeconds: number?): Hole?
	local list = TunnelBreach.roof()
	if not list then
		return nil
	end
	while #holes >= B.MaxHoles do
		TunnelBreach.heal(holes[1])
	end
	local near = {}
	for _, p in list do
		local o, h = p.CFrame:PointToObjectSpace(at), p.Size / 2
		local closest = Vector3.new(math.clamp(o.X, -h.X, h.X), math.clamp(o.Y, -h.Y, h.Y), math.clamp(o.Z, -h.Z, h.Z))
		if (o - closest).Magnitude <= B.HoleRadius then
			table.insert(near, p)
			hiddenBy[p] = (hiddenBy[p] or 0) + 1
			if hiddenBy[p] == 1 then
				original[p] = p.Transparency
				p.Transparency = 1
			end
		end
	end
	local hole: Hole = { parts = near, at = at, healed = false }
	table.insert(holes, hole)
	Remotes.get("TunnelBreach"):FireAllClients(at)
	task.delay(healSeconds or B.HealSeconds, function()
		TunnelBreach.heal(hole)
	end)
	return hole
end

-- Called after a shot is decided and sent: if its arc crosses the roof, the hole opens when the spit gets there.
function TunnelBreach.onShot(origin: Vector3, impact: Vector3, distance: number, flightTime: number)
	local at, t = TunnelBreach.crossing(origin, impact, LaunchMath.apexHeight(distance))
	if at and t then
		task.delay(t * flightTime, function()
			TunnelBreach.breach(at)
		end)
	end
end

return TunnelBreach
