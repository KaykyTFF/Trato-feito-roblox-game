--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)

local SCOPE = "NpcQueueService"
local FIRST_NAMES = { "Carlos", "Marina", "Roberto", "Ana", "Diego", "Camila", "Paulo", "Júlia", "Lucas", "Fernanda" }
local SKIN_COLORS = {
	Color3.fromRGB(240, 200, 170),
	Color3.fromRGB(215, 165, 130),
	Color3.fromRGB(165, 118, 88),
	Color3.fromRGB(120, 82, 58),
}
local SHIRT_COLORS = {
	Color3.fromRGB(65, 105, 175),
	Color3.fromRGB(165, 65, 65),
	Color3.fromRGB(65, 145, 95),
	Color3.fromRGB(130, 85, 170),
	Color3.fromRGB(70, 72, 82),
}

local NpcQueueService = {
	Name = "NpcQueueService",
}

local janitor = Janitor.new()
local activeNpcByUserId: { [number]: Model } = {}
local plotsFolder: Folder? = nil

local function getPlotsFolder(): Folder
	if plotsFolder and plotsFolder.Parent then
		return plotsFolder
	end
	local map = Workspace:FindFirstChild("Map")
	if not map then
		map = Instance.new("Folder")
		map.Name = "Map"
		map.Parent = Workspace
	end
	local folder = map:FindFirstChild("PawnPlots")
	if not folder or not folder:IsA("Folder") then
		folder = Instance.new("Folder")
		folder.Name = "PawnPlots"
		folder.Parent = map
	end
	plotsFolder = folder
	return folder
end

local function createPlotCounter(player: Player): CFrame
	-- Usa o balcão real da PlayerPawnShop para o primeiro jogador / dono da loja principal
	local map = Workspace:FindFirstChild("Map")
	local mainShop = map and map:FindFirstChild("PlayerPawnShop")
	local mainCounter = mainShop and mainShop:FindFirstChild("Counter")
	if mainCounter and mainCounter:IsA("BasePart") then
		return mainCounter.CFrame
	end

	local existing = getPlotsFolder():FindFirstChild("Plot_" .. player.UserId)
	if existing and existing:IsA("Model") then
		return existing:GetPivot()
	end

	local index = #getPlotsFolder():GetChildren()
	local baseCF = CFrame.new(index * 40, 0, -24)

	local plot = Instance.new("Model")
	plot.Name = "Plot_" .. player.UserId
	plot.Parent = getPlotsFolder()

	local counter = Instance.new("Part")
	counter.Name = "Counter"
	counter.Size = Vector3.new(10, 3.2, 3)
	counter.CFrame = baseCF * CFrame.new(0, 1.6, 0)
	counter.Color = Color3.fromRGB(115, 76, 48)
	counter.Material = Enum.Material.WoodPlanks
	counter.Anchored = true
	counter.Parent = plot
	plot.PrimaryPart = counter

	local floor = Instance.new("Part")
	floor.Name = "ShopFloor"
	floor.Size = Vector3.new(22, 0.4, 22)
	floor.CFrame = baseCF * CFrame.new(0, 0.2, 0)
	floor.Color = Color3.fromRGB(195, 185, 168)
	floor.Material = Enum.Material.Wood
	floor.Anchored = true
	floor.Parent = plot

	return counter.CFrame
end

local function buildRandomDescription(): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN_COLORS[math.random(1, #SKIN_COLORS)]
	local shirt = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
	desc.HeadColor = skin
	desc.TorsoColor = shirt
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.LeftLegColor = Color3.fromRGB(52, 56, 68)
	desc.RightLegColor = Color3.fromRGB(52, 56, 68)
	return desc
end

-- Spawna um NPC com aparência aleatória via HumanoidDescription e anima chegada ao balcão.
function NpcQueueService.spawnNpcForPlayer(player: Player): (string, Model?)
	NpcQueueService.dismissNpcForPlayer(player)

	local npcName = FIRST_NAMES[math.random(1, #FIRST_NAMES)]
	local counterCF = createPlotCounter(player)
	-- Clientes entram pelo lado da rua (+Z) e param de frente para o balcão olhando para -Z
	local startCF = counterCF * CFrame.new(0, 1.4, 15)
	local targetCF = counterCF * CFrame.new(0, 1.4, 3.6)

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(buildRandomDescription(), Enum.HumanoidRigType.R15)
	end)

	if not ok or not model then
		Logger.warn(SCOPE, "Falha ao criar HumanoidDescription NPC; usando fallback sem modelo 3D.")
		return npcName, nil
	end

	model.Name = "Customer_" .. npcName
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		hrp.Anchored = true
		model:PivotTo(startCF)
		TweenService:Create(hrp, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = targetCF,
		}):Play()
	end
	model.Parent = getPlotsFolder()
	activeNpcByUserId[player.UserId] = model
	return npcName, model
end

-- Anima a saída do NPC e limpa a instância.
function NpcQueueService.dismissNpcForPlayer(player: Player)
	local existing = activeNpcByUserId[player.UserId]
	if not existing then
		return
	end
	activeNpcByUserId[player.UserId] = nil

	local hrp = existing:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		local leaveCF = hrp.CFrame * CFrame.new(0, 0, 13)
		local tween = TweenService:Create(hrp, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = leaveCF,
		})
		tween:Play()
		tween.Completed:Connect(function()
			if existing.Parent then
				existing:Destroy()
			end
		end)
	else
		existing:Destroy()
	end
end

function NpcQueueService.Init()
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		NpcQueueService.dismissNpcForPlayer(player)
		local plot = getPlotsFolder():FindFirstChild("Plot_" .. player.UserId)
		if plot then
			plot:Destroy()
		end
	end))
end

function NpcQueueService.Start()
	Logger.info(SCOPE, "NpcQueueService iniciado.")
end

return NpcQueueService
