# Report format

The JSON export is a stable, documented format. [JSON schema](../schema/report.schema.json).

| Field | Contents |
|---|---|
| `schema` | Format number, currently `1`. It changes only if a reader would break. |
| `tool` | `name` and `version`. |
| `runId`, `label`, `startedAt`, `finishedAt`, `duration` | Which run this was. Times are ISO 8601 in UTC; `duration` is in seconds. |
| `project` | `name` and `id` of the place. |
| `git` | `commit`, `branch` and `dirty`, if the companion added them. |
| `outcome` | `passed`, `failed`, `errored`, `canceled` or `empty`. A run in which nothing executed is `empty`, never `passed`. |
| `summary` | Counts for each status, plus `flaky` and `assertions`. |
| `tests` | One entry for each test. |
| `runtimeErrors` | Errors and warnings from the game, with `count` for repeats. |
| `performance` | Numbers, each with `unit`, `source`, `basis`, `context` and `session`. |
| `infrastructure` | Problems with the run itself, such as players who never joined. |
| `problems` | Test files with mistakes. |
| `sessions` | The Studio sessions that were used. |
| `config`, `studio`, `knownTests`, `limitations` | Settings used, Studio version, every test known at the time, and notes. |

## A test

| Field | Contents |
|---|---|
| `id` | `Suite / name`. |
| `status` | `passed`, `failed`, `errored`, `timedOut`, `skipped` or `canceled`. |
| `flaky`, `attempts`, `earlierAttempts` | Retry information. |
| `failures` | See below. |
| `runtimeErrors` | Game errors during the test. |
| `logs`, `tags`, `mode`, `players`, `file`, `duration`, `assertions`, `skipReason` | Details. |

## A failure

| Field | Contents |
|---|---|
| `kind` | `assertion`, `exception`, `configuration`, `timeout`, `cleanup` or `runtime`. |
| `message` | What went wrong, in words. |
| `expected`, `actual`, `subject` | Text, for checks. |
| `source` | `Path.To.TestFile:line`. |
| `trace`, `context`, `step`, `elapsed`, `fatal`, `detail` | More, when known. |

`basis` is `measured` when the number was read directly and `derived` when it was calculated from measurements.
