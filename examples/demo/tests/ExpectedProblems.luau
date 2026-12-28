-- These tests go wrong on purpose, so you can see how 3MD PlayCheck reports each
-- kind of problem. Everything in this file is SUPPOSED to be reported.
return function(pc)
	pc.suite("Expected problems", { mode = "server", tags = { "expected-problem" } }, function(suite)
		suite:test(
			"FAILS: the door is not purple",
			function(t) t.check.property("Workspace.Demo.Door", "Color", Color3.fromRGB(120, 40, 200), "The door should be purple") end
		)

		suite:test("TIMES OUT: waits for something that never happens", function(t)
			t.check.eventually(function() return workspace.Demo:FindFirstChild("Dragon") ~= nil end, 60, "A dragon should arrive")
		end, { timeout = 2 })

		suite:test("SKIPPED: the boat is not built yet", { skip = "The boat is not built yet" }, function() end)

		suite:test("ERRORS: needs an adapter nobody registered", function(t) t:adapter("boat", "speed") end)

		suite:test("ERRORS: the test itself has a bug", function()
			local missing: any = nil
			print(missing.name)
		end)

		suite:test("FAILS: a game script errors while it runs", { failOnRuntimeErrors = true }, function()
			warn("This warning is part of the demo")
			task.spawn(function() error("This game script error is part of the demo") end)
			task.wait(0.1)
		end)

		local attempts = 0
		suite:test("FLAKY: passes on the second attempt", { retries = 2 }, function(t)
			attempts += 1
			t.check.equal(attempts, 2, "Only the second attempt works")
		end)
	end)
end
