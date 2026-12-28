-- The window shown while a 3MD PlayCheck session is running.
local HttpService = game:GetService("HttpService")

local Kit = require("./Kit")
local Theme = require("./Theme")

local Running = {}

function Running.show(widget: any, runtime: Folder, session: any)
	local root = Kit.new(
		"Frame",
		{ Name = "PlayCheckRunning", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = Theme.background, Parent = widget }
	)
	local canceling = false
	local function render()
		local ok, progress = pcall(HttpService.JSONDecode, HttpService, runtime:GetAttribute("Progress") or "{}")
		progress = if ok then progress else {}
		root:ClearAllChildren()
		local total, done, failed = progress.total or #(session.tests or {}), progress.done or 0, progress.failed or 0
		local discover = session.kind == "discover"
		Kit.new("Frame", { Size = UDim2.fromScale(1, 1), Parent = root }, {
			Kit.column({ gap = 12, pad = 24 }, {
				Kit.text(
					if canceling
						then "Stopping"
						elseif discover then "Scanning for tests"
						elseif progress.phase == "finishing" then "Collecting results"
						elseif progress.phase == "running" then "Running tests"
						else "Starting the session",
					{ size = 22, font = Theme.bold, wrap = true }
				),
				if discover then false else Kit.bar({ { done - failed, Theme.good }, { failed, Theme.bad }, { math.max(total - done, 0), Theme.raised } }, 10),
				if discover then false else Kit.text(`{done} of {total} finished{if failed > 0 then `, {failed} need attention` else ""}`),
				progress.current and Kit.dim(progress.current, { wrap = true }) or false,
				(session.sessions or 1) > 1 and Kit.dim(`Session {session.session} of {session.sessions}`) or false,
				if discover or canceling
					then false
					else Kit.button("Stop this run", function()
						canceling = true
						runtime:SetAttribute("Cancel", true)
						render()
					end, { style = "danger" }),
			}),
		})
	end
	runtime:GetAttributeChangedSignal("Progress"):Connect(render)
	render()
end

return Running
