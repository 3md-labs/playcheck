# Extensions

An extension adds assertions, scenario steps, checkpoints or adapters that several games can share. It is a ModuleScript in `ServerStorage.PlayCheckExtensions`. **Create**, **Extension** adds a working one.

```luau
return {
	name = "Horror Kit",
	version = "1.0.0",
	playcheckApi = 1,
	author = "Your name",
	description = "Checks lighting for dark scenes.",
	setup = function(pc)
		local Lighting = game:GetService("Lighting")

		pc.assertion("darkerThan", {
			arity = 1,
			help = "(brightness) Lighting.Brightness is below the value",
			run = function(_, limit)
				return {
					pass = Lighting.Brightness < limit,
					expected = `below {limit}`,
					actual = tostring(Lighting.Brightness),
					subject = "Lighting.Brightness",
				}
			end,
		})

		pc.action("setTimeOfDay", {
			label = "Set the time of day",
			help = "Changes Lighting.ClockTime until the test ends.",
			params = { { name = "hour", type = "number", required = true, help = "0 to 24" } },
			run = function(t, step)
				t:setProperty("Lighting", "ClockTime", step.hour)
			end,
		})
	end,
}
```

After this, tests can call `t.check.darkerThan(2)` and scenarios can use `{ "action": "setTimeOfDay", "hour": 1 }`.

## Rules

- `playcheckApi` must be `1`, the current API version. An extension for another version is listed but not loaded, with a message saying why.
- `arity` is how many arguments come before the optional label.
- An assertion's `run` receives `env` first: `env.wait`, `env.clock` and `env.resolve(path)`.
- Parameter types are `string`, `number`, `boolean`, `path` and `any`.
- Names must start with a letter and use only letters, digits and underscores. A name that is already taken is a configuration problem, not an override.
- An extension that stops while loading is reported and does not stop the other files.

## Safety

An extension is code. 3MD PlayCheck runs it only inside test sessions and never downloads one, but it can do anything a server script can do in that session. Read an extension before adding it, as you would any free model.

## Sharing one

Publish the source on GitHub with a licence, an example test, and the 3MD PlayCheck version you tested. To have it listed in this repository, open a pull request that adds it to `docs/community-extensions.md`.
