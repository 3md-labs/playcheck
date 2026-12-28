# Architecture

3MD PlayCheck is one Studio plugin with no server and no required companion.

```
Open place (edit mode)                    Test session (Run, Play or multiplayer)

 ui/ ──── plugin/App                       PlayCheckRuntime (ServerScriptService)
            │                                Bootstrap ── watchdog
            ├─ Store    settings, history    Server ───── loads tests, runs them
            ├─ Project  the only code that     ├─ core/Runner    retries, timeouts, cleanup
            │           edits the place        ├─ Context        the `t` object
            └─ Engine ── core/Planner          ├─ Collector, Metrics
                 │                             └─ ClientBridge ⇄ Agent on every client
                 └─ Session ── StudioTestService ──► arguments
                               ◄──────────────────── results, through EndTest
```

## Folders

| Folder | Purpose | Uses Roblox objects |
|---|---|---|
| `src/core` | Test registry, runner, planner, assertions, scenarios, reports, comparison, settings | No. Tested outside Studio. |
| `src/reporting` | Markdown and HTML | No |
| `src/runtime` | Everything that runs inside a session | Yes |
| `src/plugin` | Window state, storage, launching, exports | Yes |
| `src/ui` | Interface toolkit and pages | Yes |

## A run, step by step

1. `Engine` compares a fingerprint of the test files with the last scan. If they differ, it scans first.
2. `Planner` groups the chosen tests into the fewest sessions for their mode, player count and isolation.
3. `Session` starts each one with `StudioTestService` and passes the test names and settings as arguments.
4. The runtime gets into the session, as described below. `Bootstrap` checks the arguments and starts a watchdog.
5. `Server` waits for the players, loads the test files, and runs the tests. Progress is an attribute that the progress window reads.
6. `EndTest` returns the results. `Engine` joins the sessions into one `Report`, and `Store` saves it.

## Decisions

**Tests are loaded in a session, never in the open place.** Requiring project code while editing would run it with plugin permissions and could change the place. A scan costs a few seconds and avoids both.

**The runtime is not installed into the project.** In Run and Play sessions, Studio loads plugins inside the session too. That copy adds the runtime, so the open place is untouched. A multiplayer session runs in separate processes without that copy, so the runtime is added to the open place as the session starts and removed about four seconds later. It has a tag, so anything left by a crash is removed the next time the plugin starts.

**Each test starts with `task.defer`.** Studio stops a script that never yields by ending its whole call stack. A test on a stack of its own cannot take the runner with it.

**The watchdog is separate from the runner.** If everything else breaks, the session still ends and partial results come back.

**Assertions have a fixed argument count.** That makes the optional label unambiguous, and allows a clear message when someone writes `t.check:equal`.

**Results are plain data.** History, exports, comparison and Pro all read the same report. Usernames are replaced in the session, and secrets are hidden when the report is built, so nothing later has to remember to.

**Saved values are compressed Base64 text.** Studio's plugin settings drop keys that contain dots and mishandle some characters in values. `Store` writes a value and reads it back to be sure.

**JSON is encoded by our own code.** `HttpService` does not keep a stable key order, which would make reports impossible to compare.

## Editions

`plugin/App.start(plugin, root, options)` is the only seam. An edition may add pages and add runtime modules ("addons"). 3MD PlayCheck Pro is a separate, private repository that builds on this one through that seam. Nothing here checks for a licence or refers to Pro code. If both editions are installed, only the one that started a session takes part in it.

## Adding things

- **An assertion:** add it to `core/Assertions.luau` with a test in `tests/unit/engine.test.luau`, then run `node scripts/build-reference.mjs`.
- **A scenario step:** describe it in `core/StepSchema.luau` and implement it in `runtime/Actions.luau`.
- **A page:** add a module to `ui/pages` and list it in `plugin/App.luau`.
