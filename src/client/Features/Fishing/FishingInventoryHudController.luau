--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Fish = require(ReplicatedStorage.Shared.Config.Fish)
local FishingMath = require(ReplicatedStorage.Shared.Features.Fishing.FishingMath)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Gear = require(ReplicatedStorage.Shared.Config.Gear)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local FishingController = require(script.Parent.FishingController)

type PlayerSaveData = FishingTypes.PlayerSaveData
type FishRarity = FishingTypes.FishRarity

local SCOPE = "FishingInventoryHudController"

local RARITY_COLORS: { [FishRarity]: Color3 } = {
	Common = Color3.fromRGB(115, 130, 148),
	Uncommon = Color3.fromRGB(72, 185, 110),
	Rare = Color3.fromRGB(72, 145, 235),
	Epic = Color3.fromRGB(155, 90, 225),
	Legendary = Color3.fromRGB(235, 185, 60),
}

local VARIANT_COLORS: { [string]: Color3 } = {
	Normal = Color3.fromRGB(190, 200, 215),
	Giant = Color3.fromRGB(110, 210, 255),
	Shiny = Color3.fromRGB(255, 220, 85),
}

local FishingInventoryHudController = {
	Name = "FishingInventoryHudController",
}

local janitor = Janitor.new()
local currentData: PlayerSaveData? = nil
local selectedSlot = 1 -- 1..4
local isInventoryOpen = false
local activeTab: "Items" | "Accessories" = "Items"
local searchQuery = ""
local sortMode: "PriceDesc" | "PriceAsc" | "Name" = "PriceDesc"
local favorites: { [string]: boolean } = {}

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
	return "$" .. intPart .. (decPart or ".00")
end

local function getCapacity(data: PlayerSaveData?): number
	if not data then
		return FishingMath.BASE_INVENTORY_CAPACITY
	end
	return FishingMath.getInventoryCapacity(
		Gear[data.equippedGear.Rod],
		Gear[data.equippedGear.Bait],
		Gear[data.equippedGear.Boat]
	)
end

local function applyRarityGradient(frame: Frame, accentColor: Color3)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 32, 40)),
		ColorSequenceKeypoint.new(0.58, Color3.fromRGB(32, 35, 44)),
		ColorSequenceKeypoint.new(1, accentColor),
	})
	grad.Parent = frame
end

local function makeSlot(parent: Instance, keyText: string, order: number): (TextButton, UIStroke, TextLabel, TextLabel, TextLabel)
	local btn = Instance.new("TextButton")
	btn.Name = "Slot_" .. keyText
	btn.LayoutOrder = order
	btn.Size = UDim2.new(0, 86, 0, 86)
	btn.BackgroundColor3 = Color3.fromRGB(24, 25, 31)
	btn.BackgroundTransparency = 0.08
	btn.Text = ""
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = btn

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(95, 98, 112)
	stroke.Thickness = 1.6
	stroke.Parent = btn

	local keyLabel = Instance.new("TextLabel")
	keyLabel.Name = "Key"
	keyLabel.BackgroundTransparency = 1
	keyLabel.Position = UDim2.new(0, 7, 0, 4)
	keyLabel.Size = UDim2.new(0, 22, 0, 18)
	keyLabel.Font = Enum.Font.GothamBlack
	keyLabel.TextSize = 16
	keyLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	keyLabel.TextXAlignment = Enum.TextXAlignment.Left
	keyLabel.Text = keyText
	keyLabel.Parent = btn

	local iconLabel = Instance.new("TextLabel")
	iconLabel.Name = "Icon"
	iconLabel.BackgroundTransparency = 1
	iconLabel.Position = UDim2.new(0, 0, 0, 18)
	iconLabel.Size = UDim2.new(1, 0, 0, 34)
	iconLabel.Font = Enum.Font.GothamBold
	iconLabel.TextSize = 26
	iconLabel.TextColor3 = Color3.fromRGB(235, 238, 250)
	iconLabel.Text = ""
	iconLabel.Parent = btn

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "ItemName"
	nameLabel.BackgroundTransparency = 1
	nameLabel.Position = UDim2.new(0, 4, 0, 50)
	nameLabel.Size = UDim2.new(1, -8, 0, 18)
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 10
	nameLabel.TextColor3 = Color3.fromRGB(238, 242, 255)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Text = ""
	nameLabel.Parent = btn

	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "Sub"
	subLabel.BackgroundTransparency = 1
	subLabel.Position = UDim2.new(0, 4, 0, 66)
	subLabel.Size = UDim2.new(1, -8, 0, 16)
	subLabel.Font = Enum.Font.GothamBlack
	subLabel.TextSize = 11
	subLabel.TextColor3 = Color3.fromRGB(135, 225, 130)
	subLabel.Text = ""
	subLabel.Parent = btn

	return btn, stroke, iconLabel, nameLabel, subLabel
