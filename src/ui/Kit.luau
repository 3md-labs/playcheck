-- Small building blocks for the interface. Each returns a finished instance;
-- children are laid out in the order they are given.
local Status = require("../core/Status")
local Theme = require("./Theme")

local Kit = {}

function Kit.new(class: string, props: { [string]: any }?, children: { any }?): any
	local instance = Instance.new(class) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
		instance.BackgroundTransparency = 1
	end
	for name, value in props or {} do
		if name ~= "fill" and name ~= "Parent" then instance[name] = value end
	end
	if props and props.fill then
		local flex = Instance.new("UIFlexItem")
		flex.FlexMode = Enum.UIFlexMode.Fill
		flex.Parent = instance
	end
	local order = 0
	for _, child in children or {} do
		if child then
			order += 1
			if child:IsA("GuiObject") then child.LayoutOrder = order end
			child.Parent = instance
		end
	end
	if props and props.Parent then instance.Parent = props.Parent end
	return instance
end

local new = Kit.new

local function corner(radius: number) return new("UICorner", { CornerRadius = UDim.new(0, radius) }) end
Kit.corner = corner

local function padding(value: any)
	local x, y = if type(value) == "table" then value[1] else value, if type(value) == "table" then value[2] else value
	return new("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y), PaddingBottom = UDim.new(0, y) })
end

local function merge(base: { [string]: any }, extra: { [string]: any }?): { [string]: any }
	for key, value in extra or {} do
		base[key] = value
	end
	return base
end

local function with(first: { any }, rest: { any }): { any }
	for _, item in rest do
		if item then table.insert(first, item) end
	end
	return first
end

function Kit.column(options: { [string]: any }, children: { any }): Frame
	local props = merge({ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y }, options.props)
	return new(
		"Frame",
		props,
		with({
			new("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, options.gap or 8),
				HorizontalAlignment = options.align or Enum.HorizontalAlignment.Left,
			}),
			options.pad and padding(options.pad) or nil,
		}, children)
	)
end

function Kit.row(options: { [string]: any }, children: { any }): Frame
	local props = merge({ Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y }, options.props)
	return new(
		"Frame",
		props,
		with({
			new("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, options.gap or 8),
				VerticalAlignment = options.align or Enum.VerticalAlignment.Center,
				Wraps = options.wraps == true,
				HorizontalAlignment = options.justify or Enum.HorizontalAlignment.Left,
			}),
			options.pad and padding(options.pad) or nil,
		}, children)
	)
end

-- options: size, color, font, wrap (fills the row and wraps), copy (selectable)
function Kit.text(value: any, options: { [string]: any }?): any
	local o = options or {}
	if o.wrap == "row" then
		-- Wrapped text only gets the right height inside a frame that has a width.
		local inner = table.clone(o)
		inner.wrap = true
		return Kit.column({ gap = 0, props = { Size = UDim2.fromScale(0, 0), fill = true } }, { Kit.text(value, inner) })
	end
	local props = {
		Text = tostring(value),
		TextSize = o.size or 15,
		TextColor3 = o.color or Theme.text,
		FontFace = o.font or Theme.font,
		TextXAlignment = o.align or Enum.TextXAlignment.Left,
		TextWrapped = o.wrap ~= nil,
		LineHeight = 1.1,
	} :: { [string]: any }
	if o.wrap then
		props.Size, props.AutomaticSize = UDim2.fromScale(1, 0), Enum.AutomaticSize.Y
	else
		props.AutomaticSize = Enum.AutomaticSize.XY
	end
	if o.cut then
		props.TextWrapped, props.TextTruncate, props.AutomaticSize = false, Enum.TextTruncate.AtEnd, Enum.AutomaticSize.None
		props.Size, props.fill = UDim2.fromOffset(0, (o.size or 15) + 5), true
	end
	if o.copy then
		props.ClearTextOnFocus, props.TextEditable, props.MultiLine = false, false, true
		return new("TextBox", props)
	end
	return new("TextLabel", props)
end

function Kit.dim(value: any, options: { [string]: any }?): any return Kit.text(value, merge({ color = Theme.dim, size = 14 }, options)) end

function Kit.heading(value: string, trailing: { any }?): Frame
	return Kit.row({ gap = 8, props = { Name = "Heading" } }, with({ Kit.text(value, { size = 17, font = Theme.bold, wrap = "row" }) }, trailing or {}))
end

local STYLES = {
	primary = { Theme.accent, Theme.accentHover, Theme.onAccent },
	normal = { Theme.raised, Theme.hover, Theme.text },
	danger = { Theme.raised, Theme.hover, Theme.bad },
	quiet = { Theme.card, Theme.raised, Theme.dim },
	chosen = { Theme.hover, Theme.hover, Theme.text },
}

-- options: style, disabled, small, name
function Kit.button(label: string, callback: () -> (), options: { [string]: any }?): TextButton
	local o = options or {}
	local style = STYLES[o.style or "normal"]
	local button = new("TextButton", {
		Name = o.name or label,
		Text = label,
		TextSize = if o.small then 14 else 15,
		FontFace = Theme.medium,
		AutoButtonColor = false,
		TextColor3 = if o.disabled then Theme.neutral else style[3],
		BackgroundColor3 = if o.disabled then Theme.card else style[1],
		BackgroundTransparency = 0,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, if o.small then 26 else 32),
		Active = not o.disabled,
		Selectable = not o.disabled,
	}, { corner(6), padding({ if o.small then 10 else 14, 0 }) })
	if not o.disabled then
		button.MouseEnter:Connect(function() button.BackgroundColor3 = style[2] end)
		button.MouseLeave:Connect(function() button.BackgroundColor3 = style[1] end)
		button.Activated:Connect(callback)
	end
	return button
end

