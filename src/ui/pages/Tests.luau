local Kit = require("../Kit")
local Planner = require("../../core/Planner")
local Theme = require("../Theme")

local MODES = { { "any", "All" }, { "server", "Server" }, { "play", "One player" }, { "multiplayer", "Multiplayer" } }
local LIMIT = 200

return {
	id = "Tests",
	label = "Tests",
	render = function(context: any): { any }
		local store, ui = context.store, context.ui
		local busy = store.running ~= nil
		local catalog = store.catalog
		if not catalog then
			return {
				Kit.empty("Look for tests", "3MD PlayCheck starts a short Run session to load your test files, then lists them here.", {
					Kit.button("Scan for tests", function() context.scan() end, { style = "primary", disabled = busy }),
					Kit.button("Add a test", function() context.go("Create") end),
				}),
			}
		elseif #catalog.tests == 0 and #catalog.problems == 0 then
			return {
				Kit.empty("No tests yet", "Add a starter file, change it to fit your game, then run it.", {
					Kit.button("Add a test", function() context.go("Create") end, { style = "primary" }),
					Kit.button("Scan again", function() context.scan() end, { disabled = busy }),
				}),
			}
		end
		local latest = store:latestResults()
		local shown = Planner.filter(catalog.tests, { text = ui.search, mode = if ui.mode and ui.mode ~= "any" then ui.mode else nil, tag = ui.tag })
		local count = 0
		for _ in store.selected do
			count += 1
		end
		local out = {
			Kit.row({ gap = 8, wraps = true }, {
				Kit.button(
					if count > 0 then `Run {count} selected` else "Run all tests",
					function() context.run(if count > 0 then table.clone(store.selected) else nil) end,
					{ style = "primary", disabled = busy, name = "Run" }
				),
				count > 0 and Kit.button("Clear selection", function()
					table.clear(store.selected)
					store:changed()
				end) or false,
				Kit.button("Scan for changes", function() context.scan() end, { disabled = busy }),
			}),
			Kit.input(ui.search or "", function(text)
				ui.search = text
				store:changed()
			end, { placeholder = "Search by name, suite or category, then press Enter", name = "Search" }),
			Kit.choice(MODES, ui.mode or "any", function(id)
				ui.mode = id
				store:changed()
			end),
		} :: { any }

		local tags, seen = { { false, "Any category" } }, {}
		for _, test in catalog.tests do
			for _, tag in test.tags do
				if not seen[tag] then
					seen[tag] = true
					table.insert(tags, { tag, tag })
				end
			end
		end
		if #tags > 1 then table.insert(
			out,
			Kit.choice(tags, ui.tag or false, function(id)
				ui.tag = id or nil
				store:changed()
			end)
		) end
		for _, problem in catalog.problems do
			table.insert(
				out,
				Kit.card({
					Kit.tag("Configuration problem", Theme.warn),
					Kit.text(problem.message, { wrap = true, copy = true }),
					problem.file and Kit.row({ gap = 8 }, {
						Kit.dim(problem.file, { wrap = "row" }),
						Kit.button("Open file", function() context.openSource(problem.file .. ":1") end, { small = true }),
					}) or false,
				})
			)
		end
		if #shown == 0 then table.insert(out, Kit.dim("No tests match these filters.", { size = 15 })) end

		local suites, order = {}, {}
		for index, test in shown do
			if index > (ui.testLimit or LIMIT) then break end
			if not suites[test.suite] then
				suites[test.suite] = {}
				table.insert(order, test.suite)
			end
			table.insert(suites[test.suite], test)
		end
		for _, suite in order do
			local tests = suites[suite]
			local all = true
			for _, test in tests do
				all = all and store.selected[test.id] == true
			end
			local rows = {
				Kit.row({ gap = 10, pad = { 10, 2 } }, {
					Kit.checkbox(all, function(on)
						for _, test in tests do
							store.selected[test.id] = on or nil
						end
						store:changed()
					end, `Select {suite}`),
					Kit.text(suite, { size = 16, font = Theme.bold, wrap = "row" }),
					Kit.button("Run suite", function()
						local ids = {}
						for _, test in catalog.tests do
							if test.suite == suite then ids[test.id] = true end
						end
						context.run(ids)
					end, { small = true, disabled = busy, name = `Run suite {suite}` }),
				}),
			} :: { any }
			for _, test in tests do
				local result = latest[test.id]
				local mode = if test.mode == "multiplayer" then `{test.players} players` elseif test.mode == "play" then "1 player" else "Server"
				table.insert(
					rows,
					Kit.item({
						Kit.checkbox(store.selected[test.id] == true, function(on)
							store.selected[test.id] = on or nil
							store:changed()
						end, `Select {test.id}`),
						Kit.text(test.name, { cut = true }),
						context.wide and Kit.dim(mode) or false,
						test.skip and Kit.status("skipped") or if result then Kit.status(result.status) else Kit.dim("Not run"),
					}, function()
						store.selected[test.id] = not store.selected[test.id] or nil
						store:changed()
					end, { name = test.id })
				)
			end
			table.insert(out, Kit.card(rows, { gap = 2, pad = { 6, 10 } }))
		end
		if #shown > (ui.testLimit or LIMIT) then
			table.insert(
				out,
				Kit.button(`Show {math.min(LIMIT, #shown - (ui.testLimit or LIMIT))} more`, function()
					ui.testLimit = (ui.testLimit or LIMIT) + LIMIT
					store:changed()
				end)
			)
		end
		return out
	end,
}
