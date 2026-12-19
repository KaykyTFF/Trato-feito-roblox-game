--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "FishingMinigameController"

local FishingMinigameController = {
	Name = "FishingMinigameController",
}

local janitor = Janitor.new()
local resultEvent: RemoteEvent? = nil
local activeSessionId: string? = nil
local markerPos = 0
local markerDir = 1
local markerSpeed = 1.0
local zoneMin = 0.35
local zoneMax = 0.65
local runConn: RBXScriptConnection? = nil
local guiFrame: Frame? = nil
local markerFrame: Frame? = nil
local targetFrame: Frame? = nil
local titleLabel: TextLabel? = nil

local function stopMinigame()
	if runConn then
		runConn:Disconnect()
		runConn = nil
	end
	if guiFrame then
		guiFrame.Visible = false
	end
	activeSessionId = nil
end

local function submitAttempt()
	local sid = activeSessionId
	if not sid or not resultEvent then
		return
	end
	local success = markerPos >= zoneMin and markerPos <= zoneMax
	stopMinigame()
	resultEvent:FireServer(sid, success)
end

local function startMinigame(sessionId: string, difficulty: number, fishName: string)
	stopMinigame()
	activeSessionId = sessionId

	local clampedDiff = math.clamp(difficulty, 1, 5)
	local zoneWidth = math.max(0.14, 0.38 - clampedDiff * 0.048)
	local center = 0.25 + math.random() * 0.5
	zoneMin = math.clamp(center - zoneWidth * 0.5, 0.05, 0.95 - zoneWidth)
	zoneMax = zoneMin + zoneWidth
	markerSpeed = 0.85 + clampedDiff * 0.26
	markerPos = 0
	markerDir = 1

	if targetFrame then
		targetFrame.Position = UDim2.new(zoneMin, 0, 0, 0)
		targetFrame.Size = UDim2.new(zoneWidth, 0, 1, 0)
	end
	if titleLabel then
		titleLabel.Text = string.format("Fisgada: %s! Pressione ESPAÇO na área verde", fishName)
	end
	if guiFrame then
		guiFrame.Visible = true
	end

	runConn = RunService.RenderStepped:Connect(function(dt)
		markerPos += markerDir * markerSpeed * dt
		if markerPos >= 1 then
			markerPos = 1
			markerDir = -1
		elseif markerPos <= 0 then
			markerPos = 0
			markerDir = 1
		end
		if markerFrame then
			markerFrame.Position = UDim2.new(markerPos, -4, 0, -4)
		end
	end)
end

local function buildUi(playerGui: PlayerGui)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FishingMinigameGui"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	local frame = Instance.new("Frame")
	frame.Name = "MinigamePanel"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.68, 0)
	frame.Size = UDim2.new(0, 360, 0, 96)
	frame.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	frame.BackgroundTransparency = 0.1
	frame.Visible = false
	frame.Parent = screenGui
	guiFrame = frame

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.new(0, 12, 0, 6)
	title.Size = UDim2.new(1, -24, 0, 22)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = Color3.fromRGB(240, 245, 255)
	title.Text = "Fisgada!"
	title.Parent = frame
	titleLabel = title

	local bar = Instance.new("Frame")
	bar.Position = UDim2.new(0, 16, 0, 34)
	bar.Size = UDim2.new(1, -32, 0, 20)
	bar.BackgroundColor3 = Color3.fromRGB(45, 52, 68)
	bar.BorderSizePixel = 0
	bar.Parent = frame

	local target = Instance.new("Frame")
	target.BackgroundColor3 = Color3.fromRGB(65, 205, 115)
	target.BorderSizePixel = 0
	target.Parent = bar
	targetFrame = target

	local marker = Instance.new("Frame")
	marker.Size = UDim2.new(0, 8, 1, 8)
	marker.BackgroundColor3 = Color3.fromRGB(255, 240, 95)
	marker.BorderSizePixel = 0
	marker.Parent = bar
	markerFrame = marker

	local pullBtn = Instance.new("TextButton")
	pullBtn.Position = UDim2.new(0.5, -60, 0, 62)
	pullBtn.Size = UDim2.new(0, 120, 0, 26)
	pullBtn.BackgroundColor3 = Color3.fromRGB(65, 165, 255)
	pullBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	pullBtn.Font = Enum.Font.GothamBold
	pullBtn.TextSize = 13
	pullBtn.Text = "PUXAR!"
	pullBtn.BorderSizePixel = 0
	pullBtn.Parent = frame

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = pullBtn

	janitor:add(pullBtn.Activated:Connect(submitAttempt))
end

function FishingMinigameController.Init()
	resultEvent = Remotes.getEvent("FishingMinigameResult")
	local startEvent = Remotes.getEvent("FishingStartMinigame")

	janitor:add(startEvent.OnClientEvent:Connect(startMinigame))
	janitor:add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed or not activeSessionId then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			submitAttempt()
		end
	end))
end

function FishingMinigameController.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildUi(playerGui)
	Logger.info(SCOPE, "FishingMinigameController iniciado.")
end

return FishingMinigameController
