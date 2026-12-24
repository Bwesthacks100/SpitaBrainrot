--!strict
-- Overhead labels for the creatures on base pads (ASK-53). The server keeps each pad's numbers as
-- attributes (Creature, Rarity, Mutation, Rate, Stored, Locked; EconomyService.refreshBase) and every
-- client draws its own label (CreatureLabelView): a compact "$/s" pill, and the full card only for the
-- one pad nearest its character (within Config.CreatureLabel.ExpandDistance) and the one under the mouse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local CreatureLabelView = require(Shared:WaitForChild("CreatureLabelView"))

local CreatureLabels = {}

local LABEL = Config.CreatureLabel

type Entry = { pad: BasePart, base: Model, gui: BillboardGui?, model: Model?, height: number, expanded: boolean }
local entries: { [BasePart]: Entry } = {}

-- The pad's creature, or nil for an empty or locked pad.
function CreatureLabels.dataOf(pad: Instance): CreatureLabelView.Data?
	local creature = pad:GetAttribute("Creature")
	if type(creature) ~= "string" then
		return nil
	end
	return {
		creature = creature,
		rarity = pad:GetAttribute("Rarity") :: string? or "Common",
		mutation = pad:GetAttribute("Mutation") :: string?,
		rate = pad:GetAttribute("Rate") :: number? or 0,
		stored = pad:GetAttribute("Stored") :: number? or 0,
	}
end

local function creatureModel(e: Entry): Model?
	local display = e.base:FindFirstChild("Display")
	return display and display:FindFirstChild("Creature_" .. tostring(e.pad:GetAttribute("Pad"))) :: Model?
end

local function render(e: Entry)
	local d = CreatureLabels.dataOf(e.pad)
	local locked = e.pad:GetAttribute("Locked") == true
	if not d and not locked then
		if e.gui then
			e.gui.Enabled = false
		end
		return
	end
	local gui = e.gui or CreatureLabelView.build()
	if not e.gui then
		gui.Adornee = e.pad
		gui.Parent = e.pad
		e.gui = gui
	end
	gui.Enabled = true
	CreatureLabelView.apply(gui, d, e.expanded and d ~= nil)
	local top = e.pad.Size.Y / 2 + (if d then e.height else 0)
	gui.StudsOffsetWorldSpace = Vector3.new(0, top + LABEL.Gap + gui.Size.Y.Scale / 2, 0)
end

local function track(pad: Instance)
	if not pad:IsA("BasePart") or pad:GetAttribute("Pad") == nil or entries[pad] then
		return
	end
	local base = pad:FindFirstAncestorWhichIsA("Model")
	if not base then
		return
	end
	local e: Entry = { pad = pad, base = base, gui = nil, model = nil, height = 0, expanded = false }
	entries[pad] = e
	pad.AttributeChanged:Connect(function()
		render(e)
	end)
	pad.AncestryChanged:Connect(function()
		if not pad:IsDescendantOf(workspace) then
			entries[pad] = nil
		end
	end)
	render(e)
end

-- Pixels per stud at a world point, or nil when it is behind the camera.
local function project(cam: Camera, at: Vector3): (Vector2?, number, number)
	local p, onScreen = cam:WorldToViewportPoint(at)
	if not onScreen then
		return nil, 0, 0
	end
	local q = cam:WorldToViewportPoint(at + cam.CFrame.RightVector)
	return Vector2.new(p.X, p.Y), (Vector2.new(q.X, q.Y) - Vector2.new(p.X, p.Y)).Magnitude, p.Z
end

-- The pad whose label or creature covers a screen point (nearest to the camera wins).
function CreatureLabels.padAt(cam: Camera, mouse: Vector2): BasePart?
	local best, bestDepth = nil, math.huge
	for pad, e in entries do
		local gui = e.gui
		if gui and gui.Enabled and e.model and (cam.CFrame.Position - pad.Position).Magnitude <= LABEL.MaxDistance then
			local centre = pad.Position + gui.StudsOffsetWorldSpace
			local p, pps, depth = project(cam, centre)
			local hit = p ~= nil
				and math.abs(mouse.X - p.X) <= gui.Size.X.Scale / 2 * pps
				and math.abs(mouse.Y - p.Y) <= gui.Size.Y.Scale / 2 * pps
			if not hit then
				local body = pad.Position + Vector3.new(0, pad.Size.Y / 2 + e.height / 2, 0)
				local b, bpps, bdepth = project(cam, body)
				hit = b ~= nil and (mouse - b).Magnitude <= math.max(e.height, 2) / 2 * bpps
				depth = bdepth
			end
			if hit and depth < bestDepth then
				best, bestDepth = pad, depth
			end
		end
	end
	return best
end

local function hovered(cam: Camera): BasePart?
	if not UserInputService.MouseEnabled or UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return nil
	end
	return CreatureLabels.padAt(cam, UserInputService:GetMouseLocation())
end

-- The creature pad nearest the character, within ExpandDistance.
local function nearest(): BasePart?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil
	end
	local best, bestDist = nil, LABEL.ExpandDistance
	for pad, e in entries do
		if e.model then
			local dist = (root.Position - pad.Position).Magnitude
			if dist <= bestDist then
				best, bestDist = pad, dist
			end
		end
	end
	return best
end

function CreatureLabels.tick()
	local cam = workspace.CurrentCamera
	for _, e in entries do
		-- A creature model replaced (new mutation) or arriving after its attributes moves the label.
		local model = if e.pad:GetAttribute("Creature") ~= nil then creatureModel(e) else nil
		if model ~= e.model then
			e.model = model
			e.height = if model then model:GetExtentsSize().Y else 0
			render(e)
		end
	end
	local near, hover = nearest(), cam and hovered(cam)
	for pad, e in entries do
		local want = pad == near or pad == hover
		if want ~= e.expanded then
			e.expanded = want
			render(e)
		end
	end
end

function CreatureLabels.start()
	local bases = workspace:WaitForChild("Bases")
	bases.DescendantAdded:Connect(track)
	for _, d in bases:GetDescendants() do
		track(d)
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= LABEL.HoverInterval then
			since = 0
			CreatureLabels.tick()
		end
	end)
end

return CreatureLabels
