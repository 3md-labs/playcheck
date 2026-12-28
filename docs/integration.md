# Rojo, Git, CI and AI tools

## Rojo and VS Code

Map a folder in your project file, and keep tests beside your source.

```json
{
  "name": "MyGame",
  "tree": {
    "$className": "DataModel",
    "ServerStorage": {
      "PlayCheckTests": { "$path": "tests" },
      "PlayCheckExtensions": { "$path": "playcheck-extensions" }
    }
  }
}
```

Rojo turns a `.json` file in that folder into a ModuleScript that returns its contents, so a scenario saved as `HideAndSeek.json` runs as it is. 3MD PlayCheck notices changed files and scans again before the next run.

## Git

Tests and scenarios are plain text. Reports are JSON with sorted keys, so two of them can be compared with `git diff`. Most projects should not commit reports.

## Getting reports out of Studio

Studio plugins cannot write files. There are three ways out:

1. **Results**, **Export** shows the text. Select it and copy it.
2. **Save a copy in this place** stores it as a ModuleScript in `ServerStorage.PlayCheckReports`. Remove it before publishing if you do not want it in the place.
3. The optional companion writes files. It needs [Node.js](https://nodejs.org) 20 or newer.

```sh
node scripts/companion.mjs --out playcheck-reports
```

It prints a token. Paste that into the **Companion token** box, turn on HTTP requests in the experience's security settings, and press **Send to companion**. The companion listens only on your own computer, accepts reports only with the token, and adds the current Git commit and branch to JSON reports.

## Continuous integration

3MD PlayCheck runs inside Roblox Studio, and GitHub's hosted runners do not have Studio. So CI can check formatting, linting, syntax, module logic that does not use Roblox objects, and that the place builds. It cannot run gameplay tests. Do not let a green build suggest otherwise; run 3MD PlayCheck in Studio before you release.

This repository's own [workflow](../.github/workflows/checks.yml) is a working example.

## AI coding tools

3MD PlayCheck has no AI in it and needs none. Its reports are easy for an assistant to use, if you choose to give it one:

- Export the JSON report. Each failure has `expected`, `actual`, `subject`, `source` and `trace`.
- Read it before you share it. Reports contain file paths, object names and error messages from your game.
- Point the assistant at [writing tests](writing-tests.md) and the [generated reference](reference/generated.md).
- Review its changes and run the tests again yourself.

Roblox's own Assistant and Studio MCP server can explore a game and drive a playtest. 3MD PlayCheck adds the part that should be the same every time: saved tests, history and comparison.
