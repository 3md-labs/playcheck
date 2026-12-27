-- An in-memory stand-in for a DataStore, so persistence tests never touch real
-- player data. Pass it to your save code in place of the real store.
local MockStore = {}
MockStore.__index = MockStore

local function copy(value: any): any
	if type(value) ~= "table" then return value end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end

function MockStore.new(initial: { [string]: any }?) return setmetatable({ data = copy(initial or {}), calls = {}, failures = {} }, MockStore) end

-- Makes the next `count` calls to `method` raise an error, like an outage.
function MockStore:failNext(method: string, count: number?, message: string?)
	self.failures[method] = { count = count or 1, message = message or "502: simulated data store failure" }
end

function MockStore:_begin(method: string, key: string)
	table.insert(self.calls, { method = method, key = key })
	local failure = self.failures[method]
	if failure and failure.count > 0 then
		failure.count -= 1
		error(failure.message, 0)
	end
end

function MockStore:GetAsync(key: string): any
	self:_begin("GetAsync", key)
	return copy(self.data[key])
end

function MockStore:SetAsync(key: string, value: any)
	self:_begin("SetAsync", key)
	self.data[key] = copy(value)
end

function MockStore:UpdateAsync(key: string, transform: (any) -> any): any
	self:_begin("UpdateAsync", key)
	local value = transform(copy(self.data[key]))
	if value ~= nil then -- returning nil cancels the write, as in the real API
		self.data[key] = copy(value)
	end
	return copy(value)
end

function MockStore:IncrementAsync(key: string, amount: number?): number
	self:_begin("IncrementAsync", key)
	self.data[key] = (self.data[key] or 0) + (amount or 1)
	return self.data[key]
end

function MockStore:RemoveAsync(key: string): any
	self:_begin("RemoveAsync", key)
	local old = self.data[key]
	self.data[key] = nil
	return old
end

return MockStore
