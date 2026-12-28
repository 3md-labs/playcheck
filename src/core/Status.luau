--!strict
-- The outcome vocabulary used everywhere: engine, reports and interface.
local Status = {}

Status.PASSED = "passed" -- finished and every check held
Status.FAILED = "failed" -- at least one check did not hold
Status.ERRORED = "errored" -- the test itself threw or was set up wrongly
Status.TIMED_OUT = "timedOut" -- ran longer than its limit and was stopped
Status.SKIPPED = "skipped" -- deliberately not run
Status.CANCELED = "canceled" -- the session ended before it could finish

Status.ORDER = { "failed", "errored", "timedOut", "canceled", "skipped", "passed" }

Status.LABELS = {
	passed = "Passed",
	failed = "Failed",
	errored = "Errored",
	timedOut = "Timed out",
	skipped = "Skipped",
	canceled = "Canceled",
} :: { [string]: string }

-- Kinds explain where a problem came from, so a broken test is never
-- presented as a broken game.
Status.KINDS = {
	assertion = "Check failed",
	exception = "Test threw an error",
	runtime = "Game script error",
	timeout = "Time limit reached",
	configuration = "Configuration problem",
	infrastructure = "3MD PlayCheck or Studio problem",
	cleanup = "Cleanup failed",
} :: { [string]: string }

function Status.isBad(status: string): boolean return status == "failed" or status == "errored" or status == "timedOut" end

return Status
