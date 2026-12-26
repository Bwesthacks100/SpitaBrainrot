--!strict
-- Client spec (ASK-62): rarity auras. Not embedded by tools/build_place.py: run it on a live client after the world loaded,
-- wrapped like tests/studio/Animator.spec.luau (eval_client_runtime, inside task.spawn); it returns its check count or
-- errors on the first failure. It builds creature models LOCALLY in a folder 4000 studs above the map (away from every
-- real creature), points the camera there (Scriptable) and puts back the camera, the settings and Config afterwards.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(RS.Shared.Config)
local WorldData = require(RS.Shared.WorldData)
local CreatureModel = require(RS.Shared.CreatureModel)
local client = Players.LocalPlayer.PlayerScripts:WaitForChild("Client")
local RarityAuras = require(client:WaitForChild("RarityAuras")) :: any
local SettingsApply = require(client.SettingsApply)
local ClientState = require(client.ClientState)
local ROWS = Config.RarityAura :: any
local T = Config.RarityAuraTuning
local NAME = RarityAuras.PartName

local checks = 0
local function check(ok: boolean, message: string)
	assert(ok, message)
	checks += 1
end
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-3)
end
local function nearV(a: Vector3, b: Vector3, eps: number?): boolean
	return (a - b).Magnitude <= (eps or 1e-2)
end

local byRarity: { [string]: any } = {}
for _, e in WorldData.roster do
	byRarity[e.rarity] = byRarity[e.rarity] or e
end

local ORIGIN = Vector3.new(0, 4000, 0)
local folder = Instance.new("Folder")
folder.Name = "RarityAuraSpec"
folder.Parent = workspace
local cam = workspace.CurrentCamera
local camType, camCFrame = cam.CameraType, cam.CFrame
cam.CameraType = Enum.CameraType.Scriptable
cam.CFrame = CFrame.lookAt(ORIGIN, ORIGIN + Vector3.new(0, 0, -1))
local savedSettings = table.clone(ClientState.settings)
local savedEnabled: { [string]: boolean } = {}
for name, row in ROWS do
	savedEnabled[name] = row.Enabled
end
local function settings(graphics: number, reduced: boolean)
	local s = table.clone(savedSettings)
	s.graphics = graphics
	s.reducedCameraMotion = reduced
	SettingsApply.apply(s) -- RarityAuras listens through SettingsApply.onChange
end

local function spawnCreature(rarity: string, mutation: string?, offset: Vector3, scale: number?): Model
	local m = CreatureModel.build(byRarity[rarity], mutation)
	if scale then
		m:ScaleTo(scale)
	end
	m:PivotTo(CFrame.new(ORIGIN + offset))
	m.Parent = folder
	return m
end
type Look = { color: Color3, material: Enum.Material, transparency: number, size: Vector3 }
local function looks(m: Model): { [BasePart]: Look }
	local out: { [BasePart]: Look } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= NAME then
			out[d] = { color = d.Color, material = d.Material, transparency = d.Transparency, size = d.Size }
		end
	end
	return out
end
local function unchanged(m: Model, before: { [BasePart]: Look }, what: string)
	local n = 0
	for part, l in before do
		check(part.Parent ~= nil and part.Color == l.color and part.Material == l.material and part.Transparency == l.transparency and part.Size == l.size, what .. ": " .. part.Name .. " keeps its colour, material, transparency and size")
		n += 1
	end
	local now = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= NAME then
			now += 1
		end
	end
	check(now == n, what .. ": no creature part added or removed")
end
local function auraOf(m: Model): Part?
	return RarityAuras.auraOf(m)
end
local function glow(m: Model): PointLight
	return (auraOf(m) :: any).Glow
end
local function settle()
	task.wait() -- deferred AncestryChanged / attribute signals
	task.wait()
	RarityAuras.update()
end

