--!strict
-- Small pure helpers shared by the plugin and the in-session runtime.
local Util = {}

local MAX_DEPTH = 6

-- Turns any value into short, readable text for reports. Never errors.
function Util.describe(value: any, depth: number?): string
	local level = depth or 0
	local kind = typeof(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind == "Instance" then
		local ok, name = pcall(function() return `{value.ClassName} {value:GetFullName()}` end)
		return if ok then name else "Instance"
	elseif kind == "table" then
		if level >= 3 then return "{...}" end
		local parts = {}
		local count = 0
		for _, key in Util.sortedKeys(value) do
			count += 1
			if count > 12 then
				table.insert(parts, "...")
				break
			end
			local text = Util.describe(value[key], level + 1)
			if type(key) == "number" then
				table.insert(parts, text)
			else
				table.insert(parts, `{tostring(key)} = {text}`)
			end
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

-- Keys in a stable order: numbers first, then everything else by text.
function Util.sortedKeys(value: { [any]: any }): { any }
	local keys = {}
	for key in pairs(value) do
		table.insert(keys, key)
	end
	table.sort(keys, function(a: any, b: any): boolean
		local aNumber, bNumber = type(a) == "number", type(b) == "number"
		if aNumber and bNumber then
			return (a :: number) < (b :: number)
		elseif aNumber ~= bNumber then
			return aNumber
		end
		return tostring(a) < tostring(b)
	end)
	return keys
end

function Util.deepEqual(a: any, b: any, seen: { [any]: any }?): boolean
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then
		return a ~= a and b ~= b -- two NaNs count as equal
	end
	local visited = seen or {}
	if visited[a] == b then return true end
	visited[a] = b
	for key, item in pairs(a) do
		if not Util.deepEqual(item, b[key], visited) then return false end
	end
	for key in pairs(b) do
		if a[key] == nil then return false end
	end
	return true
end

function Util.copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in pairs(value) do
		result[key] = Util.copy(item)
	end
	return result
end

-- Returns a new table holding `base` overlaid with `extra`. Nested maps merge.
function Util.merge(base: { [any]: any }, extra: { [any]: any }?): { [any]: any }
	local result = Util.copy(base)
	for key, item in pairs(extra or {}) do
		if type(item) == "table" and type(result[key]) == "table" and #item == 0 and #result[key] == 0 then
			result[key] = Util.merge(result[key], item)
		else
			result[key] = Util.copy(item)
		end
	end
	return result
end

function Util.truncate(text: string, limit: number): string
	if #text <= limit then return text end
	return string.sub(text, 1, limit) .. `... ({#text - limit} more characters)`
end

-- Makes a value safe to send between data models and to JSON.
function Util.sanitize(value: any, depth: number?): any
	local level = depth or 0
	local kind = typeof(value)
	if kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then return tostring(value) end
		return value
	elseif kind == "string" or kind == "boolean" or kind == "nil" then
		return value
	elseif kind ~= "table" then
		return Util.describe(value)
	elseif level >= MAX_DEPTH then
		return "{...}"
	end
	local isArray = #value > 0
	local result: { [any]: any } = {}
	for key, item in pairs(value) do
		result[if isArray and type(key) == "number" then key else tostring(key)] = Util.sanitize(item, level + 1)
	end
	return result
end

local SECRET_WORDS = { "password", "passwd", "secret", "token", "api_key", "apikey", "api%-key", "authorization", "cookie" }

-- Replaces real usernames in messages, so a shared report does not name the
-- tester. Test names and file paths are left alone because they are identifiers.
local IDENTIFIERS = { id = true, suite = true, name = true, file = true, tags = true, mode = true, status = true }
function Util.anonymize(value: any, names: { [string]: string }): any
	if type(value) == "string" then
		for name, replacement in names do
			value = string.gsub(value, `%f[%w_]{name}%f[^%w_]`, replacement)
		end
	elseif type(value) == "table" then
		for key, item in value do
			if not IDENTIFIERS[key] then value[key] = Util.anonymize(item, names) end
		end
	end
	return value
end

-- Best-effort removal of credentials from log text. It cannot recognise every
-- secret, so documentation tells people to review exports before sharing them.
function Util.redact(text: string): string
	local result = text
	result = string.gsub(result, "_|WARNING:%-DO%-NOT%-SHARE%-THIS[^%s\"']*", "[redacted]")
	result = string.gsub(result, "[Bb]earer%s+[%w%-%._~%+/=]+", "Bearer [redacted]")
	result = string.gsub(result, "sk%-[%w%-_]+", function(match) return if #match >= 20 then "[redacted]" else match end)
	result = string.gsub(result, "gh[pousr]_%w+", "[redacted]")
	result = string.gsub(result, "https://discord[%w%.]*/api/webhooks/[%w%-_/]+", "[redacted]")
	for _, word in SECRET_WORDS do
		local pattern = ""
		local index = 1
		while index <= #word do
			local char = string.sub(word, index, index)
			if char == "%" then
				pattern ..= string.sub(word, index, index + 1)
				index += 2
			elseif string.match(char, "%a") then
				pattern ..= `[{string.upper(char)}{char}]`
				index += 1
			else
				pattern ..= char
				index += 1
			end
		end
		result = string.gsub(
			result,
			`({pattern}["']?%s*[=:]%s*["']?)([^%s"',;}]+)`,
			function(prefix: any, secret: any)
				if secret == "[redacted]" or secret == "Bearer" then return prefix .. secret end
				return prefix .. "[redacted]"
			end :: any
		)
	end
	return result
end

function Util.percentile(samples: { number }, fraction: number): number
	if #samples == 0 then return 0 end
	local sorted = table.clone(samples)
	table.sort(sorted)
	return sorted[math.clamp(math.ceil(#sorted * fraction), 1, #sorted)]
end

function Util.contains(list: { any }?, item: any): boolean return list ~= nil and table.find(list, item) ~= nil end

function Util.formatDuration(seconds: number): string
	if seconds < 1 then
		return string.format("%d ms", math.round(seconds * 1000))
	elseif seconds < 60 then
		return string.format("%.1f s", seconds)
	end
	return string.format("%d m %02d s", seconds // 60, math.floor(seconds % 60))
end

return Util
