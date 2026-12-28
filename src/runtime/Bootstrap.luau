-- Entry point inside a test session. 3MD PlayCheck turns this source into a Script
-- when it injects the runtime. It does nothing in any other kind of session.
local RunService = game:GetService("RunService")
local StudioTestService = game:GetService("StudioTestService")

if not RunService:IsStudio() or not RunService:IsServer() then return end
local ok, args = pcall(StudioTestService.GetTestArgs, StudioTestService)
if not ok or type(args) ~= "table" or args.playcheck ~= 1 then return end

local ended = false
local function finish(result: any)
	if not ended then
		ended = true
		-- Studio refuses some values. A refused result must still end the session.
		local sent, reason = pcall(StudioTestService.EndTest, StudioTestService, result)
		if not sent then
			StudioTestService:EndTest({
				playcheck = 1,
				sessionId = args.sessionId,
				tests = {},
				infrastructure = { { message = `Studio would not return the results: {tostring(reason)}` } },
			})
		end
	end
end

local server: any = nil
-- The watchdog ends the session even if everything below breaks, so Studio is
-- never left stuck in a playtest.
task.delay(args.timeout or 300, function()
	if ended then return end
	local result = { playcheck = 1, sessionId = args.sessionId, tests = {}, infrastructure = {} }
	if server then
		local fine, partial = pcall(server.partial)
		if fine and partial then result = partial end
	end
	table.insert(
		result.infrastructure,
		{ message = `The session went over its {args.timeout} s limit and was ended. Tests that had not finished are marked canceled.` }
	)
	finish(result)
end)

local loaded, problem = xpcall(function()
	if args.addon then
		-- Another kind of session, handled by a module an edition packaged with the runtime.
		finish(require(script.Parent:FindFirstChild(args.addon)).run(args, script.Parent))
		return
	end
	server = require("./runtime/Server")
	finish(server.run(args, script.Parent))
end, function(err) return `{tostring(err)}\n{debug.traceback(nil, 2)}` end)
if not loaded then
	finish({ playcheck = 1, sessionId = args.sessionId, tests = {}, infrastructure = { { message = `The 3MD PlayCheck runtime stopped: {problem}` } } })
end
