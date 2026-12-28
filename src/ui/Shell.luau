-- The window: navigation, notices, and whichever page is open.
local Kit = require("./Kit")
local Theme = require("./Theme")

local Shell = {}
Shell.__index = Shell

local function mark(size: number): Frame
	return Kit.new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundTransparency = 0, BackgroundColor3 = Theme.accent }, {
		Kit.corner(size * 0.28),
		Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.36, 0.58),
			Size = UDim2.fromScale(0.13, 0.34),
			Rotation = -45,
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.onAccent,
		}, { Kit.corner(2) }),
		Kit.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.58, 0.49),
			Size = UDim2.fromScale(0.13, 0.58),
			Rotation = 40,
			BackgroundTransparency = 0,
			BackgroundColor3 = Theme.onAccent,
		}, { Kit.corner(2) }),
	})
end
Shell.mark = mark

-- pages: ordered { { id, label, render, section? } }
function Shell.new(widget: any, context: any, pages: { any })
	local self = setmetatable({ widget = widget, context = context, pages = pages, scroll = {}, connections = {} }, Shell)
	self.root =
		Kit.new("Frame", { Name = "PlayCheck", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = Theme.background, Parent = widget })
	local wide: boolean? = nil
	table.insert(
		self.connections,
		self.root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local now = self.root.AbsoluteSize.X >= Theme.narrow
			if now ~= wide then
				wide = now
				self:render()
			end
		end)
	)
	table.insert(
		self.connections,
		widget:GetPropertyChangedSignal("Enabled"):Connect(function()
			if widget.Enabled then self:render() end
		end)
	)
	self.stopListening = context.store:onChange(function() self:render() end)
	self:render()
	return self
end

function Shell:_navigation(wide: boolean): any
	local store = self.context.store
	local buttons = {}
	for _, page in self.pages do
		local active = store.page == page.id
		local button = Kit.new("TextButton", {
			Name = `Nav {page.id}`,
			Text = page.label,
			TextSize = 15,
			FontFace = if active then Theme.bold else Theme.medium,
			AutoButtonColor = false,
			TextColor3 = if active then Theme.text else Theme.dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			BackgroundTransparency = if active then 0 else 1,
			BackgroundColor3 = Theme.raised,
			Size = if wide then UDim2.new(1, 0, 0, 32) else UDim2.fromOffset(0, 30),
			AutomaticSize = if wide then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
		}, { Kit.corner(6), Kit.new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }) })
		if not active then
			button.MouseEnter:Connect(function() button.TextColor3 = Theme.text end)
			button.MouseLeave:Connect(function() button.TextColor3 = Theme.dim end)
		end
		button.Activated:Connect(function() self.context.go(page.id) end)
		table.insert(buttons, button)
	end
	if wide then
		return Kit.new("Frame", { Name = "Navigation", Size = UDim2.new(0, 168, 1, 0), BackgroundTransparency = 0, BackgroundColor3 = Theme.sidebar }, {
			Kit.column({ gap = 2, pad = 12 }, {
				Kit.row({ gap = 10, pad = { 4, 10 } }, { mark(24), Kit.text(self.context.name, { size = 18, font = Theme.bold }) }),
				table.unpack(buttons),
			}),
		})
	end
	local strip = Kit.new("ScrollingFrame", {
		Name = "Navigation",
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.sidebar,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.X,
	}, { Kit.row({ gap = 2, pad = { 8, 7 }, props = { Size = UDim2.fromScale(0, 0), AutomaticSize = Enum.AutomaticSize.XY } }, buttons) })
	return strip
end

function Shell:_status(): any
	local store = self.context.store
	if store.running then
		local running = store.running
		return Kit.row({ pad = { 14, 9 }, gap = 10, props = { Name = "Running", BackgroundTransparency = 0, BackgroundColor3 = Theme.raised } }, {
			Kit.tag("Working", Theme.info),
			Kit.text(
				running.text .. (if running.sessions and running.sessions > 1 then `, session {running.session} of {running.sessions}` else ""),
				{ size = 14, wrap = "row" }
			),
			Kit.dim("Press Stop in Studio to cancel"),
		})
	elseif store.notice then
		local tone = ({ good = Theme.good, bad = Theme.bad, warn = Theme.warn } :: any)[store.notice.tone] or Theme.info
		-- Laid out by hand: wrapped text in a flexible row does not grow taller.
		return Kit.new(
			"Frame",
			{ Name = "Notice", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, BackgroundColor3 = Theme.raised },
			{
				Kit.new(
					"UIPadding",
					{ PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }
				),
				Kit.new("UISizeConstraint", { MinSize = Vector2.new(0, 38) }),
				Kit.new(
					"Frame",
					{ Position = UDim2.fromOffset(0, 9), Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 0, BackgroundColor3 = tone },
					{ Kit.corner(4) }
				),
				Kit.new(
					"Frame",
					{ Position = UDim2.fromOffset(18, 5), Size = UDim2.new(1, -100, 0, 0), AutomaticSize = Enum.AutomaticSize.Y },
					{ Kit.text(store.notice.text, { size = 14, wrap = true }) }
				),
				Kit.new(
					"Frame",
					{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.XY },
					{ Kit.button("Dismiss", function() store:notify(nil) end, { small = true, style = "quiet" }) }
				),
			}
		)
	end
	return nil
end

function Shell:render()
	if not self.widget.Enabled then return end
	local store = self.context.store
	if self.body and self.shown then self.scroll[self.shown] = self.body.CanvasPosition end
	self.root:ClearAllChildren()
	local wide = self.root.AbsoluteSize.X >= Theme.narrow
	self.context.wide = wide
	local page = self.pages[1]
	for _, candidate in self.pages do
		if candidate.id == store.page then page = candidate end
	end
	self.shown = page.id

	local content = {}
	local ok, problem = pcall(function() content = page.render(self.context) end)
	if not ok then
		warn(`3MD PlayCheck could not draw the {page.label} page: {problem}`)
		content = { Kit.empty("This page could not be drawn", `{problem}\n\nYour tests and history are safe. Please report this with the text above.`) }
	end
	local body = Kit.new("ScrollingFrame", {
		Name = "Page",
		Size = UDim2.fromScale(1, 0),
		fill = true,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Theme.neutral,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, { Kit.column({ gap = 14, pad = if wide then { 24, 20 } else { 14, 14 } }, content) })
	self.body = body

	local main = Kit.new("Frame", {
		Name = "Main",
		Position = if wide then UDim2.fromOffset(168, 0) else UDim2.new(),
		Size = if wide then UDim2.new(1, -168, 1, 0) else UDim2.fromScale(1, 1),
	}, {
		Kit.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
		if wide then false else self:_navigation(false),
		self:_status() or false,
		body,
	})
	if wide then self:_navigation(true).Parent = self.root end
	main.Parent = self.root
	if self.scroll[page.id] then task.defer(function() body.CanvasPosition = self.scroll[page.id] end) end
end

function Shell:destroy()
	for _, connection in self.connections do
		connection:Disconnect()
	end
	self.stopListening()
	self.root:Destroy()
end

return Shell
