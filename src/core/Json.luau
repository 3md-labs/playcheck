--!strict
-- Pure JSON encoder/decoder. HttpService's encoder does not order keys, which
-- makes exported reports noisy in version control; this one is deterministic.
local Json = {}

local ESCAPES: { [string]: string } = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\b"] = "\\b",
	["\f"] = "\\f",
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
}

local function quote(text: any): any
	return '"' .. string.gsub(text, '[%c"\\]', function(char) return ESCAPES[char] or string.format("\\u%04x", string.byte(char) :: number) end :: any) .. '"'
end

local function encodeValue(value: any, indent: any, current: any, seen: { [any]: boolean }): any
	local kind = type(value)
	if value == nil then
		return "null"
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then error("JSON cannot represent NaN or infinity") end
		if value == math.floor(value) and math.abs(value) < 2 ^ 53 then return string.format("%d", value) end
		return string.format("%.14g", value)
	elseif kind == "string" then
		return quote(value)
	elseif kind ~= "table" then
		error(`JSON cannot represent a {kind}`)
	end
	if seen[value] then error("JSON cannot represent a table that contains itself") end
	seen[value] = true
	local inner: any = if indent then current .. indent else ""
	local open: any = if indent then "\n" .. inner else ""
	local close: any = if indent then "\n" .. current else ""
	local parts: { any } = {}
	local result: any
	local isArray = #value > 0
	if isArray then
		for index = 1, #value do
			table.insert(parts, encodeValue(value[index], indent, inner, seen))
		end
		result = "[" .. open .. table.concat(parts, "," .. open) .. close .. "]"
	else
		local keys = {}
		for key in pairs(value) do
			table.insert(keys, tostring(key))
		end
		table.sort(keys)
		for _, key in keys do
			local item = value[key]
			if item == nil then item = value[tonumber(key) :: any] end
			local separator: any = if indent then ": " else ":"
			table.insert(parts, quote(key) .. separator .. encodeValue(item, indent, inner, seen))
		end
		-- An empty Luau table has no array/object distinction; use [].
		result = if #parts == 0 then "[]" else "{" .. open .. table.concat(parts, "," .. open) .. close .. "}"
	end
	seen[value] = nil
	return result
end

function Json.encode(value: any, pretty: boolean?): string return encodeValue(value, if pretty then "  " else nil, "", {}) end

local UNESCAPES: { [string]: string } = {
	['"'] = '"',
	["\\"] = "\\",
	["/"] = "/",
	b = "\b",
	f = "\f",
	n = "\n",
	r = "\r",
	t = "\t",
}

function Json.decode(source: string): any
	local position = 1

	local function fail(message: string): never error(`Invalid JSON at character {position}: {message}`, 0) end
	local function skip() position = (string.find(source, "[^ \t\r\n]", position)) or #source + 1 end

	local parseValue: (number) -> any

	local function parseString(): string
		position += 1
		local parts = {}
		while true do
			local stop = string.find(source, '["\\%c]', position)
			if not stop then fail("unterminated string") end
			local at = stop :: number
			table.insert(parts, string.sub(source, position, at - 1))
			local char = string.sub(source, at, at)
			if char == '"' then
				position = at + 1
				return table.concat(parts)
			elseif char ~= "\\" then
				position = at
				fail("control character in string")
			end
			local escape = string.sub(source, at + 1, at + 1)
			if escape == "u" then
				local hex = string.match(source, "^%x%x%x%x", at + 2)
				if not hex then
					position = at
					fail("bad unicode escape")
				end
				local code = tonumber(hex :: string, 16) :: number
				position = at + 6
				if code >= 0xD800 and code <= 0xDBFF then
					local low = string.match(source, "^\\u(%x%x%x%x)", position)
					local lowCode = if low then tonumber(low, 16) :: number else 0
					if lowCode < 0xDC00 or lowCode > 0xDFFF then fail("unpaired surrogate") end
					code = 0x10000 + (code - 0xD800) * 0x400 + (lowCode - 0xDC00)
					position += 6
				end
				table.insert(parts, utf8.char(code))
			else
				local plain = UNESCAPES[escape]
				if not plain then
					position = at
					fail("bad escape")
				end
				table.insert(parts, plain)
				position = at + 2
			end
		end
	end

	function parseValue(depth: number): any
		if depth > 100 then fail("nested too deeply") end
		skip()
		local char = string.sub(source, position, position)
		if char == "{" then
			local result = {}
			position += 1
			skip()
			if string.sub(source, position, position) == "}" then
				position += 1
				return result
			end
			while true do
				skip()
				if string.sub(source, position, position) ~= '"' then fail("expected a key") end
				local key = parseString()
				skip()
				if string.sub(source, position, position) ~= ":" then fail("expected ':'") end
				position += 1
				(result :: any)[key] = parseValue(depth + 1)
				skip()
				local after = string.sub(source, position, position)
				position += 1
				if after == "}" then
					return result
				elseif after ~= "," then
					position -= 1
					fail("expected ',' or '}'")
				end
			end
		elseif char == "[" then
			local result: { any } = {}
			local index = 0
			position += 1
			skip()
			if string.sub(source, position, position) == "]" then
				position += 1
				return result
			end
			while true do
				index += 1
				result[index] = parseValue(depth + 1)
				skip()
				local after = string.sub(source, position, position)
				position += 1
				if after == "]" then
					return result
				elseif after ~= "," then
					position -= 1
					fail("expected ',' or ']'")
				end
			end
		elseif char == '"' then
			return parseString()
		end
		for word, value in { ["true"] = true, ["false"] = false } :: { [string]: any } do
			if string.sub(source, position, position + #word - 1) == word then
				position += #word
				return value
			end
		end
		if string.sub(source, position, position + 3) == "null" then
			position += 4
			return nil
		end
		local number = string.match(source, "^-?%d+%.?%d*[eE]?[+-]?%d*", position)
		local parsed = if number then tonumber(number) else nil
		if not parsed then fail("unexpected text") end
		position += #(number :: string)
		return parsed
	end

	local result = parseValue(0)
	skip()
	if position <= #source then fail("extra text after the value") end
	return result
end

return Json