function Kit.card(children: { any }, options: { [string]: any }?): Frame
	local o = options or {}
	return Kit.column(
		{ gap = o.gap or 8, pad = o.pad or 14, props = { BackgroundTransparency = 0, BackgroundColor3 = Theme.card } },
		with({ corner(8) }, children)
	)
end

-- Colour is never the only signal: every status also carries its word.
function Kit.status(status: string): Frame return Kit.tag(Status.LABELS[status] or status, Theme.status[status] or Theme.neutral) end

function Kit.tag(label: string, color: Color3?): Frame
	return Kit.row({ gap = 6, props = { Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X } }, {
		new("Frame", { Size = UDim2.fromOffset(8, 8), BackgroundTransparency = 0, BackgroundColor3 = color or Theme.neutral }, { corner(4) }),
		Kit.text(label, { size = 14, color = color or Theme.dim, font = Theme.medium }),
	})
end

function Kit.checkbox(on: boolean, callback: (boolean) -> (), name: string?): TextButton
	local button = new("TextButton", {
		Name = name or "Checkbox",
		Text = if on then "✓" else "",
		TextSize = 14,
		FontFace = Theme.bold,
		TextColor3 = Theme.onAccent,
		AutoButtonColor = false,
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 0,
		BackgroundColor3 = if on then Theme.accent else Theme.raised,
	}, { corner(5), new("UIStroke", { Color = if on then Theme.accent else Theme.neutral, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) })
	button.Activated:Connect(function() callback(not on) end)
	return button
end

-- options: width, placeholder, live (calls back on every change), lines, name
function Kit.input(value: string, callback: (string) -> (), options: { [string]: any }?): TextBox
	local o = options or {}
	local stroke = new("UIStroke", { Color = Theme.line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local box = new("TextBox", {
		Name = o.name or "Input",
		Text = value,
		PlaceholderText = o.placeholder or "",
		PlaceholderColor3 = Theme.neutral,
		ClearTextOnFocus = false,
		TextSize = 15,
		FontFace = if o.mono then Theme.mono else Theme.font,
		TextColor3 = Theme.text,
		BackgroundColor3 = Theme.background,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = if o.lines then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center,
		MultiLine = o.lines ~= nil,
		TextWrapped = o.lines ~= nil,
		Size = if o.width then UDim2.fromOffset(o.width, 32) else UDim2.new(if o.fill then 0 else 1, 0, 0, if o.lines then o.lines * 18 + 14 else 32),
		fill = o.fill,
	}, { corner(6), padding({ 10, if o.lines then 7 else 0 }), stroke })
	box.Focused:Connect(function() stroke.Color = Theme.accent end)
	box.FocusLost:Connect(function()
		stroke.Color = Theme.line
		if box.Text ~= value then callback(box.Text) end
	end)
	return box
end

-- A row of choices where one is active. choices: { { id, label } }
function Kit.choice(choices: { { any } }, current: any, callback: (any) -> ()): Frame
	local buttons = {}
	for _, choice in choices do
		table.insert(
			buttons,
			Kit.button(
				choice[2],
				function() callback(choice[1]) end,
				{ small = true, style = if choice[1] == current then "chosen" else "quiet", name = `Choice {choice[1]}` }
			)
		)
	end
	return Kit.row({ gap = 4, wraps = true }, buttons)
end

-- parts: { { value, color } }
function Kit.bar(parts: { { any } }, height: number?): Frame
	local total = 0
	for _, part in parts do
		total += part[1]
	end
	local segments = {}
	for _, part in parts do
		if part[1] > 0 then
			table.insert(
				segments,
				new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundTransparency = 0, BackgroundColor3 = part[2] }, {
					corner(3),
					new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Custom, GrowRatio = part[1] / total, ShrinkRatio = 0 }),
				})
			)
		end
	end
	return new(
		"Frame",
		{ Size = UDim2.new(1, 0, 0, height or 8) },
		with({
			new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }),
		}, segments)
	)
end

function Kit.line(): Frame return new("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = Theme.line }) end

function Kit.empty(title: string, message: string, buttons: { any }?): Frame
	return Kit.column({ gap = 8, pad = { 0, 24 } }, {
		Kit.text(title, { size = 19, font = Theme.bold, wrap = true }),
		Kit.dim(message, { size = 15, wrap = true }),
		buttons and Kit.row({ gap = 8, wraps = true, pad = { 0, 6 } }, buttons) or nil,
	})
end

-- A label on the left and a control on the right.
function Kit.field(label: string, help: string?, control: any): Frame
	return Kit.row({ gap = 14, align = if help then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Center }, {
		Kit.column({ gap = 2, props = { Size = UDim2.fromScale(0, 0), fill = true } }, {
			Kit.text(label, { font = Theme.medium, wrap = true }),
			help and Kit.dim(help, { wrap = true }) or nil,
		}),
		control,
	})
end

-- A clickable row that can hold any children.
function Kit.item(children: { any }, callback: (() -> ())?, options: { [string]: any }?): TextButton
	local o = options or {}
	local button = new(
		"TextButton",
		{
			Name = o.name or "Item",
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = if o.open then Theme.raised else Theme.card,
			BackgroundTransparency = 0,
			Active = callback ~= nil,
			Selectable = callback ~= nil,
		},
		with({
			corner(6),
			padding(o.pad or { 10, 7 }),
			new("UIListLayout", {
				SortOrder = Enum.SortOrder.LayoutOrder,
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 10),
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
		}, children)
	)
	if callback then
		button.MouseEnter:Connect(function() button.BackgroundColor3 = Theme.raised end)
		button.MouseLeave:Connect(function() button.BackgroundColor3 = if o.open then Theme.raised else Theme.card end)
		button.Activated:Connect(callback)
	end
	return button
end

return Kit
