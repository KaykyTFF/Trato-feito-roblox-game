--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fish = require(ReplicatedStorage.Shared.Config.Fish)
local FishingMath = require(ReplicatedStorage.Shared.Features.Fishing.FishingMath)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Gear = require(ReplicatedStorage.Shared.Config.Gear)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)

local FishingController = require(script.Parent.FishingController)

type PlayerSaveData = FishingTypes.PlayerSaveData

local SCOPE = "FishingHudController"

local FishingHudController = {
	Name = "FishingHudController",
}

local janitor = Janitor.new()
local currentData: PlayerSaveData? = nil
local currentTime = "Day"
local currentWeather = "Sunny"
local activeTab: string? = nil

local function makeButton(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Text = text
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.BorderSizePixel = 0
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn
	return btn
end

local function getCapacityFromData(data: PlayerSaveData): number
	return FishingMath.getInventoryCapacity(
		Gear[data.equippedGear.Rod],
		Gear[data.equippedGear.Bait],
		Gear[data.equippedGear.Boat]
	)
end

local function buildHud(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("FishingHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FishingHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	-- Barra superior compacta (dinheiro, nível, horário/clima, inventário)
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.Position = UDim2.new(0, 14, 0, 14)
	topBar.Size = UDim2.new(0, 520, 0, 38)
	topBar.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	topBar.BackgroundTransparency = 0.14
	topBar.BorderSizePixel = 0
	topBar.Parent = screenGui

	local topCorner = Instance.new("UICorner")
	topCorner.CornerRadius = UDim.new(0, 8)
	topCorner.Parent = topBar

	local statsLabel = Instance.new("TextLabel")
	statsLabel.BackgroundTransparency = 1
	statsLabel.Position = UDim2.new(0, 12, 0, 0)
	statsLabel.Size = UDim2.new(1, -24, 1, 0)
	statsLabel.Font = Enum.Font.GothamBold
	statsLabel.TextSize = 13
	statsLabel.TextColor3 = Color3.fromRGB(235, 242, 255)
	statsLabel.TextXAlignment = Enum.TextXAlignment.Left
	statsLabel.Text = "$0  |  Nv. 1  |  Inv: 0/15  |  Day / Sunny"
	statsLabel.Parent = topBar

	-- Feedback flutuante
	local feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	feedbackLabel.BackgroundTransparency = 0.2
	feedbackLabel.Position = UDim2.new(0, 14, 0, 58)
	feedbackLabel.Size = UDim2.new(0, 420, 0, 26)
	feedbackLabel.Font = Enum.Font.Gotham
	feedbackLabel.TextSize = 12
	feedbackLabel.TextColor3 = Color3.fromRGB(215, 235, 255)
	feedbackLabel.Text = "  Vá ao Lago Calmo e pressione [F] ou clique em Pescar."
	feedbackLabel.TextXAlignment = Enum.TextXAlignment.Left
	feedbackLabel.BorderSizePixel = 0
	feedbackLabel.Parent = screenGui

	local fbCorner = Instance.new("UICorner")
	fbCorner.CornerRadius = UDim.new(0, 6)
	fbCorner.Parent = feedbackLabel

	-- Botões de navegação na direita
	local nav = Instance.new("Frame")
	nav.AnchorPoint = Vector2.new(1, 0)
	nav.Position = UDim2.new(1, -14, 0, 14)
	nav.Size = UDim2.new(0, 392, 0, 38)
	nav.BackgroundTransparency = 1
	nav.Parent = screenGui

	local castBtn = makeButton(nav, "Pescar [F]", UDim2.new(0, 88, 0, 34), UDim2.new(0, 0, 0, 2), Color3.fromRGB(45, 165, 110))
	local invBtn = makeButton(nav, "Inv", UDim2.new(0, 52, 0, 34), UDim2.new(0, 94, 0, 2), Color3.fromRGB(55, 110, 195))
	local shopBtn = makeButton(nav, "Loja", UDim2.new(0, 52, 0, 34), UDim2.new(0, 152, 0, 2), Color3.fromRGB(215, 145, 40))
	local gearBtn = makeButton(nav, "Equip", UDim2.new(0, 58, 0, 34), UDim2.new(0, 210, 0, 2), Color3.fromRGB(130, 90, 215))
	local zoneBtn = makeButton(nav, "Zonas", UDim2.new(0, 58, 0, 34), UDim2.new(0, 274, 0, 2), Color3.fromRGB(45, 145, 185))
	local dexBtn = makeButton(nav, "Dex", UDim2.new(0, 52, 0, 34), UDim2.new(0, 338, 0, 2), Color3.fromRGB(85, 95, 115))

	-- Painel lateral retrátil para abas
	local drawer = Instance.new("Frame")
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -14, 0, 60)
	drawer.Size = UDim2.new(0, 340, 0, 290)
	drawer.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	drawer.BackgroundTransparency = 0.08
	drawer.BorderSizePixel = 0
	drawer.Visible = false
	drawer.Parent = screenGui

	local drawerCorner = Instance.new("UICorner")
	drawerCorner.CornerRadius = UDim.new(0, 10)
	drawerCorner.Parent = drawer

	local drawerTitle = Instance.new("TextLabel")
	drawerTitle.BackgroundTransparency = 1
	drawerTitle.Position = UDim2.new(0, 12, 0, 8)
	drawerTitle.Size = UDim2.new(1, -24, 0, 22)
	drawerTitle.Font = Enum.Font.GothamBold
	drawerTitle.TextSize = 14
	drawerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	drawerTitle.TextXAlignment = Enum.TextXAlignment.Left
	drawerTitle.Parent = drawer

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.new(0, 10, 0, 36)
	scroll.Size = UDim2.new(1, -20, 1, -46)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = drawer

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.Parent = scroll

	local function refreshTopBar()
		if not currentData then
			return
		end
		statsLabel.Text = string.format(
			"$%d  |  Nv. %d  |  Inv: %d/%d  |  %s / %s",
			currentData.money,
			currentData.level,
			#currentData.inventory,
			getCapacityFromData(currentData),
			currentTime,
			currentWeather
		)
	end

	local function clearScroll()
		for _, child in ipairs(scroll:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
	end

	local function renderDrawer()
		clearScroll()
		if not activeTab or not currentData then
			drawer.Visible = false
			return
		end
		drawer.Visible = true

		if activeTab == "Inv" or activeTab == "Shop" then
			drawerTitle.Text = activeTab == "Shop" and "Loja Direta — Vender Peixes" or "Inventário de Peixes"
			if activeTab == "Shop" and #currentData.inventory > 0 then
				local sellAll = makeButton(scroll, "Vender Todos os Peixes", UDim2.new(1, -6, 0, 30), UDim2.new(), Color3.fromRGB(215, 145, 40))
				sellAll.Activated:Connect(function()
					FishingController.sellAllFish()
				end)
			end
			if #currentData.inventory == 0 then
				local empty = Instance.new("TextLabel")
				empty.BackgroundTransparency = 1
				empty.Size = UDim2.new(1, -6, 0, 28)
				empty.Font = Enum.Font.Gotham
				empty.TextSize = 12
				empty.TextColor3 = Color3.fromRGB(185, 195, 210)
				empty.Text = "Nenhum peixe no inventário ainda."
				empty.Parent = scroll
			else
				for _, caught in ipairs(currentData.inventory) do
					local def = Fish[caught.fishId]
					local name = def and def.name or caught.fishId
					local rowText = string.format("%s [%s] %.1fcm — $%d", name, caught.variant, caught.lengthCm, caught.value)
					if activeTab == "Shop" then
						local btn = makeButton(scroll, "Vender: " .. rowText, UDim2.new(1, -6, 0, 28), UDim2.new(), Color3.fromRGB(50, 125, 85))
						btn.Activated:Connect(function()
							FishingController.sellFish(caught.uid)
						end)
					else
						local lbl = Instance.new("TextLabel")
						lbl.Size = UDim2.new(1, -6, 0, 26)
						lbl.BackgroundColor3 = Color3.fromRGB(36, 42, 58)
						lbl.TextColor3 = Color3.fromRGB(235, 240, 250)
						lbl.Font = Enum.Font.Gotham
						lbl.TextSize = 12
						lbl.Text = "  " .. rowText
						lbl.TextXAlignment = Enum.TextXAlignment.Left
						lbl.BorderSizePixel = 0
						lbl.Parent = scroll
					end
				end
			end
		elseif activeTab == "Equip" then
			drawerTitle.Text = "Equipamentos (Varas / Iscas / Barcos)"
			for id, def in pairs(Gear) do
				local owned = currentData.ownedGear[id] == true
				local equipped = (currentData.equippedGear :: any)[def.category] == id
				local label = equipped and ("[EQUIPADO] " .. def.name)
					or (owned and ("Equipar: " .. def.name) or string.format("Comprar %s ($%d)", def.name, def.price))
				local color = equipped and Color3.fromRGB(60, 160, 100)
					or (owned and Color3.fromRGB(65, 115, 195) or Color3.fromRGB(130, 90, 215))
				local btn = makeButton(scroll, label, UDim2.new(1, -6, 0, 30), UDim2.new(), color)
				btn.Activated:Connect(function()
					FishingController.buyOrEquipGear(id)
				end)
			end
		elseif activeTab == "Zonas" then
			drawerTitle.Text = "Mapa de Zonas de Pesca"
			for _, zone in pairs(Zones) do
				local unlocked = currentData.unlockedZones[zone.id] == true
				local label = unlocked and ("Viajar: " .. zone.name)
					or string.format("Desbloquear %s ($%d | Nv.%d)", zone.name, zone.requirement.costMoney, zone.requirement.minLevel)
				local color = unlocked and Color3.fromRGB(45, 150, 190) or Color3.fromRGB(95, 85, 120)
				local btn = makeButton(scroll, label, UDim2.new(1, -6, 0, 32), UDim2.new(), color)
				btn.Activated:Connect(function()
					FishingController.selectZone(zone.id)
				end)
			end
		elseif activeTab == "Dex" then
			drawerTitle.Text = "Coleção de Peixes"
			for id, def in pairs(Fish) do
				local count = currentData.collection[id] or 0
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(1, -6, 0, 26)
				lbl.BackgroundColor3 = count > 0 and Color3.fromRGB(40, 58, 74) or Color3.fromRGB(32, 34, 44)
				lbl.TextColor3 = count > 0 and Color3.fromRGB(240, 248, 255) or Color3.fromRGB(140, 145, 160)
				lbl.Font = Enum.Font.Gotham
				lbl.TextSize = 12
				lbl.Text = count > 0 and string.format("  %s (%s) — %dx", def.name, def.rarity, count)
					or string.format("  ??? (%s)", def.rarity)
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.BorderSizePixel = 0
				lbl.Parent = scroll
			end
		end
	end

	local function toggleTab(tab: string)
		activeTab = (activeTab == tab) and nil or tab
		renderDrawer()
	end

	janitor:add(castBtn.Activated:Connect(FishingController.castLine))
	janitor:add(invBtn.Activated:Connect(function() toggleTab("Inv") end))
	janitor:add(shopBtn.Activated:Connect(function() toggleTab("Shop") end))
	janitor:add(gearBtn.Activated:Connect(function() toggleTab("Equip") end))
	janitor:add(zoneBtn.Activated:Connect(function() toggleTab("Zonas") end))
	janitor:add(dexBtn.Activated:Connect(function() toggleTab("Dex") end))

	janitor:add(Remotes.getEvent("FishingDataUpdated").OnClientEvent:Connect(function(data: PlayerSaveData)
		currentData = data
		refreshTopBar()
		if activeTab then
			renderDrawer()
		end
	end))

	janitor:add(Remotes.getEvent("FishingWorldStateUpdated").OnClientEvent:Connect(function(tod: string, weather: string)
		currentTime = tod
		currentWeather = weather
		refreshTopBar()
	end))

	janitor:add(Remotes.getEvent("FishingFeedback").OnClientEvent:Connect(function(ok: boolean, message: string)
		feedbackLabel.Text = "  " .. message
		feedbackLabel.TextColor3 = ok and Color3.fromRGB(165, 255, 195) or Color3.fromRGB(255, 165, 155)
	end))
end

function FishingHudController.Init()
end

function FishingHudController.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildHud(playerGui)
	Logger.info(SCOPE, "FishingHudController iniciado.")
end

return FishingHudController
