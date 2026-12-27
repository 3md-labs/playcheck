-- One palette for the whole interface. Text pairs meet WCAG AA contrast on
-- every surface they are used on.
local function hex(value: string): Color3 return Color3.fromHex(value) end

local Theme = {
	background = hex("14171c"),
	sidebar = hex("101317"),
	card = hex("1c2027"),
	raised = hex("282e38"),
	hover = hex("343c49"),
	line = hex("303743"),
	text = hex("e8ebf0"),
	dim = hex("a2abba"),
	accent = hex("93a7ff"),
	accentHover = hex("b0bfff"),
	onAccent = hex("10142a"),
	good = hex("4cc987"),
	bad = hex("ff8a80"),
	warn = hex("f2b45c"),
	info = hex("7cb8ee"),
	neutral = hex("8892a2"),
	font = Font.fromEnum(Enum.Font.BuilderSans),
	medium = Font.fromEnum(Enum.Font.BuilderSansMedium),
	bold = Font.fromEnum(Enum.Font.BuilderSansBold),
	mono = Font.fromEnum(Enum.Font.RobotoMono),
	narrow = 620, -- below this width the sidebar becomes a strip of tabs
}

Theme.status = {
	passed = Theme.good,
	failed = Theme.bad,
	errored = Theme.bad,
	timedOut = Theme.warn,
	skipped = Theme.neutral,
	canceled = Theme.neutral,
	empty = Theme.neutral,
}

return Theme
