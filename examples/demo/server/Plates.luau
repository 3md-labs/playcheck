-- The gate opens only while two different players stand on the two plates.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Plates = {}
local demo = workspace.Demo

local function standing(plate: BasePart): Player?
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local offset = plate.CFrame:PointToObjectSpace(root.Position)
			if math.abs(offset.X) < plate.Size.X / 2 and math.abs(offset.Z) < plate.Size.Z / 2 and offset.Y > 0 and offset.Y < 8 then return player end
		end
	end
	return nil
end

function Plates.start()
	RunService.Heartbeat:Connect(function()
		local a, b = standing(demo.PlateA), standing(demo.PlateB)
		demo.PlateA:SetAttribute("Occupied", a ~= nil)
		demo.PlateB:SetAttribute("Occupied", b ~= nil)
		local open = a ~= nil and b ~= nil and a ~= b
		if demo.Gate:GetAttribute("Open") ~= open then
			demo.Gate:SetAttribute("Open", open)
			demo.Gate.CanCollide = not open
			demo.Gate.Transparency = if open then 0.7 else 0
		end
	end)
end

return Plates
