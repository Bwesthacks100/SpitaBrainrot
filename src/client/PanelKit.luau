--!strict
-- A tabbed, data-driven menu on top of UiKit and Menus: a tab strip, one scrolling list and rows made
-- of text plus buttons. Social, Events and Store describe their rows; this builds them. Every button
-- is named "<row key>|<label>" so a rebuild can hand controller focus back to the same button.

local GuiService = game:GetService("GuiService")

local UiKit = require(script.Parent:WaitForChild("UiKit"))
local Menus = require(script.Parent:WaitForChild("Menus"))

local PanelKit = {}

local C = UiKit.colors

export type Tab = { id: string, label: string }
export type ButtonSpec = { label: string, color: Color3?, fn: () -> (), disabled: boolean? }
export type RowSpec = { text: string, sub: string?, color: Color3?, buttons: { ButtonSpec }?, icon: string?, subLines: number? }
export type Panel = {
	id: string, frame: Frame, list: ScrollingFrame, tab: string, tabs: { Tab }, status: TextLabel,
	setTab: (Panel, string) -> (), refresh: (Panel) -> (), setStatus: (Panel, string) -> (),
}

local counter = 0

local function clear(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

-- A heading line.
function PanelKit.heading(list: ScrollingFrame, text: string)
	counter += 1
	local t = UiKit.label(list, UDim2.new(1, -8, 0, 28), UDim2.new(), 18)
	t.Text = text
	t.TextColor3 = C.title
	t.TextXAlignment = Enum.TextXAlignment.Left
	t.LayoutOrder = counter
end

-- A row: text (and an optional second line) on the left, buttons on the right.
function PanelKit.row(list: ScrollingFrame, key: string, spec: RowSpec)
	counter += 1
	local row = Instance.new("Frame")
	row.Name = key
	row.BackgroundColor3 = spec.color or C.row
	row.Size = UDim2.new(1, -8, 0, 0)
	row.LayoutOrder = counter
	row.Parent = list
	local extraLines = math.max(0, (spec.subLines or 1) - 1)
	UiKit.tall(row, (if spec.sub then 62 else 48) + extraLines * 18, 12)
	local corner = Instance.new("UICorner")
	corner.Parent = row
	local buttons = spec.buttons or {}
	local reserve = #buttons * 104 + (if #buttons > 0 then 8 else 0)
	local text = UiKit.label(row, UDim2.new(1, -(reserve + 14), if spec.sub then 0.55 else 1, 0), UDim2.fromOffset(10, 0), 17)
	text.Text = (if spec.icon then spec.icon .. " " else "") .. spec.text
	text.TextXAlignment = Enum.TextXAlignment.Left
	if spec.sub then
		text.Position = UDim2.fromOffset(10, 2)
		local titleH, subY, subH = 0.55, 0.58, 0.4 -- one line of detail
		if extraLines > 0 then
			titleH, subY, subH = 0.3, 0.32, 0.66 -- two lines of detail
		end
		text.Size = UDim2.new(1, -(reserve + 14), titleH, 0)
		local sub = UiKit.label(row, UDim2.new(1, -(reserve + 14), subH, 0), UDim2.new(0, 10, subY, 0), 14)
		sub.Text = spec.sub
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.TextColor3 = Color3.fromRGB(200, 200, 220)
	end
	for i, b in buttons do
		local btn = UiKit.button(row, b.label, UDim2.new(0, 98, 1, -8), if b.disabled then C.bad else (b.color or C.info), b.fn)
		btn.Name = key .. "|" .. b.label
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -6 - (#buttons - i) * 104, 0.5, 0)
		btn.Active = not b.disabled
		btn.AutoButtonColor = not b.disabled
	end
end

-- Rebuilds `list` with `build`, keeping the scroll position and the focused button (by name).
function PanelKit.rebuild(list: ScrollingFrame, build: () -> ())
	local sel = GuiService.SelectedObject
	local keep = if sel and sel:IsDescendantOf(list) then sel.Name else nil
	local pos = list.CanvasPosition
	clear(list)
	counter = 0
	build()
	list.CanvasPosition = pos
	if keep then
		local b = list:FindFirstChild(keep, true)
		if b and b:IsA("GuiButton") then
			GuiService.SelectedObject = b
		elseif GuiService.SelectedObject == nil then
			GuiService.SelectedObject = list:FindFirstChildWhichIsA("GuiButton", true)
		end
	end
end

-- `render(tabId, list, panel)` fills the list for the current tab. `onOpen` runs when the menu opens.
function PanelKit.create(id: string, title: string, tabs: { Tab }, render: (string, ScrollingFrame, Panel) -> (), onOpen: (() -> ())?): Panel
	local frame = UiKit.panel(id, title, function()
		Menus.close()
	end)
	local list = UiKit.scroller(frame, 0, 8)
	local strip = Instance.new("Frame")
	strip.Name = "Tabs"
	strip.BackgroundTransparency = 1
	strip.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = strip
	local status = UiKit.label(frame, UDim2.new(1, -24, 0, 22), UDim2.new(0, 12, 1, -28), 14)
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.TextColor3 = Color3.fromRGB(200, 200, 220)
	status.Text = ""
	local panel: Panel = {
		id = id, frame = frame, list = list, tab = tabs[1].id, tabs = tabs, status = status,
		setTab = function(self, t)
			self.tab = t
			self:refresh()
		end,
		refresh = function(self)
			PanelKit.rebuild(list, function()
				render(self.tab, list, self)
			end)
			for _, b in strip:GetChildren() do
				if b:IsA("TextButton") then
					b.BackgroundColor3 = if b.Name == "Tab_" .. self.tab then C.warn else C.info
				end
			end
		end,
		setStatus = function(_, text)
			status.Text = text
		end,
	}
	for i, t in tabs do
		-- tabs share the strip equally (scale width), so any number of them fits any panel width
		local b = UiKit.button(strip, t.label, UDim2.new(1 / #tabs, -4, 1, 0), C.info, function()
			panel:setTab(t.id)
		end)
		b.Name = "Tab_" .. t.id
		b.LayoutOrder = i
	end
	local function fit()
		local h = UiKit.headerHeight()
		local tabH = UiKit.touch() + 2
		strip.Position = UDim2.fromOffset(8, h)
		strip.Size = UDim2.new(1, -16, 0, tabH)
		list.Position = UDim2.new(0, 6, 0, h + tabH + 6)
		list.Size = UDim2.new(1, -12, 1, -(h + tabH + 6 + 34))
	end
	fit()
	UiKit.onLayout(fit, frame)
	Menus.register(id, frame, function()
		if onOpen then
			onOpen()
		end
		panel:refresh()
	end)
	return panel
end

return PanelKit
