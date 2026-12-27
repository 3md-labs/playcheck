-- Uses the assertion and step added by the example extension.
return function(pc)
	pc.suite("Mood", { mode = "server", tags = { "extension" } }, function(suite)
		suite:test("the house stays dim", function(t) t.check.darkerThan(3) end)
		suite:scenario({
			playcheckScenario = 1,
			name = "night falls",
			mode = "server",
			steps = { { action = "setTimeOfDay", hour = 1 }, { action = "property", target = "Lighting", name = "ClockTime", equals = 1 } },
		})
	end)
end
