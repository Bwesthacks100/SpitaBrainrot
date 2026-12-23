--!strict
-- Per-camp pass over the station chests (ASK-46). Run after the world is built (live server):
-- require(game.ServerScriptService.StationChestsSpec) -> number of checks, or an error naming the first failure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MaterialService = game:GetService("MaterialService")
local Config = require(ReplicatedStorage.Shared.Config)
local WorldData = require(ReplicatedStorage.Shared.WorldData)
local CHESTS = Config.StationChests
local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-3)
end

-- The stud texture the chests' unions name.
local studs = MaterialService:FindFirstChild("Studs")
check(studs ~= nil and studs:IsA("MaterialVariant"), "MaterialService.Studs exists")
local mv = studs :: MaterialVariant
-- (ColorMap and NormalMap need Plugin capability to read; the Node test checks them in the file.)
check(mv.BaseMaterial == Enum.Material.Plastic and mv.StudsPerTile == 1, "Studs is Plastic, 1 stud per tile")

local library = ReplicatedStorage.Assets.StationChests:FindFirstChild(CHESTS.Source)
check(library ~= nil, "StationChests library holds " .. CHESTS.Source)
for _, spec in CHESTS.Stations do
	local source = library:FindFirstChild(spec.Theme) and library[spec.Theme]:FindFirstChild(spec.Chest)
	check(source ~= nil and source:IsA("Model"), "library has " .. spec.Theme .. "/" .. spec.Chest)
	for _, d in source:GetDescendants() do
		check(d:IsA("Model") or d:IsA("Folder") or d:IsA("UnionOperation") or d:IsA("Attachment") or d:IsA("Weld"), "library chest holds only visuals, joints and attachments: " .. d:GetFullName())
	end
end

