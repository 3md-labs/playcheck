--!strict
-- Compares two reports of the same project and classifies every difference.
local Status = require("./Status")

local Compare = {}

-- A test must slow down by both of these before it counts as a change; short
-- tests vary a lot between runs.
Compare.SLOWER_RATIO = 1.5
Compare.SLOWER_SECONDS = 1

-- Metrics where a larger number is better; for all others smaller is better.
local HIGHER_IS_BETTER = { clientFps = true }

local function index(list: { any }, key: (any) -> string): { [string]: any }
	local result = {}
	for _, item in list do
		result[key(item)] = item
	end
	return result
end

local function errorKey(entry: any): string
	-- Numbers often hold line offsets, ids or timings that differ between runs.
	return `{entry.context or "?"}|{entry.level or "error"}|{(string.gsub(entry.message or "", "%d+", "#"))}`
end

-- `before` is the older run. Tests that were not executed in one of the runs
-- are listed as such and never reported as regressions or fixes.
function Compare.reports(before: any, after: any): any
	local result: any = {
		before = { runId = before.runId, label = before.label, startedAt = before.startedAt },
		after = { runId = after.runId, label = after.label, startedAt = after.startedAt },
		regressions = {},
		fixed = {},
		stillFailing = {},
		added = {},
		removed = {},
		notRun = {},
		newlySkipped = {},
		slower = {},
		faster = {},
		newErrors = {},
		resolvedErrors = {},
		performance = {},
		unchanged = 0,
	}
	local old = index(before.tests, function(test) return test.id end)
	local new = index(after.tests, function(test) return test.id end)

	for _, test in after.tests do
		local previous = old[test.id]
		if not previous then
			table.insert(result.added, { id = test.id, status = test.status })
			continue
		end
		local change = {
			id = test.id,
			before = previous.status,
			after = test.status,
			message = if test.failures and test.failures[1] then test.failures[1].message else nil,
		}
		if Status.isBad(test.status) then
			if previous.status == "passed" then
				table.insert(result.regressions, change)
			elseif Status.isBad(previous.status) then
				table.insert(result.stillFailing, change)
			else
				-- It was skipped or canceled before, so there is nothing to regress from.
				table.insert(result.added, { id = test.id, status = test.status, previously = previous.status })
			end
		elseif test.status == "passed" then
			if Status.isBad(previous.status) then
				table.insert(result.fixed, change)
			else
				result.unchanged += 1
			end
			local was, now = previous.duration or 0, test.duration or 0
			if previous.status == "passed" and math.abs(now - was) >= Compare.SLOWER_SECONDS then
				if now >= was * Compare.SLOWER_RATIO then
					table.insert(result.slower, { id = test.id, before = was, after = now })
				elseif was >= now * Compare.SLOWER_RATIO then
					table.insert(result.faster, { id = test.id, before = was, after = now })
				end
			end
		elseif test.status == "skipped" and previous.status ~= "skipped" then
			table.insert(result.newlySkipped, change)
		elseif test.status == "canceled" then
			table.insert(result.notRun, change)
		else
			result.unchanged += 1
		end
	end
	for _, test in before.tests do
		if not new[test.id] then
			-- A partial run says nothing about tests nobody asked it to run.
			local known = after.knownTests
			if known and table.find(known, test.id) then
				table.insert(result.notRun, { id = test.id, before = test.status, after = "notRun" })
			else
				table.insert(result.removed, { id = test.id, status = test.status })
			end
		end
	end

	local oldErrors, newErrors = index(before.runtimeErrors or {}, errorKey), index(after.runtimeErrors or {}, errorKey)
	for key, entry in newErrors do
		if not oldErrors[key] then table.insert(result.newErrors, entry) end
	end
	for key, entry in oldErrors do
		if not newErrors[key] then table.insert(result.resolvedErrors, entry) end
	end
	for _, list in { result.newErrors, result.resolvedErrors } do
		table.sort(list, function(a: any, b: any) return tostring(a.message) < tostring(b.message) end)
	end

	-- Performance is only comparable between sessions of the same shape.
	local function metricKey(metric: any): string return `{metric.session}|{metric.context}|{metric.id}` end
	local oldMetrics = index(before.performance or {}, metricKey)
	for _, metric in after.performance or {} do
		local previous = oldMetrics[metricKey(metric)]
		if previous and type(previous.value) == "number" and previous.value > 0 and type(metric.value) == "number" then
			local change = (metric.value - previous.value) / previous.value
			if math.abs(change) >= 0.2 then
				local better = (change > 0) == (HIGHER_IS_BETTER[metric.id] == true)
				table.insert(result.performance, {
					id = metric.id,
					label = metric.label,
					unit = metric.unit,
					context = metric.context,
					session = metric.session,
					before = previous.value,
					after = metric.value,
					change = change,
					better = better,
				})
			end
		end
	end
	result.verdict = if #result.regressions > 0
		then "regressed"
		elseif #result.newErrors > 0 then "newErrors"
		elseif #result.fixed > 0 then "improved"
		else "same"
	return result
end

return Compare
