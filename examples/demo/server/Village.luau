-- The button, the lantern, the checkpoint pad and the Keeper's dialogue.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Inventory = require("./Inventory")

local Village = { dialogue = "idle" }
local demo = workspace.Demo

function Village.start()
	demo.Button.Prompt.Triggered:Connect(function() demo.Button:SetAttribute("Pressed", true) end)
	demo.Lantern.Prompt.Triggered:Connect(function(player)
		if Inventory.give(player, "Lantern") then
			demo.Lantern.Transparency = 1
			demo.Lantern.Prompt.Enabled = false
		end
	end)
	demo.Checkpoint.Touched:Connect(function(hit)
		if Players:GetPlayerFromCharacter(hit.Parent) then demo.Checkpoint:SetAttribute("Reached", true) end
	end)
	demo.Keeper.HumanoidRootPart.Prompt.Triggered:Connect(function()
		if Village.dialogue == "idle" then
			Village.dialogue = "greeting"
			task.wait(0.3)
			Village.dialogue = "advice"
			task.wait(0.3)
			Village.dialogue = "done"
		end
	end)
	ReplicatedStorage.DemoRemotes.PressStart.OnServerEvent:Connect(function(player) player:SetAttribute("Started", true) end)
end

return Village
