-- Starts the demo's small game systems.
local Players = game:GetService("Players")

local Doors = require("@self/Doors")
local Objectives = require("@self/Objectives")
local Plates = require("@self/Plates")
local Story = require("@self/Story")
local Village = require("@self/Village")

Doors.start()
Plates.start()
Village.start()
Story.start()

-- The demo does not load anyone's own avatar, so every run looks the same.
local COLORS = { Color3.fromRGB(126, 145, 255), Color3.fromRGB(76, 201, 135), Color3.fromRGB(255, 176, 92) }
local joined = 0

local function dress(player: Player)
	joined += 1
	local shirt = COLORS[(joined - 1) % #COLORS + 1]
	local function paint(character: Model)
		local colors = Instance.new("BodyColors")
		local skin = Color3.fromRGB(242, 205, 166)
		colors.HeadColor3, colors.LeftArmColor3, colors.RightArmColor3 = skin, skin, skin
		colors.TorsoColor3 = shirt
		colors.LeftLegColor3, colors.RightLegColor3 = Color3.fromRGB(45, 50, 68), Color3.fromRGB(45, 50, 68)
		colors.Parent = character
	end
	player.CharacterAdded:Connect(paint)
	if player.Character then paint(player.Character) end
	Objectives.show(player)
end

Players.PlayerAdded:Connect(dress)
for _, player in Players:GetPlayers() do
	dress(player)
end
