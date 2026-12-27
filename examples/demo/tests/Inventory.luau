local Setup = require("./Support/Setup")

return function(pc)
	pc.suite("Inventory", { tags = { "gameplay" } }, function(suite)
		suite:beforeEach(function(t) Setup.Inventory.clear(t:player()) end)

		suite:test("picking up the lantern adds it", function(t)
			t:prompt("Workspace.Demo.Lantern")
			t:expectItem("Lantern")
			t.check.property("Workspace.Demo.Lantern.Prompt", "Enabled", false)
		end)

		suite:test("respects the item limit", function(t)
			local player = t:player()
			for index = 1, Setup.Inventory.LIMIT do
				t.check.isTrue(Setup.Inventory.give(player, `Item{index}`))
			end
			t.check.isFalse(Setup.Inventory.give(player, "OneTooMany"), "The bag should be full")
		end)

		-- A mock store keeps this test away from real player data.
		suite:test("saves and loads without real data", function(t)
			local player = t:player()
			local store = pc.mockStore()
			Setup.Inventory.give(player, "Key")
			t.check.isTrue(Setup.Inventory.save(player, store))
			Setup.Inventory.clear(player)
			Setup.Inventory.load(player, store)
			t.check.isTrue(Setup.Inventory.has(player, "Key"))
			store:failNext("SetAsync")
			t.check.isFalse(Setup.Inventory.save(player, store), "An outage should be reported, not thrown")
		end)
	end)
end