local ok, err = pcall(function()
	settings(3, false)
	check(RarityAuras.count() == 0, "no aura near the empty sky before the spec (" .. RarityAuras.count() .. ")")

	-- Attach: on rarities only, the rarity's colour, sized to the model, the creature untouched.
	local godly = spawnCreature("Godly", nil, Vector3.new(0, 0, -15))
	local divine = spawnCreature("Divine", nil, Vector3.new(6, 0, -15))
	local common = spawnCreature("Common", nil, Vector3.new(-6, 0, -15))
	local secret = spawnCreature("Secret", nil, Vector3.new(0, 0, -25))
	local mythic = spawnCreature("Mythic", nil, Vector3.new(-18, 0, -15))
	local celestialCommon = spawnCreature("Common", "Celestial", Vector3.new(-12, 0, -15))
	local celestialDivine = spawnCreature("Divine", "Celestial", Vector3.new(12, 0, -15))
	local all = { godly, divine, common, secret, mythic, celestialCommon, celestialDivine }
	local ON = 4 -- Godly, Secret, Divine, Celestial Divine
	local before: { [Model]: { [BasePart]: Look } } = {}
	local extents: { [Model]: Vector3 } = {}
	for _, m in all do
		before[m] = looks(m)
		extents[m] = m:GetExtentsSize()
	end
	local shimmer = (celestialDivine:FindFirstChild("Body") :: BasePart):FindFirstChild("MutationShimmer") :: ParticleEmitter
	check(shimmer ~= nil, "the Celestial mutation has its shimmer before the aura")
	settle()
	check(RarityAuras.count() == ON, "four auras: Godly, Secret, Divine, Celestial Divine (" .. RarityAuras.count() .. ")")
	for _, m in { common, mythic, celestialCommon } do
		check(auraOf(m) == nil and m:FindFirstChild(NAME) == nil, m.Name .. " (" .. tostring(m:GetAttribute("Rarity")) .. ") has no aura: tier off")
	end
	for _, m in { godly, secret, divine, celestialDivine } do
		local rarity = m:GetAttribute("Rarity") :: string
		local row = ROWS[rarity]
		local part = auraOf(m)
		check(part ~= nil and part.Parent == m, rarity .. " wears an aura inside its model")
		local p = part :: Part
		local cf, size = m:GetBoundingBox()
		local side = math.max(size.X, size.Y, size.Z)
		check(p.Transparency == 1 and not p.CanCollide and not p.CanQuery and not p.CanTouch and not p.CastShadow, "hidden, no collision or queries")
		check(p.Anchored, "anchored with the anchored creature")
		check(nearV(p.Size, size * T.AuraFill) and nearV(p.Position, cf.Position), "sized and centred on the bounding box")
		local light = p:FindFirstChildOfClass("PointLight") :: PointLight
		check(light ~= nil and light.Enabled and light.Color == row.Color, rarity .. " glow in Config.RarityStyle colour")
		check(light.Color == (Config.RarityStyle :: any)[rarity].Color, "the RarityStyle colour")
		check(near(light.Brightness, row.Brightness * row.Intensity), "brightness x intensity")
		check(near(light.Range, math.min(row.Range * side, T.AuraMaxRange)), "range per stud of the model")
		local e = p:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
		check(e ~= nil and e.Enabled and near(e.Rate, row.Rate * row.Intensity), "graphics 3: full particle rate")
		check(e.Color.Keypoints[1].Value == row.Color, "particles in the rarity colour")
		local h = p:FindFirstChildOfClass("Highlight") :: Highlight
		check(h ~= nil and h.Enabled == row.Highlight and h.Adornee == m, "outline on the model")
		check(h.FillTransparency == 1 and h.OutlineColor == row.Color and near(h.OutlineTransparency, row.Outline), "outline only, rarity colour")
		check(h.DepthMode == Enum.HighlightDepthMode.Occluded, "not drawn through walls")
	end
	check(auraOf(divine) and auraOf(godly) and glow(divine).Color ~= glow(godly).Color, "Godly and Divine glow differently")
	for _, m in all do
		unchanged(m, before[m], m.Name)
		check(nearV(m:GetExtentsSize(), extents[m], 1e-3), m.Name .. ": extents unchanged (labels keep their height)")
	end
	check(shimmer.Parent ~= nil and shimmer.Enabled and shimmer.Rate == (Config.MutationLooks :: any).Celestial.Rate, "the Celestial shimmer keeps running beside the Divine aura")
	check(glow(celestialDivine).Color == ROWS.Divine.Color, "Celestial Divine glows Divine (rarity), not by mutation")

	-- Scale: a three times bigger model gets a three times bigger aura.
	local big = spawnCreature("Godly", nil, Vector3.new(0, 0, -40), 3)
	settle()
	local bigAura = auraOf(big) :: Part
	check(bigAura ~= nil and near(bigAura.Size.Y / (auraOf(godly) :: Part).Size.Y, 3, 0.05), "aura scales with the model")
	check((bigAura:FindFirstChildOfClass("PointLight") :: PointLight).Range > ((auraOf(godly) :: Part):FindFirstChildOfClass("PointLight") :: PointLight).Range, "bigger model, wider glow")
	big:Destroy()
	settle()

	-- It follows the model (PivotTo, as CreatureAnimator does).
	local at = (auraOf(godly) :: Part).Position
	godly:PivotTo(godly:GetPivot() * CFrame.new(0, 2, 0))
	check(nearV((auraOf(godly) :: Part).Position, at + Vector3.new(0, 2, 0)), "the aura moves with the model")
	godly:PivotTo(godly:GetPivot() * CFrame.new(0, -2, 0))

	-- Graphics 2: lighter particles; graphics 1: none at all; back to 3 reuses the pool.
	settings(2, false)
	local gRow = ROWS.Godly
	local gp = auraOf(godly) :: Part
	check(gp ~= nil and (gp :: any).Glow.Enabled, "graphics 2 keeps the glow")
	check(near((gp:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter).Rate, gRow.Rate * gRow.Intensity * T.AuraLowGraphicsRate), "graphics 2: fewer particles")
	check((gp:FindFirstChildOfClass("Highlight") :: Highlight).Enabled == (gRow.Highlight and 2 >= T.AuraOutlineGraphics), "graphics 2 outline per config")
	settings(1, false)
	check(RarityAuras.count() == 0, "graphics 1: no aura")
	for _, m in all do
		check(m:FindFirstChild(NAME) == nil, "graphics 1: nothing left on " .. m.Name)
		unchanged(m, before[m], "graphics 1 " .. m.Name)
	end
	local pooled = RarityAuras.pooled()
	check(pooled >= ON and pooled <= T.AuraMaxCount, "detached auras wait in the pool (" .. pooled .. ")")
	settings(3, false)
	check(RarityAuras.count() == ON and RarityAuras.pooled() == pooled - ON, "graphics 3: auras back from the pool")

	-- Reduced motion: the glow and outline stay, particles fewer and still.
	settings(3, true)
	local rp = auraOf(godly) :: Part
	local re = rp:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	local side = godly:GetExtentsSize()
	local s = math.max(side.X, side.Y, side.Z)
	check(near((rp :: any).Glow.Brightness, gRow.Brightness * gRow.Intensity), "reduced motion keeps the glow")
	check(near(re.Rate, gRow.Rate * gRow.Intensity * T.AuraReducedMotionRate) and re.Enabled == (T.AuraReducedMotionRate > 0), "reduced motion: fewer particles")
	check(near(re.Speed.Max, gRow.Speed * s * T.AuraReducedMotionSpeed, 0.05), "reduced motion: particles slow or still")
	check((rp:FindFirstChildOfClass("Highlight") :: Highlight).Enabled, "reduced motion keeps the outline")
	settings(3, false)
	check(near(re.Speed.Max, gRow.Speed * s, 0.05) and near(re.Rate, gRow.Rate * gRow.Intensity), "motion back")

	-- Rarity change and config switch.
	godly:SetAttribute("Rarity", "Common")
	settle()
	check(auraOf(godly) == nil and godly:FindFirstChild(NAME) == nil, "now Common: aura off")
	godly:SetAttribute("Rarity", "Divine")
	settle()
	check(auraOf(godly) ~= nil and glow(godly).Color == ROWS.Divine.Color, "now Divine: Divine aura")
	godly:SetAttribute("Rarity", "Godly")
	settle()
	ROWS.Common.Enabled = true
	RarityAuras.refresh()
	check(auraOf(common) ~= nil and auraOf(celestialCommon) ~= nil and glow(common).Color == ROWS.Common.Color, "Common switched on in Config: Common auras")
	ROWS.Common.Enabled = false
	RarityAuras.refresh()
	check(auraOf(common) == nil and auraOf(celestialCommon) == nil, "Common off again")
	ROWS.Godly.Enabled = false
	RarityAuras.refresh()
	check(auraOf(godly) == nil, "Godly switched off in Config")
	ROWS.Godly.Enabled = true
	RarityAuras.refresh()
	check(auraOf(godly) ~= nil, "Godly on again")

	-- Caps: only the AuraMaxCount nearest, nothing past the distance limit.
	local row: { Model } = {}
	for i = 1, T.AuraMaxCount + 4 do
		table.insert(row, spawnCreature("Godly", nil, Vector3.new(-30 + 4 * i, 0, -20 - i)))
	end
	settle()
	check(RarityAuras.count() == T.AuraMaxCount, ("capped at %d (%d)"):format(T.AuraMaxCount, RarityAuras.count()))
	local eye = cam.CFrame.Position
	local shownFar, hiddenNear = 0, math.huge
	for _, m in folder:GetChildren() do
		local mm = m :: Model
		local r = ROWS[mm:GetAttribute("Rarity")]
		if r and r.Enabled then
			local d = ((mm:FindFirstChild("Body") :: BasePart).Position - eye).Magnitude -- Body: the largest part, as RarityAuras measures
			if auraOf(mm) then
				shownFar = math.max(shownFar, d)
			else
				hiddenNear = math.min(hiddenNear, d)
			end
		end
	end
	check(shownFar <= hiddenNear, "every aura is nearer than every creature without one")
	-- The check itself allocates at most the one camera CFrame it reads (64 bytes), never per creature.
	local calls = 1000
	local kb = gcinfo()
	for _ = 1, calls do
		RarityAuras.update()
	end
	local perCall = (gcinfo() - kb) * 1024 / calls
	check(perCall < 128, ("the check allocates %.0f bytes per call with %d creatures (limit 128)"):format(perCall, #folder:GetChildren()))
	for _, m in row do
		m:Destroy()
	end
	settle()
	check(RarityAuras.count() == ON, "back to four after the crowd left (" .. RarityAuras.count() .. ")")
	check(RarityAuras.pooled() <= T.AuraMaxCount, "the pool never grows past the cap")

	local edge = spawnCreature("Divine", nil, Vector3.new(0, 0, -(T.AuraMaxDistance - 1)))
	settle()
	check(auraOf(edge) ~= nil, "inside AuraMaxDistance: aura")
	edge:PivotTo(CFrame.new(ORIGIN + Vector3.new(0, 0, -(T.AuraMaxDistance + T.AuraKeepMargin / 2))))
	settle()
	check(auraOf(edge) ~= nil, "just past the limit: kept (no flicker)")
	edge:PivotTo(CFrame.new(ORIGIN + Vector3.new(0, 0, -(T.AuraMaxDistance + T.AuraKeepMargin + 1))))
	settle()
	check(auraOf(edge) == nil and edge:FindFirstChild(NAME) == nil, "past the margin: off")
	edge:PivotTo(CFrame.new(ORIGIN + Vector3.new(0, 0, -(T.AuraMaxDistance + T.AuraKeepMargin / 2))))
	settle()
	check(auraOf(edge) == nil, "coming back inside the margin is not enough: off until inside the limit")
	edge:Destroy()

	-- The carried creature (welded, unanchored, on your own head) counts as distance 0 and its aura joins the weld.
	local char = Players.LocalPlayer.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	check(head ~= nil, "the spec needs a character with a head")
	local holder = Instance.new("Part")
	holder.Name = "AuraSpecCarry"
	holder.Size = Vector3.one
	holder.Transparency = 1
	holder.Massless, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
	holder.CFrame = (head :: BasePart).CFrame * CFrame.new(0, 3.2, 0)
	local carried = CreatureModel.build(byRarity.Divine, nil)
	carried:ScaleTo(0.6)
	carried:PivotTo((head :: BasePart).CFrame * CFrame.new(0, (head :: BasePart).Size.Y / 2 + 0.2, 0))
	for _, d in carried:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			local wc = Instance.new("WeldConstraint")
			wc.Part0, wc.Part1 = head, d
			wc.Parent = d
		end
	end
	carried.Parent = holder
	local hw = Instance.new("WeldConstraint")
	hw.Part0, hw.Part1 = head, holder
	hw.Parent = holder
	local carriedLooks = looks(carried)
	holder.Parent = char
	settle()
	local cp = auraOf(carried)
	check(cp ~= nil, "the creature on your head wears its aura though the camera is 4000 studs away")
	check(not (cp :: Part).Anchored and (cp :: Part).Massless, "unanchored and massless with the welded creature")
	local weld = (cp :: Part):FindFirstChildOfClass("WeldConstraint") :: WeldConstraint
	check(weld ~= nil and weld.Part1 == cp and weld.Part0 ~= nil and weld.Part0:IsDescendantOf(carried), "welded to the creature's root part")
	unchanged(carried, carriedLooks, "carried")
	holder:Destroy()
	settle()
	check(not RarityAuras.tracking(carried) and RarityAuras.count() == ON, "carried creature gone: aura gone")

	-- Late identity: a model parented first and given CreatureId and Rarity afterwards (an import, a client-built model).
	local late = CreatureModel.build(byRarity.Godly, nil)
	local lateId = late:GetAttribute("CreatureId")
	late:SetAttribute("CreatureId", nil)
	late:SetAttribute("Rarity", nil)
	late:PivotTo(CFrame.new(ORIGIN + Vector3.new(-6, 0, -30)))
	late.Parent = folder
	settle()
	check(not RarityAuras.tracking(late) and auraOf(late) == nil, "no CreatureId yet: not a creature")
	late:SetAttribute("Rarity", "Godly")
	late:SetAttribute("CreatureId", lateId)
	settle()
	check(RarityAuras.tracking(late) and auraOf(late) ~= nil and glow(late).Color == ROWS.Godly.Color, "CreatureId set after parenting: aura on")
	late:Destroy()
	local waiting = RarityAuras.waiting()
	local stray = Instance.new("Model")
	stray.Parent = folder
	settle()
	check(RarityAuras.waiting() == waiting + 1, "a model without CreatureId is watched")
	stray:Destroy()
	settle()
	check(RarityAuras.waiting() == waiting and RarityAuras.count() == ON, "the watch ends when it leaves")

	-- Root replaced on a welded (unanchored) creature with its aura on: the aura moves to the new root and keeps following.
	local mount = Instance.new("Part")
	mount.Name = "AuraSpecMount"
	mount.Anchored = true
	mount.Transparency = 1
	mount.CanCollide, mount.CanQuery, mount.CanTouch = false, false, false
	mount.Size = Vector3.one
	mount.CFrame = CFrame.new(ORIGIN + Vector3.new(8, 0, -30))
	mount.Parent = folder
	local welded = CreatureModel.build(byRarity.Divine, nil)
	welded:PivotTo(mount.CFrame)
	local function weldToMount(d: BasePart)
		d.Anchored = false
		local wc = Instance.new("WeldConstraint")
		wc.Part0, wc.Part1 = mount, d
		wc.Parent = d
	end
	for _, d in welded:GetDescendants() do
		if d:IsA("BasePart") then
			weldToMount(d)
		end
	end
	local oldBody = welded:FindFirstChild("Body") :: BasePart
	welded.PrimaryPart = oldBody
	welded.Parent = folder
	settle()
	local wa = auraOf(welded) :: Part
	local wWeld = wa and wa:FindFirstChildOfClass("WeldConstraint") :: WeldConstraint
	check(wa ~= nil and not wa.Anchored and wWeld.Part0 == oldBody, "welded creature: aura welded to its root")
	local newBody = Instance.new("Part")
	newBody.Name = "NewBody"
	newBody.Size = oldBody.Size * 1.5
	newBody.CFrame = oldBody.CFrame
	newBody.CanCollide, newBody.CanQuery, newBody.CanTouch = false, false, false
	weldToMount(newBody)
	newBody.Parent = welded
	welded.PrimaryPart = newBody
	oldBody:Destroy()
	settle()
	local wb = auraOf(welded) :: Part
	local bWeld = wb and wb:FindFirstChildOfClass("WeldConstraint") :: WeldConstraint
	check(wb ~= nil and bWeld.Part0 == newBody and bWeld.Part1 == wb, "root replaced: the aura is welded to the new root")
	local _, wSize = welded:GetBoundingBox()
	check(nearV(wb.Size, wSize * T.AuraFill, 0.05), "and resized to the new bounding box")
	local at0 = wb.Position
	mount.CFrame = mount.CFrame * CFrame.new(0, 3, 0)
	task.wait()
	task.wait()
	check(nearV(wb.Position, at0 + Vector3.new(0, 3, 0), 0.05), "and it still follows the creature")
	welded:Destroy()
	mount:Destroy()
	settle()
	check(RarityAuras.count() == ON, "welded creature gone (" .. RarityAuras.count() .. ")")

	-- Clean-up: a destroyed creature is forgotten; one taken out of the workspace hands its aura back to the pool.
	local poolBefore = RarityAuras.pooled()
	divine.Parent = nil
	settle()
	check(not RarityAuras.tracking(divine) and divine:FindFirstChild(NAME) == nil, "out of the workspace: forgotten, aura removed")
	check(RarityAuras.pooled() == math.min(poolBefore + 1, T.AuraMaxCount), "its aura went back to the pool")
	divine.Parent = folder
	settle()
	check(RarityAuras.tracking(divine) and auraOf(divine) ~= nil, "back in the workspace: aura again")
	godly:Destroy()
	settle()
	check(not RarityAuras.tracking(godly) and RarityAuras.count() == ON - 1, "destroyed: forgotten (" .. RarityAuras.count() .. ")")
	folder:ClearAllChildren()
	settle()
	check(RarityAuras.count() == 0, "every spec creature removed: no aura left")

	-- Auras only ever live inside creature models, never in the spit alley.
	for _, d in workspace:GetDescendants() do
		if d.Name == NAME and d:IsA("BasePart") then
			local m = d.Parent
			check(m ~= nil and m:IsA("Model") and m:GetAttribute("CreatureId") ~= nil, "an aura part sits in a creature model: " .. d:GetFullName())
		end
	end
	local alley = workspace:FindFirstChild("Alley")
	check(alley ~= nil and alley:FindFirstChild(NAME, true) == nil, "nothing added to the alley")
end)

for name, on in savedEnabled do
	ROWS[name].Enabled = on
end
folder:Destroy()
SettingsApply.apply(savedSettings)
cam.CameraType = camType
cam.CFrame = camCFrame
local carry = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChild("AuraSpecCarry")
if carry then
	carry:Destroy()
end
assert(ok, err)
return checks
