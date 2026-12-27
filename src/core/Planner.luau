--!strict
-- Splits the chosen tests into the fewest Studio sessions that respect each
-- test's mode, player count and isolation.
local Planner = {}

local MODE_ORDER = { server = 1, play = 2, multiplayer = 3 }

export type Session = { mode: string, players: number, tests: { string }, timeout: number }

function Planner.plan(tests: { any }, config: { [string]: any }): { Session }
	local sessions: { Session } = {}
	local shared: { [string]: Session } = {}
	for _, test: any in tests do
		local key = `{test.mode}:{test.players}`
		local session: Session? = if test.isolate then nil else shared[key]
		if not session then
			local created: Session = { mode = test.mode, players = test.players, tests = {}, timeout = 0 }
			table.insert(sessions, created)
			if not test.isolate then shared[key] = created end
			session = created
		end
		local current = session :: Session
		table.insert(current.tests, test.id)
		-- Room for every attempt, plus cleanup, before the watchdog steps in.
		if not test.skip then
			local attempts = 1 + (test.retries or config.defaultRetries or 0)
			current.timeout += ((test.timeout or config.defaultTimeout) + 20) * attempts
		end
	end
	for _, session in sessions do
		-- Studio start-up, players joining, and suite setup.
		session.timeout += 60 + 15 * session.players + (config.defaultTimeout :: number)
	end
	table.sort(sessions, function(a: Session, b: Session): boolean
		if a.mode ~= b.mode then
			return (MODE_ORDER :: any)[a.mode] < (MODE_ORDER :: any)[b.mode]
		elseif a.players ~= b.players then
			return a.players < b.players
		end
		return a.tests[1] < b.tests[1]
	end)
	return sessions
end

-- filter: { ids?, suites?, tags?, mode?, text?, status? = {id -> status} }
function Planner.filter(tests: { any }, filter: any): { any }
	local chosen = {}
	local text = if filter.text and filter.text ~= "" then string.lower(filter.text) else nil
	for _, test in tests do
		local keep = true
		if filter.ids and not filter.ids[test.id] then keep = false end
		if filter.suite and test.suite ~= filter.suite then keep = false end
		if filter.mode and test.mode ~= filter.mode then keep = false end
		if filter.tag and not table.find(test.tags, filter.tag) then keep = false end
		if text and not string.find(string.lower(test.id .. " " .. table.concat(test.tags, " ")), text, 1, true) then keep = false end
		if keep then table.insert(chosen, test) end
	end
	return chosen
end

return Planner
