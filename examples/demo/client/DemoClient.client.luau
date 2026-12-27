-- The demo's interface: the current objective and a Start button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local gui = Instance.new("ScreenGui")
gui.Name = "DemoGui"
gui.ResetOnSpawn = false

local objective = Instance.new("TextLabel")
objective.Name = "Objective"
objective.AnchorPoint = Vector2.new(0.5, 0)
objective.Position = UDim2.new(0.5, 0, 0, 16)
objective.Size = UDim2.fromOffset(320, 40)
objective.BackgroundColor3 = Color3.fromRGB(24, 28, 34)
objective.TextColor3 = Color3.fromRGB(240, 242, 245)
objective.Font = Enum.Font.BuilderSansMedium
objective.TextSize = 20
objective.Text = ""
objective.Parent = gui

local start = Instance.new("TextButton")
start.Name = "StartButton"
start.AnchorPoint = Vector2.new(0.5, 1)
start.Position = UDim2.new(0.5, 0, 1, -24)
start.Size = UDim2.fromOffset(180, 48)
start.BackgroundColor3 = Color3.fromRGB(41, 128, 106)
start.TextColor3 = Color3.new(1, 1, 1)
start.Font = Enum.Font.BuilderSansBold
start.TextSize = 20
start.Text = "Start"
start.Parent = gui
start.Activated:Connect(function()
	start.Visible = false
	ReplicatedStorage.DemoRemotes.PressStart:FireServer()
end)

ReplicatedStorage.DemoRemotes.ShowObjective.OnClientEvent:Connect(function(text) objective.Text = text end)
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
