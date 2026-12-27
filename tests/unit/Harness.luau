--!strict
-- Minimal harness for the pure modules, run with the standalone Luau CLI.
local Harness = { passed = 0, failed = 0 }

function Harness.test(name: string, body: () -> ())
	local ok, err = xpcall(body, function(problem) return `{tostring(problem)}\n{debug.traceback(nil, 2)}` end)
	if ok then
		Harness.passed += 1
	else
		Harness.failed += 1
		print(`FAIL  {name}\n{err}`)
	end
end

function Harness.eq(actual: any, expected: any, label: string?)
	if actual ~= expected then error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2) end
end

-- A deterministic clock and thread scheduler. Waiting costs no real time.
function Harness.scheduler(): any
	local now = 0
	local sleeping: { any } = {}
	local scheduler: any = {}
	function scheduler.clock() return now end
	function scheduler.wait(seconds: number?)
		table.insert(sleeping, { thread = coroutine.running(), at = now + math.max(seconds or 0, 1 / 60) })
		coroutine.yield()
	end
	local function resume(thread: thread)
		local ok, err = coroutine.resume(thread)
		if not ok then error(err, 0) end
	end
	function scheduler.spawn(callback: () -> ()): thread
		local thread = coroutine.create(callback)
		resume(thread)
		return thread
	end
	function scheduler.cancel(thread: thread)
		for index = #sleeping, 1, -1 do
			if sleeping[index].thread == thread then table.remove(sleeping, index) end
		end
		coroutine.close(thread)
	end
	function scheduler.drive(callback: () -> ())
		local main = scheduler.spawn(callback)
		local steps = 0
		while coroutine.status(main) ~= "dead" do
			steps += 1
			assert(steps < 1e6 and #sleeping > 0, "the scheduler is stuck")
			table.sort(sleeping, function(a: any, b: any) return a.at < b.at end)
			local item = table.remove(sleeping, 1) :: any
			now = math.max(now, item.at)
			resume(item.thread)
		end
	end
	return scheduler
end

function Harness.finish()
	print(`{Harness.passed} passed, {Harness.failed} failed`)
	if Harness.failed > 0 then error("Unit tests failed", 0) end
end

return Harness
