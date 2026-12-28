# Test API

Paths, targets and players appear throughout:

- **target:** an Instance, or a path such as `"Workspace.Door"`.
- **player:** a number counting from 1, or a Player. Leave it out for player 1.
- **timeout:** seconds. Leave it out for the default.

## `pc`, given to every test file

| Call | Purpose |
|---|---|
| `pc.suite(name, options?, define)` | Groups tests. Options are defaults for its tests. |
| `pc.scenario(scenario)` | Adds one scenario. |
| `pc.adapter(name, functions)` | Tells 3MD PlayCheck how to read your game: `objectives`, `story`, `inventory`, or a name of your own. |
| `pc.checkpoint(id, setup)` | Prepares the game so a test can start in the middle. |
| `pc.assertion(name, definition)` | Adds a check. See [extensions](../extensions.md). |
| `pc.action(name, definition)` | Adds a scenario step. |
| `pc.mockStore(initial?)` | An in-memory data store with `GetAsync`, `SetAsync`, `UpdateAsync`, `IncrementAsync`, `RemoveAsync`, plus `failNext(method, count?, message?)`, `data` and `calls`. |
| `pc.version`, `pc.apiVersion` | The running version. |

## `suite`

| Call | Purpose |
|---|---|
| `suite:test(name, options?, body)` | Adds a test. |
| `suite:scenario(scenario)` | Adds a scenario to this suite. |
| `suite:beforeAll(fn)`, `suite:afterAll(fn)` | Once for the suite in each session. |
| `suite:beforeEach(fn)`, `suite:afterEach(fn)` | Around every attempt at every test. |

If `beforeAll` fails, the suite's tests are marked errored and do not run. `afterEach` and cleanups always run, with 10 seconds each.

### Options

| Option | Type | Meaning |
|---|---|---|
| `mode` | `"server"`, `"play"`, `"multiplayer"` | Default `"play"`. |
| `players` | 1 to 8 | For multiplayer. Default 2. |
| `tags` | list of text | Categories. Suite and test tags are combined. |
| `timeout` | seconds | Default from Settings. |
| `retries` | 0 to 10 | Extra attempts after a failure. |
| `isolate` | true/false | Run in a session of its own. |
| `skip` | true or a reason | Do not run. |
| `failOnRuntimeErrors` | true/false | Any game script error during the test fails it. |

## `t`, given to every test

### Checking

| Call | Purpose |
|---|---|
| `t.check.name(...)` | Records a failure and continues. Returns true or false. |
| `t.require.name(...)` | Records a failure and stops the test. |
| `t:fail(message)` | Fails and stops. |
| `t:skip(reason?)` | Skips the rest. |
| `t:log(text)` | Adds a line to the test's log. |
| `t:waitFor(label, fn, timeout?)` | Waits until `fn` returns something and returns it. Fails after the timeout (5). |

All assertions are in the [generated reference](generated.md#assertions).

### The world

| Call | Purpose |
|---|---|
| `t:get(target)` | The object, or a failure that stops the test. |
| `t:find(target)` | The object or nil. |
| `t:setProperty(target, name, value)` | Changes it and puts it back afterwards. |
| `t:setAttribute(target, name, value)` | The same for an attribute. |
| `t:track(instance)` | Destroys the instance afterwards. Returns it. |
| `t:cleanup(fn)` | Runs afterwards, newest first, even if the test failed. |
| `t:hasPath(from, to, agent?)` | Whether Roblox pathfinding finds a route. |
| `t.random` | A `Random` with the seed from Settings: the same numbers every run. |

### Players

| Call | Purpose |
|---|---|
| `t:player(player?)`, `t:players()` | One player, or all in name order. |
| `t:character(player?, timeout?)` | Waits for a living character. |
| `t:respawn(player?)` | Reloads the character and waits for it. |
| `t:teleport(player, target)` | Places the character beside the target. |
| `t:moveTo(player, target, timeout?)` | Walks there. |
| `t:prompt(target, player?, options?)` | Holds a ProximityPrompt. `{ moveThere = false }` leaves the character where it is. |
| `t:clickGui(path, player?, timeout?)` | Clicks a button under PlayerGui. |
| `t:key(key, player?, hold?)` | Presses a key. |

### What one client sees: `t:client(player?)`

| Call | Purpose |
|---|---|
| `:exists(path)`, `:read(path, property)`, `:attribute(path, name)` | Read the client's copy. |
| `:guiVisible(path)` | Whether something under PlayerGui is on screen. |
| `:run(path, name, ...)` | Calls a function in a ModuleScript that clients have, and returns its result. |
| `:leave()` | Disconnects the player. Multiplayer only. |

### Your game, through adapters

| Call | Needs |
|---|---|
| `t:expectObjective(id, timeout?)` | `objectives.active()` |
| `t:expectObjectiveComplete(id, timeout?)` | `objectives.isComplete(id)` |
| `t:expectScene(id, timeout?)` | `story.scene()` |
| `t:hasItem(item, player?)`, `t:expectItem(item, player?, timeout?)` | `inventory.has(player, item)`; without it, the Backpack and character are searched. |
| `t:expectNpc(target)` | Nothing. Checks for a Humanoid or AnimationController, and health above 0. |
| `t:checkpoint(id)` | `pc.checkpoint(id, ...)` |
| `t:adapter(name)` | Returns your adapter's table. |
