--!strict
-- Client spec (ASK-53): compact overhead creature labels. Run in a live client (eval_client_runtime, inside
-- task.spawn): require(<this module>) -> checks, or an error naming the first failure. It dresses the empty Base 8
-- LOCALLY (pad attributes like EconomyService.refreshBase writes, plus creature models) and removes it all again;
-- it moves the character and the camera (Scriptable) and gives both back. Base 8 must have no owner.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local WorldData = require(RS.Shared.WorldData)
local CreatureModel = require(RS.Shared.CreatureModel)
local EconomyText = require(RS.Shared.EconomyText)
local CreatureLabelView = require(RS.Shared.CreatureLabelView)
local LABEL = Config.CreatureLabel

local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-4 -- UDim2 and transparency are 32-bit floats
end
local function settle()
	task.wait(LABEL.HoverInterval * 3)
end

local base = workspace:WaitForChild("Bases"):WaitForChild("Base8") :: Model
local pads = base:WaitForChild("Pads")
local function pad(i: number): BasePart
	return pads:WaitForChild("Pad_" .. i) :: BasePart
end
local function label(i: number): BillboardGui?
	return pad(i):FindFirstChild("CreatureLabel") :: BillboardGui?
end
local function rateOf(gui: BillboardGui): TextLabel
	local pill = gui:FindFirstChild("Pill") :: Frame
	return pill:FindFirstChild("Rate") :: TextLabel
end

-- Local dressing: three creatures (Legendary, Secret with a mutation, Cosmic) and a locked pad.
local display = base:FindFirstChild("Display") :: Folder?
local madeDisplay = display == nil
if not display then
	local f = Instance.new("Folder")
	f.Name = "Display"
	f.Parent = base
	display = f
end
local byRarity: { [string]: any } = {}
for _, e in WorldData.roster do
	byRarity[e.rarity] = byRarity[e.rarity] or e
end
local cases = {
	{ pad = 1, rarity = "Legendary", mutation = "Normal", rate = 429687, stored = 257812500 },
	{ pad = 2, rarity = "Secret", mutation = "Golden", rate = 999960, stored = 1250 },
	{ pad = 3, rarity = "Cosmic", mutation = "Normal", rate = 37.4, stored = 0 },
}
local made: { Instance } = {}
for _, c in cases do
	local entry = byRarity[c.rarity]
	local m = CreatureModel.build(entry, c.mutation)
	m.Name = "Creature_" .. c.pad
	m:PivotTo(pad(c.pad).CFrame * CFrame.new(0, pad(c.pad).Size.Y / 2, 0))
	m.Parent = display
	table.insert(made, m)
	pad(c.pad):SetAttribute("Creature", entry.name)
	pad(c.pad):SetAttribute("Rarity", c.rarity)
	pad(c.pad):SetAttribute("Mutation", c.mutation)
	pad(c.pad):SetAttribute("Rate", c.rate)
	pad(c.pad):SetAttribute("Stored", c.stored)
	local named: any = c
	named.name = entry.name
end
pad(9):SetAttribute("Locked", true)

