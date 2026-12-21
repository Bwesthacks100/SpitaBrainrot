--!strict
-- Settings screen: independent music, effects, motion, shake and graphics controls plus a way to
-- replay the first-run guide. Volumes and graphics use -/+ steppers (they work with touch, mouse
-- and a controller alike); every change is applied here at once and saved through UiRequest.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local SettingsLogic = require(Shared:WaitForChild("SettingsLogic"))
local ClientState = require(script.Parent:WaitForChild("ClientState"))
local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))
local SettingsApply = require(script.Parent:WaitForChild("SettingsApply"))

local SettingsMenu = {}

local GRAPHICS = { "Low", "Medium", "High" }
local values: { [string]: TextLabel } = {}
local frame: Frame

local function current(key: string): any
	local v = ClientState.settings[key]
	if v == nil then
		return SettingsLogic.keys[key].default
	end
	return v
end

function SettingsMenu.set(key: string, value: any)
	local ok = SettingsLogic.validate(key, value)
	if ok == nil then
		return
	end
	local s = table.clone(ClientState.settings)
	s[key] = ok
	SettingsApply.apply(s)
	Remotes.get("UiRequest"):FireServer("setting", key, ok)
	SettingsMenu.refresh()
end
local set = SettingsMenu.set

local function show(key: string): string
	local spec = SettingsLogic.keys[key]
	local v = current(key)
	if spec.kind == "bool" then
		return if v then "ON" else "OFF"
	elseif spec.kind == "volume" then
		return ("%d%%"):format(math.floor(v * 100 + 0.5))
	end
	return GRAPHICS[v] or tostring(v)
end

function SettingsMenu.refresh()
	for key, t in values do
		t.Text = show(key)
	end
end

function SettingsMenu.build(onReplay: () -> ())
	local f = UiKit.panel("Settings", "Settings", function()
		Menus.close()
	end)
	frame = f
	local list = UiKit.scroller(f, 52, 8)
	for i, key in SettingsLogic.order do
		local spec = SettingsLogic.keys[key]
		local row = Instance.new("Frame")
		row.BackgroundColor3 = UiKit.colors.row
		row.Size = UDim2.new(1, -8, 0, 0)
		UiKit.tall(row, 48, 12)
		row.LayoutOrder = i
		row.Parent = list
		local c = Instance.new("UICorner")
		c.Parent = row
		local name = UiKit.label(row, UDim2.new(0.42, 0, 1, 0), UDim2.fromOffset(10, 0), 18)
		name.Text = spec.label
		name.TextXAlignment = Enum.TextXAlignment.Left
		local t = UiKit.label(row, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.54, 0, 0, 0), 18)
		t.TextColor3 = UiKit.colors.money
		values[key] = t
		local function step(dir: number)
			if spec.kind == "bool" then
				set(key, not current(key))
			elseif spec.kind == "volume" then
				set(key, math.clamp(current(key) + dir * 0.1, 0, 1))
			else
				set(key, current(key) + dir)
			end
		end
		if spec.kind == "bool" then
			local b = UiKit.button(row, "Toggle", UDim2.new(0.3, -8, 1, -8), UiKit.colors.info, function()
				step(1)
			end)
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, -6, 0.5, 0)
		else
			local minus = UiKit.button(row, "-", UDim2.new(0.12, 0, 1, -8), UiKit.colors.bad, function()
				step(-1)
			end)
			minus.Position = UDim2.new(0.42, -4, 0, 4)
			local plus = UiKit.button(row, "+", UDim2.new(0.12, 0, 1, -8), UiKit.colors.good, function()
				step(1)
			end)
			plus.AnchorPoint = Vector2.new(1, 0)
			plus.Position = UDim2.new(1, -6, 0, 4)
		end
	end
	local replay = UiKit.button(list, "Replay the first-run guide", UDim2.new(1, -8, 0, 0), UiKit.colors.warn, function()
		Menus.close()
		onReplay()
	end)
	UiKit.tall(replay, 48, 12)
	replay.LayoutOrder = 100
	SettingsMenu.refresh()
	Menus.register("settings", f, SettingsMenu.refresh)
	Menus.registerButton({ id = "settings", side = "right", label = "Settings", icon = "⚙", order = 10, available = function()
		return true
	end })
end

return SettingsMenu
