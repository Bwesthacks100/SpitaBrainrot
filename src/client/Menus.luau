--!strict
-- Menu registry: one menu open at a time, a way out for every input device, and the list of rail
-- buttons (each menu says whether it is available; unavailable ones are not drawn at all).
--  * mouse/touch: the panel's X or the rail button again
--  * gamepad: B (or Backspace on a keyboard); the first button is selected on open so the d-pad works
--  * opening hands controller focus to the menu, closing returns it to gameplay (SelectedObject = nil)

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")

local Sfx = require(script.Parent:WaitForChild("Sfx"))

local Menus = {}

export type Menu = { id: string, frame: GuiObject, onOpen: (() -> ())?, onClose: (() -> ())? }
export type RailButton = { id: string, side: string, label: string, icon: string, order: number, available: () -> boolean, badge: (() -> number)? }

local menus: { [string]: Menu } = {}
local buttons: { RailButton } = {}
local current: string? = nil
local listeners: { () -> () } = {}
local CLOSE = "SpitCloseMenu"

local function notify()
	for _, fn in listeners do
		fn()
	end
end

function Menus.onChange(fn: () -> ())
	table.insert(listeners, fn)
end

-- A rail badge count may have changed; the rail is redrawn only when a count really differs.
function Menus.badgesChanged()
	notify()
end

function Menus.register(id: string, frame: GuiObject, onOpen: (() -> ())?, onClose: (() -> ())?)
	menus[id] = { id = id, frame = frame, onOpen = onOpen, onClose = onClose }
end

function Menus.registerButton(b: RailButton)
	table.insert(buttons, b)
	table.sort(buttons, function(x, y)
		return x.order < y.order
	end)
	notify()
end

function Menus.buttons(side: string): { RailButton }
	local out = {}
	for _, b in buttons do
		if b.side == side and b.available() then
			table.insert(out, b)
		end
	end
	return out
end

function Menus.current(): string?
	return current
end

function Menus.close()
	local id = current
	if not id then
		return
	end
	current = nil
	local m = menus[id]
	if m then
		m.frame.Visible = false
		if m.onClose then
			m.onClose()
		end
	end
	ContextActionService:UnbindAction(CLOSE)
	Sfx.play("Close")
	GuiService.SelectedObject = nil -- controller focus goes back to gameplay
	notify()
end

local function firstButton(frame: GuiObject): GuiButton?
	for _, d in frame:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible and d.Selectable and d.Name ~= "Close" then
			return d
		end
	end
	local x = frame:FindFirstChild("Close")
	return if x and x:IsA("GuiButton") then x else nil
end

function Menus.open(id: string)
	local m = menus[id]
	if not m then
		return
	end
	if current == id then
		return
	end
	if current then
		Menus.close()
	end
	current = id
	m.frame.Visible = true
	Sfx.play("Open")
	if m.onOpen then
		m.onOpen()
	end
	ContextActionService:BindActionAtPriority(CLOSE, function(_, state)
		if state == Enum.UserInputState.Begin then
			Menus.close()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB, Enum.KeyCode.Backspace)
	task.defer(function()
		if current == id then
			GuiService.SelectedObject = firstButton(m.frame)
		end
	end)
	notify()
end

function Menus.toggle(id: string)
	if current == id then
		Menus.close()
	else
		Menus.open(id)
	end
end

return Menus
