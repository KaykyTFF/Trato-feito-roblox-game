--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ExpertsConfig = require(ReplicatedStorage.Shared.Config.Experts)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local PawnShopController = require(script.Parent.PawnShopController)

type PublicOfferView = PawnShopTypes.PublicOfferView
type PublicStockItem = PawnShopTypes.PublicStockItem
type DaySummary = PawnShopTypes.DaySummary
type ItemRarity = PawnShopTypes.ItemRarity
type ItemCategory = PawnShopTypes.ItemCategory
type ItemCondition = PawnShopTypes.ItemCondition

local SCOPE = "PawnShopGuiController"

local RARITY_META: { [ItemRarity]: { label: string, color: Color3 } } = {
	Common = { label = "COMUM", color = Color3.fromRGB(165, 174, 192) },
	Uncommon = { label = "INCOMUM", color = Color3.fromRGB(76, 198, 122) },
	Rare = { label = "RARO", color = Color3.fromRGB(74, 152, 245) },
	Epic = { label = "ÉPICO", color = Color3.fromRGB(182, 102, 248) },
	Legendary = { label = "LENDÁRIO", color = Color3.fromRGB(248, 192, 62) },
}

local CATEGORY_LABELS: { [ItemCategory]: string } = {
	Antiques = "Antiguidade",
	Electronics = "Eletrônico",
	Jewelry = "Joia",
	Art = "Arte",
	Collectibles = "Colecionável",
}

local CONDITION_META: { [ItemCondition]: { label: string, color: Color3 } } = {
	Damaged = { label = "Danificado", color = Color3.fromRGB(218, 86, 86) },
	Worn = { label = "Usado", color = Color3.fromRGB(228, 168, 72) },
	Good = { label = "Bom", color = Color3.fromRGB(92, 192, 132) },
	Mint = { label = "Impecável", color = Color3.fromRGB(78, 178, 242) },
}

local VERDICT_META: { [string]: { label: string, color: Color3 } } = {
	Authentic = { label = "AUTÊNTICO", color = Color3.fromRGB(76, 206, 124) },
	SuspectFake = { label = "SUSPEITA DE FALSO", color = Color3.fromRGB(232, 78, 78) },
	Suspicious = { label = "SUSPEITO", color = Color3.fromRGB(240, 178, 66) },
	Fake = { label = "FALSO", color = Color3.fromRGB(232, 78, 78) },
	Inconclusive = { label = "INCONCLUSIVO", color = Color3.fromRGB(165, 176, 198) },
}

local PawnShopGuiController = {
	Name = "PawnShopGuiController",
}

local janitor = Janitor.new()
local currentState: any = nil
local currentOffer: PublicOfferView? = nil
local activeDrawer: "Stock" | "Upgrades" | nil = nil
local isBehindCounter = false
local lastAnimatedOfferId: string? = nil

local function checkBehindCounter(): boolean
	local player = Players.LocalPlayer
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local map = workspace:FindFirstChild("Map")
	if not hrp or not hrp:IsA("BasePart") or not map then
		return false
	end

	-- Busca ShopZones tanto dentro de PlayerPawnShop quanto direto em Workspace.Map (funciona agrupado ou desagrupado).
	local shop = map:FindFirstChild("PlayerPawnShop")
	local shopZones = (shop and shop:FindFirstChild("ShopZones")) or map:FindFirstChild("ShopZones")
	local playerZone = shopZones and shopZones:FindFirstChild("PlayerZone")
	local hitbox = playerZone and playerZone:FindFirstChild("HitboxVolume")
	if hitbox and hitbox:IsA("BasePart") then
		local lp = hitbox.CFrame:PointToObjectSpace(hrp.Position)
		local half = hitbox.Size * 0.5
		return math.abs(lp.X) <= half.X
			and math.abs(lp.Z) <= half.Z
			and math.abs(lp.Y) <= (half.Y + 2.0)
	end

	-- Fallback caso a zona seja removida
	local counter = (shop and shop:FindFirstChild("Counter")) or map:FindFirstChild("Counter")
	if not counter or not counter:IsA("BasePart") then
		return false
	end

	local localPos = counter.CFrame:PointToObjectSpace(hrp.Position)
	local withinWidth = math.abs(localPos.X) <= (counter.Size.X * 0.5 + 2.5)
	local behindDepth = localPos.Z <= -0.5 and localPos.Z >= -9.0
	local sameFloor = math.abs(localPos.Y) <= 8
	return withinWidth and behindDepth and sameFloor
end

local function formatMoney(amount: number): string
	local formatted = string.format("%d", math.floor(amount + 0.5))
	while true do
		local nextStr, k = string.gsub(formatted, "^(%-?%d+)(%d%d%d)", "%1,%2")
		formatted = nextStr
		if k == 0 then
			break
		end
	end
	return "$" .. formatted
end

local function addCorner(parent: Instance, radius: number): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function lighten(color: Color3, factor: number): Color3
	return color:Lerp(Color3.fromRGB(255, 255, 255), factor)
end