end

local function buildUi(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("FishingInventoryHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FishingInventoryHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	-- ===== HOTBAR INFERIOR (Imagem 1) =====
	local hotbarContainer = Instance.new("Frame")
	hotbarContainer.Name = "HotbarContainer"
	hotbarContainer.AnchorPoint = Vector2.new(0.5, 1)
	hotbarContainer.Position = UDim2.new(0.5, 0, 1, -12)
	hotbarContainer.Size = UDim2.new(0, 466, 0, 146)
	hotbarContainer.BackgroundTransparency = 1
	hotbarContainer.Parent = screenGui

	-- Barra da Isca equipada (acima da hotbar)
	local baitBar = Instance.new("Frame")
	baitBar.Name = "BaitBar"
	baitBar.Position = UDim2.new(0, 0, 0, 0)
	baitBar.Size = UDim2.new(1, 0, 0, 48)
	baitBar.BackgroundColor3 = Color3.fromRGB(22, 23, 28)
	baitBar.BackgroundTransparency = 0.14
	baitBar.BorderSizePixel = 0
	baitBar.Parent = hotbarContainer

	local baitCorner = Instance.new("UICorner")
	baitCorner.CornerRadius = UDim.new(0, 4)
	baitCorner.Parent = baitBar

	local baitNameLabel = Instance.new("TextLabel")
	baitNameLabel.BackgroundTransparency = 1
	baitNameLabel.Position = UDim2.new(0, 18, 0, 0)
	baitNameLabel.Size = UDim2.new(0.6, 0, 1, 0)
	baitNameLabel.Font = Enum.Font.GothamBlack
	baitNameLabel.TextSize = 20
	baitNameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	baitNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	baitNameLabel.Text = "Isca de Pão"
	baitNameLabel.Parent = baitBar

	local changeBaitBtn = Instance.new("TextButton")
	changeBaitBtn.BackgroundTransparency = 1
	changeBaitBtn.AnchorPoint = Vector2.new(1, 0.5)
	changeBaitBtn.Position = UDim2.new(1, -18, 0.5, 0)
	changeBaitBtn.Size = UDim2.new(0, 120, 0, 28)
	changeBaitBtn.Font = Enum.Font.GothamMedium
	changeBaitBtn.TextSize = 15
	changeBaitBtn.TextColor3 = Color3.fromRGB(225, 228, 238)
	changeBaitBtn.TextXAlignment = Enum.TextXAlignment.Right
	changeBaitBtn.Text = "Mudar a isca"
	changeBaitBtn.Parent = baitBar

	-- Linha dos 5 slots (1, 2, 3, 4, T)
	local slotsRow = Instance.new("Frame")
	slotsRow.Name = "SlotsRow"
	slotsRow.Position = UDim2.new(0, 0, 0, 58)
	slotsRow.Size = UDim2.new(1, 0, 0, 88)
	slotsRow.BackgroundTransparency = 1
	slotsRow.Parent = hotbarContainer

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 9)
	rowLayout.Parent = slotsRow

	local slot1Btn, slot1Stroke, slot1Icon, slot1Name, slot1Sub = makeSlot(slotsRow, "1", 1)
	local slot2Btn, slot2Stroke, slot2Icon, slot2Name, slot2Sub = makeSlot(slotsRow, "2", 2)
	local slot3Btn, slot3Stroke, slot3Icon, slot3Name, slot3Sub = makeSlot(slotsRow, "3", 3)
	local slot4Btn, slot4Stroke, slot4Icon, slot4Name, slot4Sub = makeSlot(slotsRow, "4", 4)
	local slotTBtn, slotTStroke, slotTIcon, slotTName, slotTSub = makeSlot(slotsRow, "T", 5)

	slotTIcon.Text = "📦"
	slotTIcon.Position = UDim2.new(0, 0, 0, 20)
	slotTName.Text = ""
	slotTSub.TextColor3 = Color3.fromRGB(235, 238, 248)
	slotTSub.Text = "0/15"

	-- ===== MODAL MEU INVENTÁRIO (Imagem 2) =====
	local modal = Instance.new("Frame")
	modal.Name = "InventoryModal"
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.new(0.5, 0, 0.45, 0)
	modal.Size = UDim2.new(0, 740, 0, 460)
	modal.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
	modal.BackgroundTransparency = 0.04
	modal.BorderSizePixel = 0
	modal.Visible = false
	modal.Parent = screenGui

	local modalCorner = Instance.new("UICorner")
	modalCorner.CornerRadius = UDim.new(0, 10)
	modalCorner.Parent = modal

	local modalStroke = Instance.new("UIStroke")
	modalStroke.Color = Color3.fromRGB(68, 76, 98)
	modalStroke.Thickness = 2
	modalStroke.Parent = modal

	-- Header
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 48)
	header.BackgroundColor3 = Color3.fromRGB(30, 38, 58)
	header.BorderSizePixel = 0
	header.Parent = modal

	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 10)
	headerCorner.Parent = header

	local headerFix = Instance.new("Frame")
	headerFix.Position = UDim2.new(0, 0, 1, -10)
	headerFix.Size = UDim2.new(1, 0, 0, 10)
	headerFix.BackgroundColor3 = Color3.fromRGB(30, 38, 58)
	headerFix.BorderSizePixel = 0
	headerFix.Parent = header

	-- Faixa vermelha/branca de destaque sob o header (igual à referência)
	local stripe = Instance.new("Frame")
	stripe.Position = UDim2.new(0, 0, 0, 48)
	stripe.Size = UDim2.new(1, 0, 0, 4)
	stripe.BackgroundColor3 = Color3.fromRGB(215, 72, 72)
	stripe.BorderSizePixel = 0
	stripe.Parent = modal

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.new(0, 20, 0, 0)
	title.Size = UDim2.new(0, 180, 1, 0)
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 22
	title.TextColor3 = Color3.fromRGB(255, 255, 255)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "Meu Inventário"
	title.Parent = header

	local itemsTabBtn = Instance.new("TextButton")
	itemsTabBtn.Position = UDim2.new(0, 224, 0, 7)
	itemsTabBtn.Size = UDim2.new(0, 106, 0, 34)
	itemsTabBtn.BackgroundColor3 = Color3.fromRGB(64, 68, 92)
	itemsTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	itemsTabBtn.Font = Enum.Font.GothamBold
	itemsTabBtn.TextSize = 16
	itemsTabBtn.Text = "Itens"
	itemsTabBtn.BorderSizePixel = 0
	itemsTabBtn.Parent = header

	local itemsTabStroke = Instance.new("UIStroke")
	itemsTabStroke.Color = Color3.fromRGB(165, 170, 210)
	itemsTabStroke.Thickness = 1.6
	itemsTabStroke.Parent = itemsTabBtn

	local accTabBtn = Instance.new("TextButton")
	accTabBtn.Position = UDim2.new(0, 338, 0, 7)
	accTabBtn.Size = UDim2.new(0, 126, 0, 34)
	accTabBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
	accTabBtn.TextColor3 = Color3.fromRGB(180, 185, 205)
	accTabBtn.Font = Enum.Font.GothamBold
	accTabBtn.TextSize = 16
	accTabBtn.Text = "Acessórios"
	accTabBtn.BorderSizePixel = 0
	accTabBtn.Parent = header

	local accTabStroke = Instance.new("UIStroke")
	accTabStroke.Color = Color3.fromRGB(78, 84, 102)
	accTabStroke.Thickness = 1.2
	accTabStroke.Parent = accTabBtn

	local countLabel = Instance.new("TextLabel")
	countLabel.BackgroundTransparency = 1
	countLabel.AnchorPoint = Vector2.new(1, 0)
	countLabel.Position = UDim2.new(1, -56, 0, 0)
	countLabel.Size = UDim2.new(0, 140, 1, 0)
	countLabel.Font = Enum.Font.GothamBold
	countLabel.TextSize = 17
	countLabel.TextColor3 = Color3.fromRGB(205, 212, 228)
	countLabel.TextXAlignment = Enum.TextXAlignment.Right
	countLabel.Text = "0 / 15 itens"
	countLabel.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -14, 0.5, 0)
	closeBtn.Size = UDim2.new(0, 32, 0, 32)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Font = Enum.Font.GothamBlack
	closeBtn.TextSize = 22
	closeBtn.TextColor3 = Color3.fromRGB(235, 240, 250)
	closeBtn.Text = "X"
	closeBtn.Parent = header

	-- Barra de ferramentas (Venda Rápida | Busca | Classificar)
	local toolbar = Instance.new("Frame")
	toolbar.Position = UDim2.new(0, 16, 0, 62)
	toolbar.Size = UDim2.new(1, -32, 0, 34)
	toolbar.BackgroundTransparency = 1
	toolbar.Parent = modal

	local quickSellBtn = Instance.new("TextButton")
	quickSellBtn.Position = UDim2.new(0, 0, 0, 0)
	quickSellBtn.Size = UDim2.new(0, 136, 1, 0)
	quickSellBtn.BackgroundColor3 = Color3.fromRGB(48, 42, 28)
	quickSellBtn.TextColor3 = Color3.fromRGB(245, 200, 95)
	quickSellBtn.Font = Enum.Font.GothamBold
	quickSellBtn.TextSize = 13
	quickSellBtn.Text = "💰 Venda Rápida"
	quickSellBtn.BorderSizePixel = 0
	quickSellBtn.Parent = toolbar
	local qsCorner = Instance.new("UICorner"); qsCorner.CornerRadius = UDim.new(0, 5); qsCorner.Parent = quickSellBtn
	local qsStroke = Instance.new("UIStroke"); qsStroke.Color = Color3.fromRGB(145, 118, 52); qsStroke.Thickness = 1.2; qsStroke.Parent = quickSellBtn

	local searchBox = Instance.new("TextBox")
	searchBox.Position = UDim2.new(0, 146, 0, 0)
	searchBox.Size = UDim2.new(0, 260, 1, 0)
	searchBox.BackgroundColor3 = Color3.fromRGB(32, 34, 42)
	searchBox.TextColor3 = Color3.fromRGB(245, 248, 255)
	searchBox.PlaceholderColor3 = Color3.fromRGB(145, 150, 168)
	searchBox.PlaceholderText = "  Item ou mutação..."
	searchBox.Text = ""
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 14
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ClearTextOnFocus = false
	searchBox.BorderSizePixel = 0
	searchBox.Parent = toolbar
	local sbCorner = Instance.new("UICorner"); sbCorner.CornerRadius = UDim.new(0, 5); sbCorner.Parent = searchBox
	local sbStroke = Instance.new("UIStroke"); sbStroke.Color = Color3.fromRGB(72, 76, 92); sbStroke.Thickness = 1.2; sbStroke.Parent = searchBox

	local sortBtn = Instance.new("TextButton")
	sortBtn.Position = UDim2.new(0, 416, 0, 0)
	sortBtn.Size = UDim2.new(0, 168, 1, 0)
	sortBtn.BackgroundColor3 = Color3.fromRGB(32, 34, 42)
	sortBtn.TextColor3 = Color3.fromRGB(235, 238, 248)
	sortBtn.Font = Enum.Font.GothamBold
	sortBtn.TextSize = 13
	sortBtn.Text = "Classificar: Mais $"
	sortBtn.BorderSizePixel = 0
	sortBtn.Parent = toolbar
	local stCorner = Instance.new("UICorner"); stCorner.CornerRadius = UDim.new(0, 5); stCorner.Parent = sortBtn
	local stStroke = Instance.new("UIStroke"); stStroke.Color = Color3.fromRGB(72, 76, 92); stStroke.Thickness = 1.2; stStroke.Parent = sortBtn

	-- Grade de 4 colunas
	local gridScroll = Instance.new("ScrollingFrame")
	gridScroll.Position = UDim2.new(0, 16, 0, 108)
	gridScroll.Size = UDim2.new(1, -32, 1, -122)
	gridScroll.BackgroundTransparency = 1
	gridScroll.BorderSizePixel = 0
	gridScroll.ScrollBarThickness = 6
	gridScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	gridScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	gridScroll.Parent = modal

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 166, 0, 162)
	grid.CellPadding = UDim2.new(0, 10, 0, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridScroll

	local function refreshHotbar()
		local rodDef = currentData and Gear[currentData.equippedGear.Rod] or Gear.StarterRod
		local baitDef = currentData and Gear[currentData.equippedGear.Bait] or Gear.SimpleBait
		local boatDef = currentData and Gear[currentData.equippedGear.Boat] or Gear.NoBoat

		baitNameLabel.Text = baitDef and baitDef.name or "Sem isca"
		baitBar.Visible = (selectedSlot == 1)

		slot1Icon.Text = "🎣"
		slot1Name.Text = rodDef and rodDef.name or "Vara"
		slot1Sub.Text = rodDef and formatMoney(rodDef.price) or ""

		slot2Icon.Text = "🪱"
		slot2Name.Text = baitDef and baitDef.name or "Isca"
		slot2Sub.Text = baitDef and formatMoney(baitDef.price) or ""

		slot3Icon.Text = "🚤"
		slot3Name.Text = boatDef and boatDef.name or "Barco"
		slot3Sub.Text = boatDef and (boatDef.price > 0 and formatMoney(boatDef.price) or "Base") or ""

		local topFish = currentData and currentData.inventory[1] or nil
		if topFish then
			local fDef = Fish[topFish.fishId]
			slot4Icon.Text = "🐟"
			slot4Name.Text = string.format("[%s] %s", topFish.variant, fDef and fDef.name or topFish.fishId)
			slot4Sub.Text = formatMoney(topFish.value)
		else
			slot4Icon.Text = "🐟"
			slot4Name.Text = "Vazio"
			slot4Sub.Text = ""
		end

		local count = currentData and #currentData.inventory or 0
		local cap = getCapacity(currentData)
		slotTSub.Text = string.format("%d/%d", count, cap)
		countLabel.Text = string.format("%d / %d itens", count, cap)

		-- Destaque do slot selecionado
		local strokes = { slot1Stroke, slot2Stroke, slot3Stroke, slot4Stroke }
		for i, stroke in ipairs(strokes) do
			if i == selectedSlot then
				stroke.Color = Color3.fromRGB(220, 200, 255)
				stroke.Thickness = 3
			else
				stroke.Color = Color3.fromRGB(95, 98, 112)
				stroke.Thickness = 1.6
			end
		end
		slotTStroke.Color = isInventoryOpen and Color3.fromRGB(220, 200, 255) or Color3.fromRGB(95, 98, 112)
		slotTStroke.Thickness = isInventoryOpen and 3 or 1.6
	end

	local function clearGrid()
		for _, child in ipairs(gridScroll:GetChildren()) do
			if not child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end
	end

	local renderGrid: () -> ()

	local function createCard(
		order: number,
		cardId: string,
		iconText: string,
		badgeText: string,
		nameText: string,
		variantText: string?,
		variantColor: Color3?,
		priceText: string,
		accentColor: Color3,
		onClick: () -> ()
	)
		local card = Instance.new("TextButton")
		card.LayoutOrder = order
		card.BackgroundColor3 = Color3.fromRGB(30, 32, 40)
		card.Text = ""
		card.BorderSizePixel = 0
		card.AutoButtonColor = true
		card.Parent = gridScroll

		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 6)
		cCorner.Parent = card

		local cStroke = Instance.new("UIStroke")
		cStroke.Color = accentColor
		cStroke.Thickness = 1.4
		cStroke.Transparency = 0.25
		cStroke.Parent = card

		applyRarityGradient(card :: any, accentColor)

		-- Favorito (topo esquerdo)
		local favBtn = Instance.new("TextButton")
		favBtn.Position = UDim2.new(0, 6, 0, 5)
		favBtn.Size = UDim2.new(0, 24, 0, 24)
		favBtn.BackgroundTransparency = 1
		favBtn.Text = favorites[cardId] and "♥" or "♡"
		favBtn.TextColor3 = favorites[cardId] and Color3.fromRGB(255, 110, 120) or Color3.fromRGB(200, 205, 220)
		favBtn.Font = Enum.Font.GothamBold
		favBtn.TextSize = 18
		favBtn.Parent = card

		favBtn.Activated:Connect(function()
			favorites[cardId] = not favorites[cardId]
			favBtn.Text = favorites[cardId] and "♥" or "♡"
			favBtn.TextColor3 = favorites[cardId] and Color3.fromRGB(255, 110, 120) or Color3.fromRGB(200, 205, 220)
		end)

		-- Badge (topo direito)
		local badge = Instance.new("TextLabel")
		badge.Position = UDim2.new(1, -30, 0, 6)
		badge.Size = UDim2.new(0, 24, 0, 22)
		badge.BackgroundColor3 = Color3.fromRGB(18, 20, 26)
		badge.BackgroundTransparency = 0.35
		badge.Text = badgeText
		badge.TextSize = 13
		badge.Font = Enum.Font.GothamBold
		badge.TextColor3 = Color3.fromRGB(240, 245, 255)
		badge.Parent = card
		local bCorner = Instance.new("UICorner"); bCorner.CornerRadius = UDim.new(0, 4); bCorner.Parent = badge

		-- Ícone central
		local icon = Instance.new("TextLabel")
		icon.Position = UDim2.new(0, 0, 0, 26)
		icon.Size = UDim2.new(1, 0, 0, 56)
		icon.BackgroundTransparency = 1
		icon.Text = iconText
		icon.TextSize = 42
		icon.Font = Enum.Font.GothamBold
		icon.Parent = card

		-- Variante
		if variantText and variantText ~= "" then
			local vLbl = Instance.new("TextLabel")
			vLbl.Position = UDim2.new(0, 6, 0, 86)
			vLbl.Size = UDim2.new(1, -12, 0, 16)
			vLbl.BackgroundTransparency = 1
			vLbl.Text = variantText
			vLbl.Font = Enum.Font.GothamBold
			vLbl.TextSize = 12
			vLbl.TextColor3 = variantColor or Color3.fromRGB(235, 235, 245)
			vLbl.Parent = card
		end

		-- Nome
		local nLbl = Instance.new("TextLabel")
		nLbl.Position = UDim2.new(0, 6, 0, 104)
		nLbl.Size = UDim2.new(1, -12, 0, 22)
		nLbl.BackgroundTransparency = 1
		nLbl.Text = nameText
		nLbl.Font = Enum.Font.GothamBold
		nLbl.TextSize = 14
		nLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		nLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nLbl.Parent = card

		-- Preço verde
		local pLbl = Instance.new("TextLabel")
		pLbl.Position = UDim2.new(0, 6, 0, 130)
		pLbl.Size = UDim2.new(1, -12, 0, 22)
		pLbl.BackgroundTransparency = 1
		pLbl.Text = priceText
		pLbl.Font = Enum.Font.GothamBlack
		pLbl.TextSize = 15
		pLbl.TextColor3 = Color3.fromRGB(130, 230, 118)
		pLbl.Parent = card

		card.Activated:Connect(onClick)
	end

	renderGrid = function()
		clearGrid()
		modal.Visible = isInventoryOpen
		if not isInventoryOpen or not currentData then
			return
		end

		-- Estilo das abas
		local onItems = activeTab == "Items"
		itemsTabBtn.BackgroundColor3 = onItems and Color3.fromRGB(64, 68, 92) or Color3.fromRGB(36, 40, 52)
		itemsTabBtn.TextColor3 = onItems and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 185, 205)
		itemsTabStroke.Color = onItems and Color3.fromRGB(165, 170, 210) or Color3.fromRGB(78, 84, 102)

		accTabBtn.BackgroundColor3 = (not onItems) and Color3.fromRGB(64, 68, 92) or Color3.fromRGB(36, 40, 52)
		accTabBtn.TextColor3 = (not onItems) and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(180, 185, 205)
		accTabStroke.Color = (not onItems) and Color3.fromRGB(165, 170, 210) or Color3.fromRGB(78, 84, 102)

		local query = string.lower(searchQuery)

		if onItems then
			local items = {}
			for _, caught in ipairs(currentData.inventory) do
				local def = Fish[caught.fishId]
				local name = def and def.name or caught.fishId
				local hay = string.lower(name .. " " .. caught.variant .. " " .. (def and def.rarity or ""))
				if query == "" or string.find(hay, query, 1, true) then
					table.insert(items, { caught = caught, def = def, name = name })
				end
			end

			table.sort(items, function(a, b)
				if sortMode == "PriceDesc" then
					return a.caught.value > b.caught.value
				elseif sortMode == "PriceAsc" then
					return a.caught.value < b.caught.value
				end
				return a.name < b.name
			end)

			for idx, entry in ipairs(items) do
				local rarity: FishRarity = entry.def and entry.def.rarity or "Common"
				local accent = RARITY_COLORS[rarity] or RARITY_COLORS.Common
				local varTag = entry.caught.variant ~= "Normal" and ("[" .. entry.caught.variant .. "]") or ("[" .. rarity .. "]")
				local varColor = entry.caught.variant ~= "Normal" and (VARIANT_COLORS[entry.caught.variant] or accent) or accent
				createCard(
					idx,
					entry.caught.uid,
					"🐟",
					"🐟",
					entry.name,
					varTag,
					varColor,
					formatMoney(entry.caught.value),
					accent,
					function()
						FishingController.sellFish(entry.caught.uid)
					end
				)
			end
		else
			local gearList = {}
			for id, def in pairs(Gear) do
				local hay = string.lower(def.name .. " " .. def.category)
				if query == "" or string.find(hay, query, 1, true) then
					table.insert(gearList, { id = id, def = def })
				end
			end
			table.sort(gearList, function(a, b)
				return a.def.price < b.def.price
			end)

			for idx, entry in ipairs(gearList) do
				local owned = currentData.ownedGear[entry.id] == true
				local equipped = (currentData.equippedGear :: any)[entry.def.category] == entry.id
				local icon = entry.def.category == "Rod" and "🎣" or (entry.def.category == "Bait" and "🪱" or "🚤")
				local statusTag = equipped and "[EQUIPADO]" or (owned and "[POSSUI]" or "[COMPRAR]")
				local accent = equipped and Color3.fromRGB(90, 215, 130)
					or (owned and Color3.fromRGB(85, 145, 235) or Color3.fromRGB(150, 95, 225))
				local priceLabel = equipped and "Em uso" or (owned and "Equipar" or formatMoney(entry.def.price))
				createCard(
					idx,
					entry.id,
					icon,
					icon,
					entry.def.name,
					statusTag,
					accent,
					priceLabel,
					accent,
					function()
						FishingController.buyOrEquipGear(entry.id)
					end
				)
			end
		end
	end

	local function toggleInventory(forceTab: ("Items" | "Accessories")?)
		if forceTab then
			activeTab = forceTab
			isInventoryOpen = true
		else
			isInventoryOpen = not isInventoryOpen
		end
		refreshHotbar()
		renderGrid()
	end

	janitor:add(slot1Btn.Activated:Connect(function() selectedSlot = 1; refreshHotbar() end))
	janitor:add(slot2Btn.Activated:Connect(function() selectedSlot = 2; refreshHotbar() end))
	janitor:add(slot3Btn.Activated:Connect(function() selectedSlot = 3; refreshHotbar() end))
	janitor:add(slot4Btn.Activated:Connect(function() selectedSlot = 4; refreshHotbar() end))
	janitor:add(slotTBtn.Activated:Connect(function() toggleInventory(nil) end))
	janitor:add(changeBaitBtn.Activated:Connect(function() toggleInventory("Accessories") end))

	janitor:add(closeBtn.Activated:Connect(function() isInventoryOpen = false; refreshHotbar(); renderGrid() end))
	janitor:add(itemsTabBtn.Activated:Connect(function() activeTab = "Items"; renderGrid() end))
	janitor:add(accTabBtn.Activated:Connect(function() activeTab = "Accessories"; renderGrid() end))
	janitor:add(quickSellBtn.Activated:Connect(FishingController.sellAllFish))

	janitor:add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		searchQuery = searchBox.Text
		renderGrid()
	end))

	janitor:add(sortBtn.Activated:Connect(function()
		if sortMode == "PriceDesc" then
			sortMode = "PriceAsc"
			sortBtn.Text = "Classificar: Menos $"
		elseif sortMode == "PriceAsc" then
			sortMode = "Name"
			sortBtn.Text = "Classificar: Nome"
		else
			sortMode = "PriceDesc"
			sortBtn.Text = "Classificar: Mais $"
		end
		renderGrid()
	end))

	janitor:add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.T then
			toggleInventory(nil)
		elseif input.KeyCode == Enum.KeyCode.One then
			selectedSlot = 1; refreshHotbar()
		elseif input.KeyCode == Enum.KeyCode.Two then
			selectedSlot = 2; refreshHotbar()
		elseif input.KeyCode == Enum.KeyCode.Three then
			selectedSlot = 3; refreshHotbar()
		elseif input.KeyCode == Enum.KeyCode.Four then
			selectedSlot = 4; refreshHotbar()
		end
	end))

	janitor:add(Remotes.getEvent("FishingDataUpdated").OnClientEvent:Connect(function(data: PlayerSaveData)
		currentData = data
		refreshHotbar()
		if isInventoryOpen then
			renderGrid()
		end
	end))

	refreshHotbar()
end

function FishingInventoryHudController.Init()
end

function FishingInventoryHudController.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildUi(playerGui)
	Logger.info(SCOPE, "FishingInventoryHudController iniciado (tecla T abre Meu Inventário).")
end

return FishingInventoryHudController
