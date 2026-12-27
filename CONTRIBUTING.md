# Contributing

Thank you for helping. Useful contributions include bug reports, documentation fixes, assertions, extensions and tests from real games.

## Before you start

- For a bug, open an issue with the steps to see it. A small place file helps.
- For a new feature, open an issue first, so you do not spend time on something that does not fit.
- For a security problem, follow [SECURITY.md](SECURITY.md). Do not open an issue.

## Set up

You need [Node.js](https://nodejs.org) 20 or newer, [Rojo](https://rojo.space), and the [Luau](https://github.com/luau-lang/luau/releases) command-line tools. [StyLua](https://github.com/JohnnyMorganz/StyLua) and [Selene](https://github.com/Kampfkarren/selene) are used for formatting and linting; `aftman.toml` has the versions. No npm packages are needed.

```sh
node scripts/test.mjs     # everything that runs without Studio
node scripts/build.mjs    # build/PlayCheck.rbxm and build/PlayCheckDemo.rbxl
stylua --check src tests examples
selene src tests/unit examples
```

If a tool is not on your PATH, set `LUAU`, `LUAU_COMPILE` or `ROJO` to its location.

## Test in Studio

Unit tests cover `src/core` and `src/reporting`. Anything in `src/runtime`, `src/plugin` or `src/ui` must be tried in Studio:

1. Build, and put `PlayCheck.rbxm` in your Plugins folder.
2. Open `build/PlayCheckDemo.rbxl` and run all tests.
3. Expect 22 passed, 2 failed, 2 errored, 1 timed out and 1 skipped. The problems are all in the suite "Expected problems".

Say in the pull request what you tried and on which system. "Not tested in Studio" is a fine answer; an untrue one is not.

## Style

- Keep `src/core` free of Roblox objects.
- Comments explain why, not what.
- Text in the interface is short, plain and says what to do next.
- Do not add a dependency, a network request, or anything that runs outside a test session, without discussing it first.
- Add a line to [CHANGELOG.md](CHANGELOG.md) if users will notice the change.

Contributions are accepted under the [MIT licence](LICENSE). Everyone taking part is expected to follow the [code of conduct](CODE_OF_CONDUCT.md).
