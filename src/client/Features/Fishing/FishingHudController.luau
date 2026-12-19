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

local function getLuckPercentFromData(data: PlayerSaveData): number
	local rod = Gear[data.equippedGear.Rod]
	local bait = Gear[data.equippedGear.Bait]
	local boat = Gear[data.equippedGear.Boat]
	local mult = (rod and rod.rarityBonus or 1)
		* (bait and bait.rarityBonus or 1)
		* (boat and boat.rarityBonus or 1)
	local basePercent = math.floor(mult * 100 + 0.5)
	return basePercent + (data.luckBonusPercent or 0)
end

local function formatMoney(amount: number): string
	local formatted = string.format("%.2f", amount)
	local intPart, decPart = string.match(formatted, "^(%-?%d+)(%.%d+)$")
	if not intPart then
		return formatted
	end
	while true do
		local nextStr, k = string.gsub(intPart, "^(%-?%d+)(%d%d%d)", "%1,%2")
		intPart = nextStr
		if k == 0 then
			break
		end
	end
	return intPart .. (decPart or ".00")
end

local function makeStatRow(
	parent: Instance,
	rowName: string,
	order: number,
	iconText: string,
	initialValue: string,
	textColor: Color3,
	plusBgColor: Color3
): (TextLabel, TextButton)
	local row = Instance.new("Frame")
	row.Name = rowName
	row.LayoutOrder = order
	row.Size = UDim2.new(0, 260, 0, 40)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = row

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.LayoutOrder = 1
	icon.Size = UDim2.new(0, 34, 0, 34)
	icon.BackgroundTransparency = 1
	icon.Text = iconText
	icon.TextSize = 26
	icon.Font = Enum.Font.GothamBold
	icon.Parent = row

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.LayoutOrder = 2
	valueLabel.AutomaticSize = Enum.AutomaticSize.X
	valueLabel.Size = UDim2.new(0, 0, 0, 36)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Text = initialValue
	valueLabel.TextColor3 = textColor
	valueLabel.Font = Enum.Font.GothamBlack
	valueLabel.TextSize = 26
	valueLabel.TextXAlignment = Enum.TextXAlignment.Left
	valueLabel.Parent = row

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(16, 20, 24)
	stroke.Thickness = 2.4
	stroke.Transparency = 0.05
	stroke.Parent = valueLabel

	local plusBtn = Instance.new("TextButton")
	plusBtn.Name = "PlusButton"
	plusBtn.LayoutOrder = 3
	plusBtn.Size = UDim2.new(0, 22, 0, 22)
	plusBtn.BackgroundColor3 = plusBgColor
	plusBtn.Text = "+"
	plusBtn.TextColor3 = Color3.fromRGB(18, 28, 22)
	plusBtn.Font = Enum.Font.GothamBlack
	plusBtn.TextSize = 18
	plusBtn.BorderSizePixel = 0
	plusBtn.AutoButtonColor = true
	plusBtn.Parent = row

	local plusCorner = Instance.new("UICorner")
	plusCorner.CornerRadius = UDim.new(0, 3)
	plusCorner.Parent = plusBtn

	return valueLabel, plusBtn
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

	-- HUD flutuante de Sorte / Gemas / Dinheiro (estilo limpo sem caixa de fundo)
	local statsStack = Instance.new("Frame")
	statsStack.Name = "CurrencyHud"
	statsStack.Position = UDim2.new(0, 18, 0, 18)
	statsStack.Size = UDim2.new(0, 280, 0, 132)
	statsStack.BackgroundTransparency = 1
	statsStack.Parent = screenGui

	local stackLayout = Instance.new("UIListLayout")
	stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
	stackLayout.Padding = UDim.new(0, 4)
	stackLayout.Parent = statsStack

	local luckValueLabel, luckPlusBtn = makeStatRow(
		statsStack,
		"LuckRow",
		1,
		"🍀",
		"100%",
		Color3.fromRGB(92, 212, 108),
		Color3.fromRGB(58, 175, 86)
	)
	local gemsValueLabel, gemsPlusBtn = makeStatRow(
		statsStack,
		"GemsRow",
		2,
		"💎",
		"0",
		Color3.fromRGB(135, 192, 255),
		Color3.fromRGB(108, 162, 212)
	)
	local moneyValueLabel, moneyPlusBtn = makeStatRow(
		statsStack,
		"MoneyRow",
		3,
		"💵",
		"0.00",
		Color3.fromRGB(158, 224, 152),
		Color3.fromRGB(104, 182, 118)
	)

	-- Linha compacta de nível / inventário / horário / clima
	local statsLabel = Instance.new("TextLabel")
	statsLabel.BackgroundTransparency = 1
	statsLabel.Position = UDim2.new(0, 18, 0, 154)
	statsLabel.Size = UDim2.new(0, 320, 0, 20)
	statsLabel.Font = Enum.Font.GothamBold
	statsLabel.TextSize = 13
	statsLabel.TextColor3 = Color3.fromRGB(235, 242, 255)
	statsLabel.TextXAlignment = Enum.TextXAlignment.Left
	statsLabel.Text = "Nv. 1  |  Inv: 0/15  |  Day / Sunny"
	statsLabel.Parent = screenGui

	local infoStroke = Instance.new("UIStroke")
	infoStroke.Color = Color3.fromRGB(16, 20, 24)
	infoStroke.Thickness = 1.6
	infoStroke.Parent = statsLabel

	-- Feedback flutuante
	local feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
	feedbackLabel.BackgroundTransparency = 0.25
	feedbackLabel.Position = UDim2.new(0, 18, 0, 178)
	feedbackLabel.Size = UDim2.new(0, 360, 0, 24)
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

	janitor:add(luckPlusBtn.Activated:Connect(function()
		feedbackLabel.Text = "  Boost de Sorte em breve (conectável à loja/gemas)."
		feedbackLabel.TextColor3 = Color3.fromRGB(150, 255, 165)
	end))
	janitor:add(gemsPlusBtn.Activated:Connect(function()
		feedbackLabel.Text = "  Loja de Gemas (Developer Products) em breve."
		feedbackLabel.TextColor3 = Color3.fromRGB(150, 205, 255)
	end))
	janitor:add(moneyPlusBtn.Activated:Connect(function()
		activeTab = "Shop"
		feedbackLabel.Text = "  Venda peixes na Loja para ganhar dinheiro!"
		feedbackLabel.TextColor3 = Color3.fromRGB(175, 245, 165)
	end))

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
		luckValueLabel.Text = string.format("%d%%", getLuckPercentFromData(currentData))
		gemsValueLabel.Text = string.format("%d", currentData.gems or 0)
		moneyValueLabel.Text = formatMoney(currentData.money or 0)
		statsLabel.Text = string.format(
			"Nv. %d  |  Inv: %d/%d  |  %s / %s",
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