local function makeButton(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2,
	color: Color3,
	textSize: number?,
	radius: number?
): TextButton
	local btn = Instance.new("TextButton")
	btn.Text = text
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.AutoButtonColor = false
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = textSize or 13
	btn.BorderSizePixel = 0
	btn.Parent = parent
	addCorner(btn, radius or 8)

	local hoverColor = lighten(color, 0.14)
	janitor:add(btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = hoverColor }):Play()
	end))
	janitor:add(btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = color }):Play()
	end))
	return btn
end

local function makePill(parent: Instance, text: string, bgColor: Color3, textColor: Color3): TextLabel
	local pill = Instance.new("TextLabel")
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.new(0, 0, 0, 22)
	pill.BackgroundColor3 = bgColor
	pill.BorderSizePixel = 0
	pill.Font = Enum.Font.GothamBlack
	pill.TextSize = 11
	pill.TextColor3 = textColor
	pill.Text = text
	pill.Parent = parent
	addCorner(pill, 6)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 9)
	pad.PaddingRight = UDim.new(0, 9)
	pad.Parent = pill
	return pill
end

local function buildUi(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("PawnShopHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "PawnShopHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	-- ===== TOP HUD (Dinheiro, Reputação, Dia, Estoque) =====
	local topLabel = Instance.new("TextLabel")
	topLabel.Position = UDim2.new(0, 20, 0, 18)
	topLabel.Size = UDim2.new(0, 500, 0, 32)
	topLabel.BackgroundTransparency = 1
	topLabel.Font = Enum.Font.GothamBlack
	topLabel.TextSize = 22
	topLabel.TextColor3 = Color3.fromRGB(155, 228, 148)
	topLabel.TextXAlignment = Enum.TextXAlignment.Left
	topLabel.Text = "$500  |  Rep: 0  |  Dia 1  |  Estoque: 0/10"
	topLabel.ZIndex = 2
	topLabel.Parent = screenGui
	local topStroke = Instance.new("UIStroke")
	topStroke.Color = Color3.fromRGB(14, 18, 22)
	topStroke.Thickness = 2.2
	topStroke.Parent = topLabel

	local feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.Position = UDim2.new(0, 20, 0, 54)
	feedbackLabel.Size = UDim2.new(0, 500, 0, 26)
	feedbackLabel.BackgroundColor3 = Color3.fromRGB(20, 23, 32)
	feedbackLabel.BackgroundTransparency = 0.2
	feedbackLabel.Font = Enum.Font.GothamMedium
	feedbackLabel.TextSize = 12
	feedbackLabel.TextColor3 = Color3.fromRGB(225, 235, 250)
	feedbackLabel.TextXAlignment = Enum.TextXAlignment.Left
	feedbackLabel.Text = "  Aguarde um cliente ou clique em 'Próximo Cliente'."
	feedbackLabel.BorderSizePixel = 0
	feedbackLabel.ZIndex = 2
	feedbackLabel.Parent = screenGui
	addCorner(feedbackLabel, 6)
	addStroke(feedbackLabel, Color3.fromRGB(70, 82, 108), 1, 0.4)

	-- Nav buttons (direita)
	local nav = Instance.new("Frame")
	nav.AnchorPoint = Vector2.new(1, 0)
	nav.Position = UDim2.new(1, -20, 0, 18)
	nav.Size = UDim2.new(0, 368, 0, 36)
	nav.BackgroundTransparency = 1
	nav.ZIndex = 2
	nav.Parent = screenGui

	local nextBtn = makeButton(nav, "Próximo Cliente", UDim2.new(0, 136, 1, 0), UDim2.new(0, 0, 0, 0), Color3.fromRGB(48, 168, 112), 13, 8)
	local stockBtn = makeButton(nav, "Estoque", UDim2.new(0, 102, 1, 0), UDim2.new(0, 144, 0, 0), Color3.fromRGB(60, 120, 200), 13, 8)
	local upgBtn = makeButton(nav, "Melhorias", UDim2.new(0, 114, 1, 0), UDim2.new(0, 254, 0, 0), Color3.fromRGB(138, 88, 215), 13, 8)

	-- ===== BACKDROP ESCURECIDO (quando a proposta está no centro) =====
	local offerBackdrop = Instance.new("Frame")
	offerBackdrop.Name = "OfferBackdrop"
	offerBackdrop.Size = UDim2.new(1, 0, 1, 0)
	offerBackdrop.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
	offerBackdrop.BackgroundTransparency = 0.52
	offerBackdrop.BorderSizePixel = 0
	offerBackdrop.Visible = false
	offerBackdrop.ZIndex = 10
	offerBackdrop.Parent = screenGui

	-- ===== CARTÃO CENTRAL DE NEGOCIAÇÃO =====
	local card = Instance.new("Frame")
	card.Name = "OfferCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.new(0.5, 0, 0.51, 0)
	card.Size = UDim2.new(0, 648, 0, 418)
	card.BackgroundColor3 = Color3.fromRGB(19, 22, 31)
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Visible = false
	card.ZIndex = 11
	card.Parent = screenGui
	addCorner(card, 16)
	local cardStroke = addStroke(card, Color3.fromRGB(98, 110, 140), 2, 0.15)

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 1
	cardScale.Parent = card

	local cardGradient = Instance.new("UIGradient")
	cardGradient.Rotation = 90
	cardGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 35, 49)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(16, 18, 26)),
	})
	cardGradient.Parent = card

	-- Faixa superior colorida pela raridade
	local rarityAccent = Instance.new("Frame")
	rarityAccent.Size = UDim2.new(1, 0, 0, 5)
	rarityAccent.BackgroundColor3 = Color3.fromRGB(165, 174, 192)
	rarityAccent.BorderSizePixel = 0
	rarityAccent.ZIndex = 12
	rarityAccent.Parent = card

	-- Cabeçalho: Nome do item + Etiquetas + Preço Pedido
	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Position = UDim2.new(0, 22, 0, 18)
	header.Size = UDim2.new(1, -44, 0, 64)
	header.ZIndex = 12
	header.Parent = card

	local headerLeft = Instance.new("Frame")
	headerLeft.BackgroundTransparency = 1
	headerLeft.Size = UDim2.new(1, -182, 1, 0)
	headerLeft.ZIndex = 12
	headerLeft.Parent = header

	local itemTitle = Instance.new("TextLabel")
	itemTitle.BackgroundTransparency = 1
	itemTitle.Size = UDim2.new(1, 0, 0, 30)
	itemTitle.Font = Enum.Font.GothamBlack
	itemTitle.TextSize = 24
	itemTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	itemTitle.TextXAlignment = Enum.TextXAlignment.Left
	itemTitle.TextTruncate = Enum.TextTruncate.AtEnd
	itemTitle.ZIndex = 12
	itemTitle.Parent = headerLeft

	local badgesRow = Instance.new("Frame")
	badgesRow.BackgroundTransparency = 1
	badgesRow.Position = UDim2.new(0, 0, 0, 34)
	badgesRow.Size = UDim2.new(1, 0, 0, 24)
	badgesRow.ZIndex = 12
	badgesRow.Parent = headerLeft
	local badgesLayout = Instance.new("UIListLayout")
	badgesLayout.FillDirection = Enum.FillDirection.Horizontal
	badgesLayout.Padding = UDim.new(0, 6)
	badgesLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	badgesLayout.Parent = badgesRow

	local rarityPill = makePill(badgesRow, "COMUM", Color3.fromRGB(70, 76, 92), Color3.fromRGB(255, 255, 255))
	rarityPill.ZIndex = 12
	local conditionPill = makePill(badgesRow, "Usado", Color3.fromRGB(228, 168, 72), Color3.fromRGB(20, 20, 24))
	conditionPill.ZIndex = 12
	local categoryPill = makePill(badgesRow, "Antiguidade", Color3.fromRGB(48, 56, 76), Color3.fromRGB(215, 224, 242))
	categoryPill.ZIndex = 12

	-- Price Tag Box (direita)
	local priceBox = Instance.new("Frame")
	priceBox.AnchorPoint = Vector2.new(1, 0)
	priceBox.Position = UDim2.new(1, 0, 0, 0)
	priceBox.Size = UDim2.new(0, 172, 0, 62)
	priceBox.BackgroundColor3 = Color3.fromRGB(44, 36, 18)
	priceBox.BorderSizePixel = 0
	priceBox.ZIndex = 12
	priceBox.Parent = header
	addCorner(priceBox, 10)
	addStroke(priceBox, Color3.fromRGB(244, 198, 76), 1.5, 0.25)

	local priceTagCaption = Instance.new("TextLabel")
	priceTagCaption.BackgroundTransparency = 1
	priceTagCaption.Position = UDim2.new(0, 10, 0, 6)
	priceTagCaption.Size = UDim2.new(1, -20, 0, 14)
	priceTagCaption.Font = Enum.Font.GothamBlack
	priceTagCaption.TextSize = 10
	priceTagCaption.TextColor3 = Color3.fromRGB(246, 206, 104)
	priceTagCaption.TextXAlignment = Enum.TextXAlignment.Right
	priceTagCaption.Text = "PEDIDO DO CLIENTE"
	priceTagCaption.ZIndex = 12
	priceTagCaption.Parent = priceBox

	local askLabel = Instance.new("TextLabel")
	askLabel.BackgroundTransparency = 1
	askLabel.Position = UDim2.new(0, 10, 0, 20)
	askLabel.Size = UDim2.new(1, -20, 0, 36)
	askLabel.Font = Enum.Font.GothamBlack
	askLabel.TextSize = 28
	askLabel.TextColor3 = Color3.fromRGB(255, 224, 118)
	askLabel.TextXAlignment = Enum.TextXAlignment.Right
	askLabel.Text = "$0"
	askLabel.ZIndex = 12
	askLabel.Parent = priceBox

	-- Descrição do item
	local descLabel = Instance.new("TextLabel")
	descLabel.BackgroundTransparency = 1
	descLabel.Position = UDim2.new(0, 22, 0, 84)
	descLabel.Size = UDim2.new(1, -44, 0, 20)
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextSize = 13
	descLabel.TextColor3 = Color3.fromRGB(178, 190, 214)
	descLabel.TextXAlignment = Enum.TextXAlignment.Left
	descLabel.TextTruncate = Enum.TextTruncate.AtEnd
	descLabel.ZIndex = 12
	descLabel.Parent = card

	-- Balão do cliente (nome, personalidade, rodadas e fala)
	local npcBox = Instance.new("Frame")
	npcBox.Position = UDim2.new(0, 22, 0, 112)
	npcBox.Size = UDim2.new(1, -44, 0, 68)
	npcBox.BackgroundColor3 = Color3.fromRGB(28, 33, 46)
	npcBox.BorderSizePixel = 0
	npcBox.ZIndex = 12
	npcBox.Parent = card
	addCorner(npcBox, 10)
	addStroke(npcBox, Color3.fromRGB(68, 78, 104), 1, 0.35)

	local npcNameLabel = Instance.new("TextLabel")
	npcNameLabel.BackgroundTransparency = 1
	npcNameLabel.Position = UDim2.new(0, 14, 0, 8)
	npcNameLabel.Size = UDim2.new(1, -180, 0, 20)
	npcNameLabel.Font = Enum.Font.GothamBold
	npcNameLabel.TextSize = 13
	npcNameLabel.TextColor3 = Color3.fromRGB(218, 228, 248)
	npcNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	npcNameLabel.ZIndex = 12
	npcNameLabel.Parent = npcBox

	local roundsWrap = Instance.new("Frame")
	roundsWrap.BackgroundTransparency = 1
	roundsWrap.AnchorPoint = Vector2.new(1, 0)
	roundsWrap.Position = UDim2.new(1, -14, 0, 8)
	roundsWrap.Size = UDim2.new(0, 160, 0, 20)
	roundsWrap.ZIndex = 12
	roundsWrap.Parent = npcBox

	local roundsLabel = Instance.new("TextLabel")
	roundsLabel.BackgroundTransparency = 1
	roundsLabel.Size = UDim2.new(0, 86, 1, 0)
	roundsLabel.Font = Enum.Font.GothamBold
	roundsLabel.TextSize = 11
	roundsLabel.TextColor3 = Color3.fromRGB(185, 198, 224)
	roundsLabel.TextXAlignment = Enum.TextXAlignment.Right
	roundsLabel.Text = "RODADAS"
	roundsLabel.ZIndex = 12
	roundsLabel.Parent = roundsWrap

	local pipsFrame = Instance.new("Frame")
	pipsFrame.BackgroundTransparency = 1
	pipsFrame.Position = UDim2.new(0, 92, 0, 0)
	pipsFrame.Size = UDim2.new(0, 68, 1, 0)
	pipsFrame.ZIndex = 12
	pipsFrame.Parent = roundsWrap
	local pipsLayout = Instance.new("UIListLayout")
	pipsLayout.FillDirection = Enum.FillDirection.Horizontal
	pipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	pipsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	pipsLayout.Padding = UDim.new(0, 5)
	pipsLayout.Parent = pipsFrame

	local dialogueLabel = Instance.new("TextLabel")
	dialogueLabel.BackgroundTransparency = 1
	dialogueLabel.Position = UDim2.new(0, 14, 0, 30)
	dialogueLabel.Size = UDim2.new(1, -28, 0, 32)
	dialogueLabel.Font = Enum.Font.GothamMedium
	dialogueLabel.TextSize = 14
	dialogueLabel.TextColor3 = Color3.fromRGB(246, 248, 255)
	dialogueLabel.TextXAlignment = Enum.TextXAlignment.Left
	dialogueLabel.TextWrapped = true
	dialogueLabel.ZIndex = 12
	dialogueLabel.Parent = npcBox

	-- Barra de Tolerância / Paciência
	local tolHeader = Instance.new("TextLabel")
	tolHeader.BackgroundTransparency = 1
	tolHeader.Position = UDim2.new(0, 22, 0, 189)
	tolHeader.Size = UDim2.new(0, 260, 0, 16)
	tolHeader.Font = Enum.Font.GothamBold
	tolHeader.TextSize = 11
	tolHeader.TextColor3 = Color3.fromRGB(178, 190, 214)
	tolHeader.TextXAlignment = Enum.TextXAlignment.Left
	tolHeader.Text = "PACIÊNCIA DO CLIENTE"
	tolHeader.ZIndex = 12
	tolHeader.Parent = card

	local tolPercentLabel = Instance.new("TextLabel")
	tolPercentLabel.BackgroundTransparency = 1
	tolPercentLabel.AnchorPoint = Vector2.new(1, 0)
	tolPercentLabel.Position = UDim2.new(1, -22, 0, 189)
	tolPercentLabel.Size = UDim2.new(0, 120, 0, 16)
	tolPercentLabel.Font = Enum.Font.GothamBlack
	tolPercentLabel.TextSize = 12
	tolPercentLabel.TextColor3 = Color3.fromRGB(108, 228, 142)
	tolPercentLabel.TextXAlignment = Enum.TextXAlignment.Right
	tolPercentLabel.Text = "100%"
	tolPercentLabel.ZIndex = 12
	tolPercentLabel.Parent = card

	local tolBg = Instance.new("Frame")
	tolBg.Position = UDim2.new(0, 22, 0, 208)
	tolBg.Size = UDim2.new(1, -44, 0, 16)
	tolBg.BackgroundColor3 = Color3.fromRGB(36, 40, 54)
	tolBg.BorderSizePixel = 0
	tolBg.ClipsDescendants = true
	tolBg.ZIndex = 12
	tolBg.Parent = card
	addCorner(tolBg, 8)
	addStroke(tolBg, Color3.fromRGB(68, 76, 98), 1, 0.3)

	local tolFill = Instance.new("Frame")
	tolFill.Size = UDim2.new(1, 0, 1, 0)
	tolFill.BackgroundColor3 = Color3.fromRGB(78, 205, 118)
	tolFill.BorderSizePixel = 0
	tolFill.ZIndex = 13
	tolFill.Parent = tolBg
	addCorner(tolFill, 8)

	-- Área do Especialista
	local expertPanel = Instance.new("Frame")
	expertPanel.Position = UDim2.new(0, 22, 0, 234)
	expertPanel.Size = UDim2.new(1, -44, 0, 74)
	expertPanel.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	expertPanel.BorderSizePixel = 0
	expertPanel.ZIndex = 12
	expertPanel.Parent = card
	addCorner(expertPanel, 10)
	addStroke(expertPanel, Color3.fromRGB(74, 86, 118), 1, 0.35)

	local reportLabel = Instance.new("TextLabel")
	reportLabel.BackgroundTransparency = 1
	reportLabel.Position = UDim2.new(0, 12, 0, 6)
	reportLabel.Size = UDim2.new(1, -24, 0, 24)
	reportLabel.Font = Enum.Font.GothamBold
	reportLabel.TextSize = 12
	reportLabel.TextColor3 = Color3.fromRGB(172, 214, 255)
	reportLabel.TextXAlignment = Enum.TextXAlignment.Left
	reportLabel.TextTruncate = Enum.TextTruncate.AtEnd
	reportLabel.Text = "Especialista: ainda não avaliado (chamar reduz a paciência)"
	reportLabel.ZIndex = 12
	reportLabel.Parent = expertPanel

	local expertDefs = {
		{ id = "apprentice", color = Color3.fromRGB(82, 92, 118) },
		{ id = "junior", color = Color3.fromRGB(108, 82, 174) },
		{ id = "senior", color = Color3.fromRGB(178, 130, 44) },
	}
	for i, info in ipairs(expertDefs) do
		local def = ExpertsConfig.EXPERTS[info.id]
		if def then
			local btnWidth = 188
			local xPos = 12 + (i - 1) * (btnWidth + 10)
			local label = string.format("%s  •  %s", def.displayName, formatMoney(def.cost))
			local btn = makeButton(expertPanel, label, UDim2.new(0, btnWidth, 0, 32), UDim2.new(0, xPos, 0, 34), info.color, 12, 7)
			btn.ZIndex = 13
			janitor:add(btn.Activated:Connect(function()
				PawnShopController.callExpert(info.id)
			end))
		end
	end

	-- Linha de contraproposta rápida (% abaixo do pedido público) + campo de valor
	local counterRow = Instance.new("Frame")
	counterRow.BackgroundTransparency = 1
	counterRow.Position = UDim2.new(0, 22, 0, 318)
	counterRow.Size = UDim2.new(1, -44, 0, 38)
	counterRow.ZIndex = 12
	counterRow.Parent = card

	local counterBox = Instance.new("TextBox")
	counterBox.Size = UDim2.new(0, 172, 1, 0)
	counterBox.BackgroundColor3 = Color3.fromRGB(34, 39, 53)
	counterBox.TextColor3 = Color3.fromRGB(255, 255, 255)
	counterBox.PlaceholderColor3 = Color3.fromRGB(142, 152, 176)
	counterBox.PlaceholderText = "Sua oferta ($)"
	counterBox.Text = ""
	counterBox.Font = Enum.Font.GothamBlack
	counterBox.TextSize = 15
	counterBox.ClearTextOnFocus = false
	counterBox.BorderSizePixel = 0
	counterBox.ZIndex = 12
	counterBox.Parent = counterRow
	addCorner(counterBox, 8)
	addStroke(counterBox, Color3.fromRGB(82, 134, 220), 1.4, 0.35)

	local function fillDiscount(discount: number)
		if not currentOffer then
			return
		end
		local ref = currentOffer.lastNpcCounter or currentOffer.askingPrice
		local suggested = math.max(1, math.floor(ref * (1 - discount) + 0.5))
		counterBox.Text = tostring(suggested)
	end

	local pct30 = makeButton(counterRow, "-30%", UDim2.new(0, 58, 1, 0), UDim2.new(0, 180, 0, 0), Color3.fromRGB(48, 56, 76), 12, 8)
	pct30.ZIndex = 12
	local pct20 = makeButton(counterRow, "-20%", UDim2.new(0, 58, 1, 0), UDim2.new(0, 244, 0, 0), Color3.fromRGB(48, 56, 76), 12, 8)
	pct20.ZIndex = 12
	local pct10 = makeButton(counterRow, "-10%", UDim2.new(0, 58, 1, 0), UDim2.new(0, 308, 0, 0), Color3.fromRGB(48, 56, 76), 12, 8)
	pct10.ZIndex = 12

	local counterBtn = makeButton(counterRow, "Enviar Contraproposta", UDim2.new(0, 228, 1, 0), UDim2.new(0, 376, 0, 0), Color3.fromRGB(56, 128, 232), 14, 8)
	counterBtn.ZIndex = 12

	janitor:add(pct30.Activated:Connect(function() fillDiscount(0.30) end))
	janitor:add(pct20.Activated:Connect(function() fillDiscount(0.20) end))
	janitor:add(pct10.Activated:Connect(function() fillDiscount(0.10) end))

	-- Ações principais (Aceitar / Recusar)
	local actionsRow = Instance.new("Frame")
	actionsRow.BackgroundTransparency = 1
	actionsRow.Position = UDim2.new(0, 22, 0, 364)
	actionsRow.Size = UDim2.new(1, -44, 0, 38)
	actionsRow.ZIndex = 12
	actionsRow.Parent = card

	local acceptBtn = makeButton(actionsRow, "Aceitar Proposta", UDim2.new(0, 388, 1, 0), UDim2.new(0, 0, 0, 0), Color3.fromRGB(42, 174, 106), 15, 9)
	acceptBtn.ZIndex = 12
	local rejectBtn = makeButton(actionsRow, "Recusar Cliente", UDim2.new(0, 206, 1, 0), UDim2.new(0, 398, 0, 0), Color3.fromRGB(196, 68, 72), 14, 9)
	rejectBtn.ZIndex = 12

	-- ===== DRAWER (Estoque / Melhorias) =====
	local drawer = Instance.new("Frame")
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -20, 0, 62)
	drawer.Size = UDim2.new(0, 368, 0, 290)
	drawer.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
	drawer.BackgroundTransparency = 0.06
	drawer.BorderSizePixel = 0
	drawer.Visible = false
	drawer.ZIndex = 20
	drawer.Parent = screenGui
	addCorner(drawer, 10)
	addStroke(drawer, Color3.fromRGB(85, 96, 128), 1.5, 0.3)

	local drawerTitle = Instance.new("TextLabel")
	drawerTitle.BackgroundTransparency = 1
	drawerTitle.Position = UDim2.new(0, 12, 0, 8)
	drawerTitle.Size = UDim2.new(1, -24, 0, 22)
	drawerTitle.Font = Enum.Font.GothamBlack
	drawerTitle.TextSize = 15
	drawerTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	drawerTitle.TextXAlignment = Enum.TextXAlignment.Left
	drawerTitle.ZIndex = 21
	drawerTitle.Parent = drawer

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.new(0, 10, 0, 36)
	scroll.Size = UDim2.new(1, -20, 1, -46)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 21
	scroll.Parent = drawer
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.Parent = scroll

	-- ===== MODAL RESUMO DO DIA =====
	local summaryModal = Instance.new("Frame")
	summaryModal.AnchorPoint = Vector2.new(0.5, 0.5)
	summaryModal.Position = UDim2.new(0.5, 0, 0.45, 0)
	summaryModal.Size = UDim2.new(0, 360, 0, 240)
	summaryModal.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	summaryModal.BorderSizePixel = 0
	summaryModal.Visible = false
	summaryModal.ZIndex = 30
	summaryModal.Parent = screenGui
	addCorner(summaryModal, 12)
	addStroke(summaryModal, Color3.fromRGB(235, 195, 85), 2)

	local summaryTitle = Instance.new("TextLabel")
	summaryTitle.BackgroundTransparency = 1
	summaryTitle.Position = UDim2.new(0, 16, 0, 12)
	summaryTitle.Size = UDim2.new(1, -32, 0, 26)
	summaryTitle.Font = Enum.Font.GothamBlack
	summaryTitle.TextSize = 18
	summaryTitle.TextColor3 = Color3.fromRGB(255, 220, 100)
	summaryTitle.Text = "Resumo do Dia"
	summaryTitle.ZIndex = 31
	summaryTitle.Parent = summaryModal

	local summaryBody = Instance.new("TextLabel")
	summaryBody.BackgroundTransparency = 1
	summaryBody.Position = UDim2.new(0, 18, 0, 44)
	summaryBody.Size = UDim2.new(1, -36, 0, 138)
	summaryBody.Font = Enum.Font.Gotham
	summaryBody.TextSize = 14
	summaryBody.TextColor3 = Color3.fromRGB(235, 240, 250)
	summaryBody.TextXAlignment = Enum.TextXAlignment.Left
	summaryBody.TextYAlignment = Enum.TextYAlignment.Top
	summaryBody.ZIndex = 31
	summaryBody.Parent = summaryModal

	local summaryClose = makeButton(summaryModal, "Continuar", UDim2.new(0, 140, 0, 32), UDim2.new(0.5, -70, 1, -44), Color3.fromRGB(52, 168, 108), 13, 8)
	summaryClose.ZIndex = 31
	janitor:add(summaryClose.Activated:Connect(function()
		summaryModal.Visible = false
	end))

	local function refreshRoundPips(remaining: number, maxRounds: number)
		for _, child in ipairs(pipsFrame:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		local total = math.clamp(maxRounds, 1, 6)
		for i = 1, total do
			local dot = Instance.new("Frame")
			dot.Size = UDim2.new(0, 10, 0, 10)
			dot.BackgroundColor3 = i <= remaining and Color3.fromRGB(96, 178, 255) or Color3.fromRGB(52, 58, 76)
			dot.BorderSizePixel = 0
			dot.ZIndex = 12
			dot.Parent = pipsFrame
			addCorner(dot, 5)
		end
	end

	local function refreshTop()
		if not currentState then
			return
		end
		topLabel.Text = string.format(
			"%s  |  Rep: %d  |  Dia %d  |  Estoque: %d/%d",
			formatMoney(currentState.money or 0),
			currentState.reputation or 0,
			currentState.day or 1,
			currentState.stock and #currentState.stock or 0,
			currentState.stockCapacity or 10
		)
	end

	local function setCardVisible(visible: boolean, animatePop: boolean)
		offerBackdrop.Visible = visible
		card.Visible = visible
		if visible and animatePop then
			cardScale.Scale = 0.92
			TweenService:Create(cardScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end

	local function refreshOffer()
		if not currentOffer or not isBehindCounter then
			setCardVisible(false, false)
			if currentOffer and not isBehindCounter then
				feedbackLabel.Text = "  Cliente esperando no balcão! Volte para a zona verde para negociar."
				feedbackLabel.TextColor3 = Color3.fromRGB(255, 214, 128)
			end
			return
		end

		local isNewPresentation = lastAnimatedOfferId ~= currentOffer.negotiationId or not card.Visible
		lastAnimatedOfferId = currentOffer.negotiationId
		setCardVisible(true, isNewPresentation)

		local rarityInfo = RARITY_META[currentOffer.rarity] or RARITY_META.Common
		local condInfo = CONDITION_META[currentOffer.condition] or CONDITION_META.Worn
		local catLabel = CATEGORY_LABELS[currentOffer.category] or currentOffer.category

		rarityAccent.BackgroundColor3 = rarityInfo.color
		cardStroke.Color = rarityInfo.color:Lerp(Color3.fromRGB(110, 122, 154), 0.55)

		itemTitle.Text = currentOffer.itemName
		rarityPill.Text = rarityInfo.label
		rarityPill.BackgroundColor3 = rarityInfo.color
		rarityPill.TextColor3 = currentOffer.rarity == "Legendary" and Color3.fromRGB(26, 22, 12) or Color3.fromRGB(255, 255, 255)

		conditionPill.Text = condInfo.label
		conditionPill.BackgroundColor3 = condInfo.color
		conditionPill.TextColor3 = currentOffer.condition == "Worn" and Color3.fromRGB(24, 20, 12) or Color3.fromRGB(255, 255, 255)

		categoryPill.Text = catLabel

		local ask = currentOffer.lastNpcCounter or currentOffer.askingPrice
		priceTagCaption.Text = currentOffer.lastNpcCounter and "CONTRAPROPOSTA" or "PEDIDO DO CLIENTE"
		askLabel.Text = formatMoney(ask)
		descLabel.Text = currentOffer.description

		npcNameLabel.Text = string.format("%s  •  %s", currentOffer.npcName, currentOffer.personalityName)
		dialogueLabel.Text = string.format('"%s"', currentOffer.dialogue)
		roundsLabel.Text = string.format("RODADAS %d/%d", currentOffer.roundsRemaining, currentOffer.maxRounds)
		refreshRoundPips(currentOffer.roundsRemaining, currentOffer.maxRounds)

		local tolRatio = math.clamp(currentOffer.tolerance / math.max(1, currentOffer.maxTolerance), 0, 1)
		local tolColor = tolRatio > 0.55 and Color3.fromRGB(76, 208, 122)
			or (tolRatio > 0.25 and Color3.fromRGB(240, 186, 62) or Color3.fromRGB(228, 72, 72))
		TweenService:Create(tolFill, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.new(tolRatio, 0, 1, 0),
			BackgroundColor3 = tolColor,
		}):Play()
		tolPercentLabel.Text = string.format("%d%%", math.floor(currentOffer.tolerance + 0.5))
		tolPercentLabel.TextColor3 = tolColor

		if currentOffer.expertReport then
			local r = currentOffer.expertReport
			local verdictInfo = VERDICT_META[r.verdict] or VERDICT_META.Inconclusive
			reportLabel.Text = string.format(
				"%s: %s–%s  •  %s — %s",
				r.expertName,
				formatMoney(r.estimatedLow),
				formatMoney(r.estimatedHigh),
				verdictInfo.label,
				r.notes
			)
			reportLabel.TextColor3 = verdictInfo.color
		else
			reportLabel.Text = "Especialista: ainda não avaliado (chamar reduz a paciência)"
			reportLabel.TextColor3 = Color3.fromRGB(172, 214, 255)
		end
	end

	local function renderDrawer()
		for _, child in ipairs(scroll:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		if not activeDrawer or not currentState then
			drawer.Visible = false
			return
		end
		drawer.Visible = true
		if activeDrawer == "Stock" then
			drawerTitle.Text = "Estoque da Loja (clique para vender)"
			local stock: { PublicStockItem } = currentState.stock or {}
			if #stock == 0 then
				local empty = Instance.new("TextLabel")
				empty.BackgroundTransparency = 1
				empty.Size = UDim2.new(1, -6, 0, 28)
				empty.Font = Enum.Font.Gotham
				empty.TextSize = 13
				empty.TextColor3 = Color3.fromRGB(185, 195, 210)
				empty.Text = "Nenhum item no estoque ainda."
				empty.ZIndex = 22
				empty.Parent = scroll
			else
				for _, item in ipairs(stock) do
					local condInfo = CONDITION_META[item.condition]
					local condLabel = condInfo and condInfo.label or item.condition
					local txt = string.format("Vender: %s (%s) — Pago %s", item.itemName, condLabel, formatMoney(item.paidPrice))
					local btn = makeButton(scroll, txt, UDim2.new(1, -6, 0, 32), UDim2.new(), Color3.fromRGB(52, 138, 92), 12, 7)
					btn.ZIndex = 22
					btn.Activated:Connect(function()
						PawnShopController.sellStockItem(item.uid)
					end)
				end
			end
		else
			drawerTitle.Text = "Melhorias da Loja"
			for id, def in pairs(Progression.UPGRADES) do
				local owned = currentState.unlockedUpgrades and currentState.unlockedUpgrades[id] == true
				local label = owned and ("[COMPRADO] " .. def.name)
					or string.format("%s (%s | Rep %d)", def.name, formatMoney(def.cost), def.requiredReputation)
				local btn = makeButton(
					scroll,
					label,
					UDim2.new(1, -6, 0, 34),
					UDim2.new(),
					owned and Color3.fromRGB(60, 145, 95) or Color3.fromRGB(128, 86, 208),
					12,
					7
				)
				btn.ZIndex = 22
				btn.Activated:Connect(function()
					PawnShopController.buyUpgrade(id)
				end)
			end
		end
	end

	local function submitCounterOffer()
		local raw = string.gsub(counterBox.Text, "[^%d%.]", "")
		local val = tonumber(raw)
		if val and val > 0 then
			PawnShopController.counterOffer(val)
			counterBox.Text = ""
		end
	end

	janitor:add(nextBtn.Activated:Connect(PawnShopController.nextCustomer))
	janitor:add(stockBtn.Activated:Connect(function()
		activeDrawer = activeDrawer == "Stock" and nil or "Stock"
		renderDrawer()
	end))
	janitor:add(upgBtn.Activated:Connect(function()
		activeDrawer = activeDrawer == "Upgrades" and nil or "Upgrades"
		renderDrawer()
	end))

	janitor:add(acceptBtn.Activated:Connect(PawnShopController.acceptOffer))
	janitor:add(rejectBtn.Activated:Connect(PawnShopController.rejectOffer))
	janitor:add(counterBtn.Activated:Connect(submitCounterOffer))
	janitor:add(counterBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submitCounterOffer()
		end
	end))

	janitor:add(Remotes.getEvent("PawnDataUpdated").OnClientEvent:Connect(function(data)
		currentState = data
		refreshTop()
		if activeDrawer then
			renderDrawer()
		end
	end))
	janitor:add(Remotes.getEvent("PawnOfferUpdated").OnClientEvent:Connect(function(offer: PublicOfferView)
		currentOffer = offer
		refreshOffer()
	end))
	janitor:add(Remotes.getEvent("PawnOfferClosed").OnClientEvent:Connect(function(reason: string)
		currentOffer = nil
		lastAnimatedOfferId = nil
		refreshOffer()
		feedbackLabel.Text = "  " .. reason
		feedbackLabel.TextColor3 = Color3.fromRGB(225, 235, 250)
	end))
	janitor:add(Remotes.getEvent("PawnFeedback").OnClientEvent:Connect(function(ok: boolean, message: string)
		feedbackLabel.Text = "  " .. message
		feedbackLabel.TextColor3 = ok and Color3.fromRGB(165, 255, 190) or Color3.fromRGB(255, 155, 150)
	end))
	janitor:add(Remotes.getEvent("PawnDaySummary").OnClientEvent:Connect(function(s: DaySummary)
		summaryTitle.Text = string.format("Resumo do Dia %d", s.day)
		summaryBody.Text = string.format(
			"Negócios fechados: %d\nClientes perdidos: %d\nGasto em compras: %s\nRecebido em vendas: %s\nMultas: %s\nAluguel pago: %s\n\nLucro líquido: %s\nMeta (%s): %s",
			s.dealsClosed,
			s.dealsLost,
			formatMoney(s.spentOnBuying),
			formatMoney(s.earnedFromSales),
			formatMoney(s.finesPaid),
			formatMoney(s.rentPaid),
			formatMoney(s.netProfit),
			formatMoney(s.goalAmount),
			s.goalMet and "ATINGIDA!" or "Não atingida"
		)
		summaryModal.Visible = true
	end))

	-- Monitora se o jogador está atrás do balcão para exibir/ocultar o cartão de proposta
	task.spawn(function()
		while screenGui.Parent do
			local behindNow = checkBehindCounter()
			if behindNow ~= isBehindCounter then
				isBehindCounter = behindNow
				refreshOffer()
			end
			task.wait(0.15)
		end
	end)
end

function PawnShopGuiController.Init()
end

function PawnShopGuiController.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildUi(playerGui)
	Logger.info(SCOPE, "PawnShopGuiController iniciado.")
end

return PawnShopGuiController
