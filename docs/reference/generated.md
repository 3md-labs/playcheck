# Generated reference

<!-- Written by scripts/build-reference.mjs from src/core. Do not edit by hand. -->

## Assertions

| Name | Arguments and meaning |
|---|---|
| `atLeast` | (actual, limit) actual >= limit |
| `atMost` | (actual, limit) actual <= limit |
| `attribute` | (instance or path, attribute, expected) attribute has the value |
| `becomes` | (function, expected, seconds) returns the value before the time runs out |
| `contains` | (text or list, item) includes the item |
| `deepEqual` | (actual, expected) tables with the same contents |
| `doesNotThrow` | (function) runs without raising an error |
| `equal` | (actual, expected) the same value |
| `eventually` | (function, seconds) becomes true before the time runs out |
| `exists` | (instance or path) the object is in the game |
| `fires` | (signal, seconds) the event fires before the time runs out |
| `firesWhen` | (signal, action, seconds) running the action makes the event fire |
| `greaterThan` | (actual, limit) actual > limit |
| `hasTag` | (instance or path, tag) has the tag |
| `inRange` | (actual, low, high) within the range, ends included |
| `isA` | (instance or path, className) is that class |
| `isFalse` | (value) exactly false |
| `isNil` | (value) nil |
| `isTrue` | (value) exactly true |
| `lacksTag` | (instance or path, tag) does not have the tag |
| `lessThan` | (actual, limit) actual < limit |
| `matches` | (text, pattern) matches a Luau string pattern |
| `near` | (actual, expected, tolerance) close enough |
| `noRuntimeErrors` | () no game script has errored since this test began |
| `notEqual` | (actual, unexpected) a different value |
| `notExists` | (instance or path) the object is not in the game |
| `notNil` | (value) anything but nil |
| `property` | (instance or path, property, expected) property has the value |
| `throws` | (function, text?) raises an error containing the text |
| `transitions` | (function, {states}, seconds) goes through the states in order |

## Scenario steps

### Set up

| Action | What it does | Fields |
|---|---|---|
| `checkpoint` | Runs the setup code registered for the checkpoint. | `id` (string, required): Checkpoint name |
| `setAttribute` | Changes game state for this session only. | `target` (path, required): Path to the object, such as Workspace.Door<br>`name` (string, required): Attribute name<br>`value` (any, required): New value |
| `setProperty` | Changes game state for this session only. | `target` (path, required): Path to the object, such as Workspace.Door<br>`name` (string, required): Property name<br>`value` (any, required): New value |

### Act

| Action | What it does | Fields |
|---|---|---|
| `clickGui` | Sends a simulated mouse click at the button. | `target` (path, required): Path under PlayerGui, such as Menu.PlayButton<br>`player` (number, default 1): Which player, counting from 1<br>`timeout` (number, default 5): Seconds to keep trying |
| `key` | Sends a simulated key press to the player's client. | `key` (string, required): KeyCode name, such as E<br>`hold` (number, default 0.1): Seconds to hold<br>`player` (number, default 1): Which player, counting from 1 |
| `moveTo` | Walks the character with Humanoid:MoveTo. It does not path around obstacles. | `target` (path, required): Path to the object, such as Workspace.Door<br>`player` (number, default 1): Which player, counting from 1<br>`timeout` (number, default 15): Seconds allowed |
| `prompt` | Holds the prompt on the player's client through ProximityPrompt's own input methods. | `target` (path, required): Path to the object, such as Workspace.Door<br>`player` (number, default 1): Which player, counting from 1<br>`moveThere` (boolean, default true): Move the character next to it first |
| `respawn` | Reloads the character and waits for it. | `player` (number, default 1): Which player, counting from 1 |
| `teleport` | Places the character next to the object. | `target` (path, required): Path to the object, such as Workspace.Door<br>`player` (number, default 1): Which player, counting from 1 |

### Wait

| Action | What it does | Fields |
|---|---|---|
| `event` | Waits for a BindableEvent, or a RemoteEvent sent to the server. | `target` (path, required): Path to the object, such as Workspace.Door<br>`timeout` (number, default 5): Seconds to keep trying |
| `wait` | Prefer waiting for a condition; fixed waits make tests slow and flaky. | `seconds` (number, required): How long |

### Check

| Action | What it does | Fields |
|---|---|---|
| `attribute` | Waits for the attribute to have the value. | `target` (path, required): Path to the object, such as Workspace.Door<br>`name` (string, required): Attribute name<br>`equals` (any, required): Expected value<br>`timeout` (number, default 5): Seconds to keep trying |
| `exists` | Waits for the object to appear. | `target` (path, required): Path to the object, such as Workspace.Door<br>`timeout` (number, default 5): Seconds to keep trying |
| `hasItem` | Looks in the Backpack and character, or uses an inventory adapter. | `item` (string, required): Item name<br>`player` (number, default 1): Which player, counting from 1<br>`timeout` (number, default 5): Seconds to keep trying |
| `noRuntimeErrors` | Fails if any game script has errored since the test began. | None |
| `notExists` | Waits for the object to disappear. | `target` (path, required): Path to the object, such as Workspace.Door<br>`timeout` (number, default 5): Seconds to keep trying |
| `objective` | Needs an objectives adapter. | `id` (string, required): Objective the game should be showing<br>`timeout` (number, default 5): Seconds to keep trying |
| `objectiveComplete` | Needs an objectives adapter. | `id` (string, required): Objective that should be complete<br>`timeout` (number, default 5): Seconds to keep trying |
| `property` | Waits for the property to have the value. | `target` (path, required): Path to the object, such as Workspace.Door<br>`name` (string, required): Property name<br>`equals` (any, required): Expected value<br>`timeout` (number, default 5): Seconds to keep trying |
| `scene` | Needs a story adapter. | `id` (string, required): Scene the game should be in<br>`timeout` (number, default 5): Seconds to keep trying |
| `tag` | Checks that the object has a tag. | `target` (path, required): Path to the object, such as Workspace.Door<br>`name` (string, required): Tag name |

### Other

| Action | What it does | Fields |
|---|---|---|
| `log` | Adds a line to the test's log. | `text` (string, required): What to write |

## Setting defaults

| Setting | Default |
|---|---|
| `collectPerformance` | `true` |
| `collectWarnings` | `true` |
| `companionPort` | `34873` |
| `defaultRetries` | `0` |
| `defaultTimeout` | `30` |
| `failOnRuntimeErrors` | `false` |
| `historyLimit` | `20` |
| `preset` | `general` |
| `redactSecrets` | `true` |
| `seed` | `1` |
| `versionLabel` | `(empty)` |

## Performance presets

Starting points only; Roblox does not publish universal requirements.

| Preset | maxClientMemoryMb | maxFrameMsP95 | maxLoadSeconds | maxServerHeartbeatMsP95 | minClientFps |
|---|---|---|---|---|---|
| mobile | 1200 | 40 | 20 | 25 | 30 |
| general | 2500 | 28 | 20 | 22 | 45 |
| desktop | 4000 | 20 | 25 | 20 | 55 |
| cinematic | 4000 | 45 | 40 | 25 | 28 |