local cam = workspace.CurrentCamera
local camType, camCFrame = cam.CameraType, cam.CFrame
local char = Players.LocalPlayer.Character
local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
assert(char and root, "the spec needs a character")
local home = char:GetPivot()
local front = ((base:FindFirstChild("Sign") :: BasePart).CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
cam.CameraType = Enum.CameraType.Scriptable
-- Looking at the sky, nothing is under the mouse, so only the nearest-pad rule expands.
local function skyView()
	cam.CFrame = CFrame.lookAt(pad(1).Position + Vector3.new(0, 40, 0), pad(1).Position + Vector3.new(0, 80, 1))
end
skyView()
char:PivotTo(CFrame.new(pad(1).Position + front * 40 + Vector3.new(0, 4, 0)))
settle()

local ok, err = pcall(function()
	-- Every creature pad has one client label, sized in studs, short range, not on top, dark pill.
	for _, c in cases do
		local gui = label(c.pad)
		check(gui ~= nil and gui.Enabled, "label on pad " .. c.pad)
		local g = gui :: BillboardGui
		check(#pad(c.pad):GetChildren() >= 1 and pad(c.pad):FindFirstChild("Info") == nil, "no old Info billboard")
		check(g.AlwaysOnTop == false and g.MaxDistance == 30, "AlwaysOnTop off, MaxDistance 30")
		check(g.Size.X.Offset == 0 and g.Size.Y.Offset == 0 and g.Size.X.Scale > 0, "Scale size")
		check(g.Size.X.Scale <= LABEL.CompactMaxWidth + 1e-4 and near(g.Size.Y.Scale, LABEL.CompactHeight), "compact size")
		local pill = g:FindFirstChild("Pill") :: Frame
		check(near(pill.BackgroundTransparency, 0.35), "pill transparency 0.35")
		check(pill:FindFirstChildOfClass("UICorner") ~= nil and pill:FindFirstChildOfClass("UIStroke") ~= nil, "UICorner + UIStroke")
		local want = "$" .. EconomyText.abbrev(c.rate) .. "/s"
		check(rateOf(g).Text == want, ("compact text %s, got %s"):format(want, rateOf(g).Text))
		check(rateOf(g).TextColor3 == CreatureLabelView.textColor(c.rarity), "rarity colour")
		check(g:GetAttribute("Expanded") == false, "compact while far away (pad " .. c.pad .. ")")
		local top = (made[c.pad] :: Model):GetExtentsSize().Y
		check(g.StudsOffsetWorldSpace.Y > pad(c.pad).Size.Y / 2 + top, "label above the creature")
	end
	check(rateOf(label(1) :: BillboardGui).Text == "$429.7K/s" and rateOf(label(2) :: BillboardGui).Text == "$1M/s", "abbreviated $/s")
	local secret = CreatureLabelView.textColor("Secret")
	check(0.2126 * secret.R + 0.7152 * secret.G + 0.0722 * secret.B >= LABEL.MinLuminance - 1e-3, "Secret text lifted for contrast")
	local locked = label(9)
	check(locked ~= nil and locked.Enabled and rateOf(locked).Text == "Locked", "grey Locked pill")
	check(label(4) == nil or not (label(4) :: BillboardGui).Enabled, "an empty pad has no label")

	-- Near pad 1 (and pad 2 within 12 studs too): only the nearest expands.
	char:PivotTo(CFrame.new(pad(1).Position + front * 4 + Vector3.new(0, 3, 0)))
	check((root.Position - pad(2).Position).Magnitude <= LABEL.ExpandDistance, "pad 2 also within ExpandDistance")
	settle()
	local g1 = label(1) :: BillboardGui
	check(g1:GetAttribute("Expanded") == true, "nearest pad expands")
	check(near(g1.Size.X.Scale, LABEL.ExpandedWidth) and near(g1.Size.Y.Scale, LABEL.ExpandedHeight), "expanded size")
	local pill = g1:FindFirstChild("Pill") :: Frame
	check((pill:FindFirstChild("Name") :: TextLabel).Text == cases[1].name and (pill:FindFirstChild("Name") :: TextLabel).Visible, "name shown")
	check((pill:FindFirstChild("Rarity") :: TextLabel).Text == "Legendary", "rarity shown")
	check((pill:FindFirstChild("Stored") :: TextLabel).Text == "Stored $257.8M", "stored shown")
	check((label(2) :: BillboardGui):GetAttribute("Expanded") == false and (label(3) :: BillboardGui):GetAttribute("Expanded") == false, "others stay compact")
	char:PivotTo(CFrame.new(pad(2).Position + front * 3 + Vector3.new(0, 3, 0)))
	settle()
	check((label(2) :: BillboardGui):GetAttribute("Expanded") == true and g1:GetAttribute("Expanded") == false, "expansion follows the nearest")
	check(((label(2) :: BillboardGui):FindFirstChild("Pill") :: any).Rarity.Text == "Golden Secret", "mutation in the rarity line")

	char:PivotTo(CFrame.new(pad(1).Position + front * 40 + Vector3.new(0, 4, 0)))
	settle()
	check(g1:GetAttribute("Expanded") == false, "compact again when walking away")

	-- Hover: the hit test under a screen point (Studio's mouse sits outside the viewport, so the spec feeds the point).
	local CreatureLabels = require(Players.LocalPlayer.PlayerScripts:WaitForChild("Client"):WaitForChild("CreatureLabels")) :: any
	local g3 = label(3) :: BillboardGui
	local centre = pad(3).Position + g3.StudsOffsetWorldSpace
	cam.CFrame = CFrame.lookAt(centre + front * 12 + Vector3.new(0, 3, 0), centre)
	local sp = cam:WorldToViewportPoint(centre)
	check(CreatureLabels.padAt(cam, Vector2.new(sp.X, sp.Y)) == pad(3), "the label under the point is found")
	local body = cam:WorldToViewportPoint(pad(3).Position + Vector3.new(0, 1.5, 0))
	check(CreatureLabels.padAt(cam, Vector2.new(body.X, body.Y)) == pad(3), "so is the creature under the point")
	check(CreatureLabels.padAt(cam, Vector2.new(2, 2)) == nil and CreatureLabels.padAt(cam, Vector2.new(-1, -1)) == nil, "nothing in the corner or off screen")
	skyView()
	check(CreatureLabels.padAt(cam, Vector2.new(sp.X, sp.Y)) == nil, "nothing once the camera looks away")

	-- Data changes re-render: a new rate and an emptied pad.
	pad(3):SetAttribute("Rate", 2.5e6)
	task.wait()
	check(rateOf(label(3) :: BillboardGui).Text == "$2.5M/s", "rate follows the attribute")

	-- Camp signs: unchanged billboards and prompts; from the entrance every pet label is out of range.
	for name, text in { CollectAll = "COLLECT ALL", Chest = "OFFLINE CHEST" } do
		local station = base:FindFirstChild(name) :: BasePart
		local bb = station:FindFirstChild("Billboard") :: BillboardGui
		check(bb ~= nil and (bb:FindFirstChild("Text") :: TextLabel).Text == text and bb.Enabled, text .. " sign")
		local pr = station:FindFirstChildOfClass("ProximityPrompt")
		check(pr ~= nil and pr.Enabled, text .. " prompt")
	end
	local mid = ((base:FindFirstChild("CollectAll") :: BasePart).Position + (base:FindFirstChild("Chest") :: BasePart).Position) / 2
	local entrance = mid + front * 22 + Vector3.new(0, 9, 0)
	for _, c in cases do
		check((entrance - pad(c.pad).Position).Magnitude > LABEL.MaxDistance, "pet label hidden from the camp entrance (pad " .. c.pad .. ")")
	end
	-- From the play view, a pet label that overlaps a station sign on screen is behind it (farther from the camera).
	local eye = mid + front * 11 + Vector3.new(0, 8, 0)
	cam.CFrame = CFrame.lookAt(eye, mid - front * 10 + Vector3.new(0, 2, 0))
	task.wait()
	for _, name in { "CollectAll", "Chest" } do
		local station = base:FindFirstChild(name) :: BasePart
		local bb = station:FindFirstChild("Billboard") :: BillboardGui
		local sp, on = cam:WorldToViewportPoint(station.Position + bb.StudsOffset)
		if on then
			local sw, sh = bb.Size.X.Offset / 2, bb.Size.Y.Offset / 2
			for _, c in cases do
				local g = label(c.pad) :: BillboardGui
				local at = pad(c.pad).Position + g.StudsOffsetWorldSpace
				local lp, lon = cam:WorldToViewportPoint(at)
				if lon and (eye - pad(c.pad).Position).Magnitude <= LABEL.MaxDistance then
					local q = cam:WorldToViewportPoint(at + cam.CFrame.RightVector)
					local pps = (Vector2.new(q.X, q.Y) - Vector2.new(lp.X, lp.Y)).Magnitude
					local overlap = math.abs(lp.X - sp.X) < sw + g.Size.X.Scale / 2 * pps and math.abs(lp.Y - sp.Y) < sh + g.Size.Y.Scale / 2 * pps
					check(not overlap or lp.Z > sp.Z, ("pad %d label in front of the %s sign"):format(c.pad, name))
				end
			end
		end
	end

	-- The carried creature tag shares the pill.
	local tag = CreatureLabelView.build()
	CreatureLabelView.applyName(tag, "The Infinite Pickle", "Transcendent", LABEL.CarryMaxWidth)
	check(tag.AlwaysOnTop == false and tag.Size.X.Scale <= LABEL.CarryMaxWidth + 1e-4 and rateOf(tag).Text == "The Infinite Pickle", "carry tag pill")
	tag:Destroy()
end)

-- Restore: attributes off (the label hides), models and the camera back.
for _, c in cases do
	for _, key in { "Creature", "Rarity", "Mutation", "Rate", "Stored" } do
		pad(c.pad):SetAttribute(key, nil)
	end
end
pad(9):SetAttribute("Locked", nil)
for _, m in made do
	m:Destroy()
end
if madeDisplay and display then
	display:Destroy()
end
cam.CameraType, cam.CFrame = camType, camCFrame
char:PivotTo(home)
task.wait()
if ok then
	check(not (label(1) :: BillboardGui).Enabled, "label hides when the pad empties")
end
assert(ok, err)
return checks
