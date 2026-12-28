-- Starter files offered on the Create page. Every one is valid as written.
local Templates = {}

local function code(text: string): string return (string.gsub(text, "^\n", "")) end

Templates.list = {
	{
		id = "smoke",
		folder = "PlayCheckTests",
		file = "SmokeTests",
		title = "Required objects",
		summary = "Checks that important objects exist. Fast, and needs no player.",
		source = code([[
-- 3MD PlayCheck runs this file only inside test sessions, never in your live game.
return function(pc)
	pc.suite("Smoke", { mode = "server", tags = { "smoke" } }, function(suite)
		suite:test("the map has a spawn point", function(t)
			local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
			t.check.notNil(spawn, "Players need somewhere to appear")
		end)

		suite:test("the base plate exists", function(t)
			-- Change this path to something your game cannot work without.
			t.check.exists("Workspace.Baseplate")
		end)
	end)
end
]]),
	},
	{
		id = "player",
		folder = "PlayCheckTests",
		file = "PlayerTests",
		title = "Player basics",
		summary = "Spawning, taking damage and respawning with one simulated player.",
		source = code([[
return function(pc)
	pc.suite("Player", { mode = "play", tags = { "gameplay" } }, function(suite)
		suite:test("spawns alive", function(t)
			local character = t:character()
			t.check.greaterThan(character.Humanoid.Health, 0)
		end)

		suite:test("comes back after dying", function(t)
			local before = t:character()
			before.Humanoid.Health = 0
			t.check.eventually(function()
				return t:player().Character ~= before
			end, 15, "A new character should appear")
		end)
	end)
end
]]),
	},
	{
		id = "interaction",
		folder = "PlayCheckTests",
		file = "InteractionTests",
		title = "Door or button",
		summary = "Triggers a proximity prompt and checks what changed.",
		source = code([[
return function(pc)
	pc.suite("Interactions", { mode = "play", tags = { "gameplay" } }, function(suite)
		suite:test("the door opens", function(t)
			-- The door needs a ProximityPrompt, and sets an "Open" attribute when used.
			t.require.exists("Workspace.Door")
			t:prompt("Workspace.Door")
			t.check.becomes(function()
				return workspace.Door:GetAttribute("Open")
			end, true, 5)
		end)
	end)
end
]]),
	},
	{
		id = "adapters",
		folder = "PlayCheckTests",
		file = "Adapters",
		title = "Objectives, story and inventory",
		summary = "Tells 3MD PlayCheck how to read your game, so tests and scenarios can check objectives, scenes and items.",
		source = code([[
-- Replace the example values with calls into your own modules.
return function(pc)
	pc.adapter("objectives", {
		active = function()
			return workspace:GetAttribute("Objective") -- the current objective's id
		end,
		isComplete = function(id)
			return workspace:GetAttribute("Completed_" .. id) == true
		end,
	})

	pc.adapter("story", {
		scene = function()
			return workspace:GetAttribute("Scene") -- the current scene's id
		end,
	})

	pc.adapter("inventory", {
		has = function(player, item)
			return player.Backpack:FindFirstChild(item) ~= nil
		end,
	})

	-- A checkpoint prepares the game so a test can start in the middle.
	pc.checkpoint("Chapter2", function(t)
		workspace:SetAttribute("Scene", "Chapter2")
	end)
end
]]),
	},
	{
		id = "multiplayer",
		folder = "PlayCheckTests",
		file = "MultiplayerTests",
		title = "Two players",
		summary = "Starts a real two-client session. Studio opens extra windows while it runs.",
		source = code([[
return function(pc)
	pc.suite("Multiplayer", { mode = "multiplayer", players = 2, tags = { "multiplayer" } }, function(suite)
		suite:test("both players spawn", function(t)
			t.check.equal(#t:players(), 2)
			t:character(1)
			t:character(2)
		end)

		suite:test("the game carries on when a player leaves", function(t)
			t:client(2):leave()
			t.check.equal(#t:players(), 1)
			t.check.noRuntimeErrors()
		end)
	end)
end
]]),
	},
	{
		id = "scenario",
		folder = "PlayCheckTests",
		file = "FirstScenario",
		title = "Scenario without code",
		summary = "A list of steps 3MD PlayCheck follows. The same format works as a .json file with Rojo.",
		source = code([[
return {
	playcheckScenario = 1,
	name = "A player can move and nothing breaks",
	suite = "Scenarios",
	mode = "play",
	steps = {
		{ action = "log", text = "The player has joined" },
		{ action = "key", key = "W", hold = 0.5 },
		{ action = "key", key = "Space" },
		{ action = "wait", seconds = 1 },
		{ action = "noRuntimeErrors" },
	},
}
]]),
	},
	{
		id = "extension",
		folder = "PlayCheckExtensions",
		file = "MyExtension",
		title = "Extension",
		summary = "Adds your own checks and scenario steps, ready to share between games.",
		source = code([[
return {
	name = "My extension",
	version = "1.0.0",
	playcheckApi = 1,
	author = "You",
	description = "Adds a check for how many players are in the game.",
	setup = function(pc)
		pc.assertion("playerCount", {
			arity = 1,
			help = "(count) exactly this many players are in the game",
			run = function(_, count)
				local actual = #game:GetService("Players"):GetPlayers()
				return { pass = actual == count, expected = tostring(count), actual = tostring(actual), subject = "Players" }
			end,
		})
	end,
}
]]),
	},
}

return Templates
