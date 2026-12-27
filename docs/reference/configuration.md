# Settings

Settings are saved on your computer for each place. They are on the **Settings** and **Performance** pages. The [generated reference](generated.md#setting-defaults) lists the defaults and presets.

| Setting | Range | Meaning |
|---|---|---|
| `versionLabel` | text | Added to each new run. |
| `defaultTimeout` | 1 to 3600 | Seconds a test may take. |
| `defaultRetries` | 0 to 10 | Extra attempts after a failure. |
| `seed` | 0 to 2147483647 | Seed for `t.random`. |
| `failOnRuntimeErrors` | true/false | Script errors fail the test they happen in. |
| `collectWarnings` | true/false | Record warnings too. |
| `collectPerformance` | true/false | Record performance numbers. |
| `redactSecrets` | true/false | Hide text that looks like a secret. |
| `historyLimit` | 1 to 50 | Runs kept for this place. |
| `companionPort` | 1024 to 65535 | Port of the optional companion. |
| `preset` | `mobile`, `general`, `desktop`, `cinematic` | Starting values for the limits below. |
| `thresholds` | numbers above 0 | `minClientFps`, `maxFrameMsP95`, `maxClientMemoryMb`, `maxServerHeartbeatMsP95`, `maxLoadSeconds`. |

A value outside its range is refused and the old one is kept. Going over a performance limit marks the number; it does not fail a test.

## Scenario files

| Field | Required | Meaning |
|---|---|---|
| `playcheckScenario` | yes | Format number. Always `1`. |
| `name` | yes | Unique within its suite. |
| `steps` | yes | At least one step. |
| `suite` | | Default `Scenarios`. |
| `description` | | For people. |
| `mode`, `players`, `tags`, `timeout`, `retries`, `isolate`, `failOnRuntimeErrors` | | The same as [test options](api.md#options). |

Unknown fields are refused, so spelling mistakes do not pass quietly. Editors can use the [JSON schema](../schema/scenario.schema.json).