local maxSlots = Config.Economy.Slots[#Config.Economy.Slots]
local frontZ = WorldData.padLocal(1, maxSlots).Z - 9
local defs = {
	{ name = "SellStation", x = -21, label = "SELL STATION", action = "Sell spare creatures", kind = "Sell" },
	{ name = "CollectAll", x = -7, label = "COLLECT ALL", action = "Collect all", kind = "CollectAll" },
	{ name = "Chest", x = 7, label = "OFFLINE CHEST", action = "Open", kind = "Chest" },
	{ name = "Storage", x = 21, label = "STORAGE & UPGRADES", action = "Manage creatures", kind = "Manage" },
}
local camps = 0
for slot = 1, Config.World.SpawnSlots do
	local base = workspace.Bases:FindFirstChild("Base" .. slot) :: Model
	check(base ~= nil, "Base" .. slot .. " exists")
	local c, a = WorldData.baseCenter(slot)
	local frame = CFrame.lookAt(c, c + Vector3.new(-math.sin(a), 0, math.cos(a))) -- as WorldBuilder's baseFrame
	local toPads = -frame.LookVector
	-- Station boxes in base-frame X order; checked against their neighbours below.
	local spans = {}
	for _, d in defs do
		local where = ("Base%d.%s"):format(slot, d.name)
		local p = base:FindFirstChild(d.name)
		check(p ~= nil and p:IsA("BasePart"), where .. " is a BasePart (EconomyService.baseStation, TutorialClient)")
		local part = p :: BasePart
		check(part.Anchored and part.CanCollide and part.Transparency == 1, where .. " is an invisible collider")
		-- The prompt stays a direct child with its text, distance and attributes.
		local prompts = {}
		for _, x in part:GetDescendants() do
			if x:IsA("ProximityPrompt") then
				table.insert(prompts, x)
			end
		end
		check(#prompts == 1 and prompts[1].Parent == part, where .. " has exactly one prompt, a direct child")
		local pr = prompts[1]
		check(pr.ActionText == d.action and pr.ObjectText == d.label and pr.HoldDuration == 0 and pr.MaxActivationDistance == 12 and not pr.RequiresLineOfSight, where .. " prompt settings")
		check(pr:GetAttribute("Kind") == d.kind and pr:GetAttribute("Slot") == slot, where .. " prompt Kind/Slot")
		-- The chest: right model, right size, on the floor, front toward the pads.
		local visual = part:FindFirstChild("Visual") :: Model
		local spec = CHESTS.Stations[d.name]
		check(visual ~= nil and visual:IsA("Model") and visual:GetAttribute("Station") == d.name, where .. " has its chest model")
		local vbase, lid = visual:FindFirstChild("Base") :: BasePart, visual:FindFirstChild("Lid") :: BasePart
		check(vbase ~= nil and lid ~= nil and vbase:IsA("UnionOperation") and lid:IsA("UnionOperation"), where .. " chest has Base and Lid")
		local source = library[spec.Theme][spec.Chest] :: Model
		local k = visual:GetAttribute("Scale") :: number
		check(near(k, CHESTS.Width / source:GetExtentsSize().X, 1e-4), where .. " scale fits Width")
		check(near(vbase.Size.X, (source :: any).Base.Size.X * k, 1e-2) and near(lid.Size.Z, (source :: any).Lid.Size.Z * k, 1e-2), where .. " is the configured chest (" .. spec.Chest .. ")")
		for _, x in visual:GetDescendants() do
			check(not (x:IsA("LuaSourceContainer") or x:IsA("JointInstance") or x:IsA("ParticleEmitter") or x:IsA("Light") or x:IsA("ProximityPrompt")), where .. " chest has no scripts, joints or server effects: " .. x.ClassName)
			if x:IsA("BasePart") then
				check(x.Anchored and not x.CanCollide and not x.CanTouch and not x.CanQuery, where .. " chest part is inert")
				check(x.MaterialVariant == "Studs", where .. " chest part uses the Studs texture")
			end
		end
		local box, size = visual:GetBoundingBox()
		check(near(size.X, CHESTS.Width) and size.X <= CHESTS.Width + 1e-3, where .. " chest is " .. CHESTS.Width .. " studs wide")
		check(near(box.Position.Y - size.Y / 2, 1, 1e-2), where .. " chest stands on the floor top")
		check(visual:GetPivot().LookVector:Dot(toPads) > 0.999, where .. " chest front faces the pads")
		local pad = base.Pads.Pad_1 :: BasePart
		check((pad.Position - part.Position):Dot(toPads) > 0, where .. " pads are in front of the chest")
		-- The collider is the chest's box, at the old box's spot (x, frontZ) in the base frame.
		check((part.Size - size).Magnitude < 1e-2 and (part.Position - box.Position).Magnitude < 1e-2, where .. " collider wraps the chest")
		local pivot = frame:PointToObjectSpace(visual:GetPivot().Position)
		check(near(pivot.X, d.x, 1e-2) and near(pivot.Y, 1, 1e-2) and near(pivot.Z, frontZ, 1e-2), where .. " chest stands on the old box's spot")
		-- The source's box centre sits a little off its pivot (0.135 source studs toward the back).
		local lp = frame:PointToObjectSpace(part.Position)
		check(near(lp.X, d.x, 0.25) and near(lp.Z, frontZ, 0.25), where .. " collider stays around the old box's spot")
		check(part.CFrame.LookVector:Dot(frame.LookVector) > 0.999, where .. " collider keeps the base frame's facing")
		table.insert(spans, { name = d.name, lo = lp.X - part.Size.X / 2, hi = lp.X + part.Size.X / 2, front = lp.Z - part.Size.Z / 2, back = lp.Z + part.Size.Z / 2 })
		-- Hinge: the closed lid matches the stored hinge, and the label clears the open lid.
		local c0, c1 = visual:GetAttribute("HingeC0") :: CFrame, visual:GetAttribute("HingeC1") :: CFrame
		check(typeof(c0) == "CFrame" and typeof(c1) == "CFrame", where .. " hinge attributes")
		check(((vbase.CFrame * c0 * c1:Inverse()).Position - lid.Position).Magnitude < 1e-2, where .. " lid sits on its hinge")
		local closed = lid.CFrame
		lid.CFrame = vbase.CFrame * c0 * CFrame.Angles(math.rad(CHESTS.OpenAngle), 0, 0) * c1:Inverse()
		local openBox, openSize = visual:GetBoundingBox()
		local openTop = openBox.Position.Y + openSize.Y / 2
		local lidMoved = (lid.Position - closed.Position).Magnitude
		lid.CFrame = closed
		check(lidMoved > 1 and openTop > box.Position.Y + size.Y / 2, where .. " lid swings up when opened")
		local label = part:FindFirstChild("Billboard") :: BillboardGui
		check(label ~= nil and label:IsA("BillboardGui") and (label:FindFirstChild("Text") :: TextLabel).Text == d.label, where .. " label text")
		check(near(part.Position.Y + label.StudsOffset.Y, openTop + CHESTS.LabelGap, 1e-2), where .. " label sits LabelGap above the open lid")
	end
	-- Neighbours, the pads, the sign posts and the spawn pad stay clear of every collider.
	for i = 2, #spans do
		check(spans[i].lo - spans[i - 1].hi >= 7, ("Base%d %s/%s keep a walkway between them"):format(slot, spans[i - 1].name, spans[i].name))
	end
	local firstRow = frame:PointToObjectSpace((base.Pads.Pad_1 :: BasePart).Position).Z - 2.5
	local spawn = workspace.Bases:FindFirstChild("Spawn" .. slot) :: BasePart
	local sp = frame:PointToObjectSpace(spawn.Position)
	for _, s in spans do
		check(s.back < firstRow, ("Base%d.%s is clear of the pads"):format(slot, s.name))
		check(s.hi <= sp.X - spawn.Size.X / 2 + 1e-3 or s.front >= sp.Z + spawn.Size.Z / 2 or s.back <= sp.Z - spawn.Size.Z / 2, ("Base%d.%s does not overlap Spawn%d"):format(slot, s.name, slot))
		for _, sx in { -1, 1 } do
			local post = frame:PointToObjectSpace((base :: any)["SignPost" .. sx].Position)
			check(math.abs(post.X - (s.lo + s.hi) / 2) >= (s.hi - s.lo) / 2 + 0.5 or post.Z + 0.5 <= s.front, ("Base%d.%s is clear of SignPost%d"):format(slot, s.name, sx))
		end
	end
	camps += 1
end
check(camps == Config.World.SpawnSlots, "every camp checked")
print(("StationChests PASS: %d checks over %d camps"):format(checks, camps))
return checks
