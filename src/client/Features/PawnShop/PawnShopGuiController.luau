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
local UITheme = require(ReplicatedStorage.Shared.Config.UITheme)

local PawnShopController = require(script.Parent.PawnShopController)

type PublicOfferView = PawnShopTypes.PublicOfferView
type PublicStockItem = PawnShopTypes.PublicStockItem
type DaySummary = PawnShopTypes.DaySummary
type ItemRarity = PawnShopTypes.ItemRarity
type ItemCategory = PawnShopTypes.ItemCategory
type ItemCondition = PawnShopTypes.ItemCondition
type OfferHistoryEntry = PawnShopTypes.OfferHistoryEntry

local SCOPE = "PawnShopGuiController"
local C = UITheme.COLORS
local F = UITheme.FONTS
local R = UITheme.RADII
local T = UITheme.TIMING

local CATEGORY_LABELS: { [ItemCategory]: string } = {
	Antiques = "Antiguidades",
	Electronics = "Eletrônicos",
	Jewelry = "Joias",
	Art = "Arte",
	Collectibles = "Colecionáveis",
}

local CONDITION_META: { [ItemCondition]: { label: string, color: Color3 } } = {
	Damaged = { label = "Danificado", color = C.COND_DAMAGED },
	Worn = { label = "Usado", color = C.COND_WORN },
	Good = { label = "Bom", color = C.COND_GOOD },
	Mint = { label = "Conservado", color = C.COND_MINT },
}

local RARITY_META: { [ItemRarity]: { label: string, color: Color3 } } = {
	Common = { label = "Comum", color = C.RARITY_COMMON },
	Uncommon = { label = "Incomum", color = C.RARITY_UNCOMMON },
	Rare = { label = "Raro", color = C.RARITY_RARE },
	Epic = { label = "Épico", color = C.RARITY_EPIC },
	Legendary = { label = "Lendário", color = C.RARITY_LEGENDARY },
}

local VERDICT_META: { [string]: { label: string, color: Color3 } } = {
	Authentic = { label = "AUTÊNTICO", color = C.VERDICT_AUTH },
	SuspectFake = { label = "SUSPEITA DE FALSO", color = C.VERDICT_FAKE },
	Suspicious = { label = "SUSPEITO", color = C.VERDICT_WARN },
	Fake = { label = "FALSO", color = C.VERDICT_FAKE },
	Inconclusive = { label = "INCONCLUSIVO", color = C.VERDICT_NONE },
}

local PawnShopGuiController = {
	Name = "PawnShopGuiController",
}

local janitor = Janitor.new()
local currentState: any = nil
local currentOffer: PublicOfferView? = nil
local activeDrawer: "Stock" | "Upgrades" | nil = nil
local isBehindCounter = false
local manuallyClosedOfferId: string? = nil
local lastAnimatedOfferId: string? = nil
local lastDialogueShown = ""
local dialogueToken = 0
local actionsLocked = false
local isItemZoomed = false

local function checkBehindCounter(): boolean
	local player = Players.LocalPlayer
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local map = workspace:FindFirstChild("Map")
	if not hrp or not hrp:IsA("BasePart") or not map then
		return false
	end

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

	local counter = (shop and shop:FindFirstChild("Counter")) or map:FindFirstChild("Counter")
	if not counter or not counter:IsA("BasePart") then
		return false
	end
	local localPos = counter.CFrame:PointToObjectSpace(hrp.Position)
	return math.abs(localPos.X) <= (counter.Size.X * 0.5 + 2.5)
		and localPos.Z <= -0.5
		and localPos.Z >= -9.0
		and math.abs(localPos.Y) <= 8
end

local function formatCoins(amount: number): string
	local formatted = string.format("%d", math.floor(amount + 0.5))
	while true do
		local nextStr, k = string.gsub(formatted, "^(%-?%d+)(%d%d%d)", "%1.%2")
		formatted = nextStr
		if k == 0 then
			break
		end
	end
	return formatted .. " Moedas"
end

local function formatShortNumber(amount: number): string
	local formatted = string.format("%d", math.floor(amount + 0.5))
	while true do
		local nextStr, k = string.gsub(formatted, "^(%-?%d+)(%d%d%d)", "%1.%2")
		formatted = nextStr
		if k == 0 then
			break
		end
	end
	return formatted
end

local function trackConn(conn: RBXScriptConnection)
	janitor:add(conn)
end

local function buildUi(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("PawnShopHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "PawnShopHud"
	screenGui.ResetOnSpawn = false
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	janitor:add(screenGui)

	-- ===== TOP HUD BAR =====
	local topLabel = Instance.new("TextLabel")
	topLabel.Name = "TopStatsLabel"
	topLabel.Position = UDim2.new(0, 18, 0, 12)
	topLabel.Size = UDim2.new(0, 520, 0, 30)
	topLabel.BackgroundTransparency = 1
	topLabel.Font = F.TITLE
	topLabel.TextSize = 20
	topLabel.TextColor3 = C.TEXT_GOLD
	topLabel.TextXAlignment = Enum.TextXAlignment.Left
	topLabel.Text = "500 Moedas  |  Rep: 0  |  Dia 1  |  Estoque: 0/10"
	topLabel.ZIndex = 2
	topLabel.Parent = screenGui
	local topStroke = Instance.new("UIStroke")
	topStroke.Color = C.TEXT_PRIMARY
	topStroke.Thickness = 2.2
	topStroke.Parent = topLabel

	local feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.Name = "FeedbackLabel"
	feedbackLabel.Position = UDim2.new(0, 18, 0, 46)
	feedbackLabel.Size = UDim2.new(0, 500, 0, 26)
	feedbackLabel.BackgroundColor3 = C.CARD_DARK
	feedbackLabel.BackgroundTransparency = 0.14
	feedbackLabel.Font = F.BODY
	feedbackLabel.TextSize = 12
	feedbackLabel.TextColor3 = C.TEXT_ON_DARK
	feedbackLabel.TextXAlignment = Enum.TextXAlignment.Left
	feedbackLabel.Text = "  Aguarde um cliente ou clique em 'Próximo Cliente'."
	feedbackLabel.BorderSizePixel = 0
	feedbackLabel.ZIndex = 2
	feedbackLabel.Parent = screenGui
	UITheme.addCorner(feedbackLabel, R.PILL)
	UITheme.addStroke(feedbackLabel, C.GOLD_FRAME, 1.2, 0.35)

	local nav = Instance.new("Frame")
	nav.Name = "TopNav"
	nav.AnchorPoint = Vector2.new(1, 0)
	nav.Position = UDim2.new(1, -18, 0, 12)
	nav.Size = UDim2.new(0, 372, 0, 36)
	nav.BackgroundTransparency = 1
	nav.ZIndex = 2
	nav.Parent = screenGui

	local nextBtn = UITheme.createBeveledButton(nav, "NextBtn", "Próximo Cliente", UDim2.new(0, 138, 1, 0), UDim2.new(0, 0, 0, 0), C.BTN_ACCEPT, 13, 2, trackConn)
	local stockBtn = UITheme.createBeveledButton(nav, "StockBtn", "Estoque", UDim2.new(0, 102, 1, 0), UDim2.new(0, 146, 0, 0), C.BTN_COUNTER, 13, 2, trackConn)
	local upgBtn = UITheme.createBeveledButton(nav, "UpgradeBtn", "Melhorias", UDim2.new(0, 116, 1, 0), UDim2.new(0, 256, 0, 0), C.BTN_EXPERT, 13, 2, trackConn)

	-- ===== BACKDROP ESCURECIDO =====
	local offerBackdrop = Instance.new("Frame")
	offerBackdrop.Name = "OfferBackdrop"
	offerBackdrop.Size = UDim2.fromScale(1, 1)
	offerBackdrop.BackgroundColor3 = C.BACKDROP
	offerBackdrop.BackgroundTransparency = 0.44
	offerBackdrop.BorderSizePixel = 0
	offerBackdrop.Visible = false
	offerBackdrop.ZIndex = 10
	offerBackdrop.Parent = screenGui

	-- ===== JANELA PRINCIPAL DE PROPOSTA (PERGAMINHO + MOLDURA DOURADA) =====
	local dealWindow = Instance.new("Frame")
	dealWindow.Name = "DealWindow"
	dealWindow.AnchorPoint = Vector2.new(0.5, 0.5)
	dealWindow.Position = UDim2.fromScale(0.5, 0.51)
	dealWindow.Size = UDim2.fromScale(0.78, 0.78)
	dealWindow.BackgroundTransparency = 1
	dealWindow.Visible = false
	dealWindow.ZIndex = 11
	dealWindow.Parent = screenGui

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.56
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.Parent = dealWindow

	local sizeCap = Instance.new("UISizeConstraint")
	sizeCap.MaxSize = Vector2.new(960, 620)
	sizeCap.MinSize = Vector2.new(540, 350)
	sizeCap.Parent = dealWindow

	local winScale = Instance.new("UIScale")
	winScale.Scale = 1
	winScale.Parent = dealWindow

	-- Moldura externa dourada ornamentada
	local outerFrame = UITheme.createOrnamentFrame(
		dealWindow,
		"OuterGoldFrame",
		UDim2.new(1, 0, 1, -18),
		UDim2.new(0, 0, 0, 16),
		11,
		UITheme.ASSETS.panelFrame
	)

	-- Faixa dourada centralizada no topo (usa PNG Fit p/ preservar o arabesco barroco!)
	local headerRibbon = Instance.new("Frame")
	headerRibbon.Name = "HeaderRibbon"
	headerRibbon.AnchorPoint = Vector2.new(0.5, 0)
	headerRibbon.Position = UDim2.new(0.5, 0, 0, -44)
	headerRibbon.Size = UDim2.new(0.58, 0, 0, 118)
	headerRibbon.BackgroundTransparency = 1
	headerRibbon.BorderSizePixel = 0
	headerRibbon.ZIndex = 15
	if UITheme.ASSETS.headerRibbon.image ~= "" then
		UITheme.applyNineSliceOverlay(headerRibbon, UITheme.ASSETS.headerRibbon, 15, true)
	else
		UITheme.applyPanelStyle(headerRibbon, C.GOLD_HIGHLIGHT, C.GOLD_FRAME, C.BRONZE_DARK, R.CARD, 2.5)
	end
	headerRibbon.Parent = dealWindow

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "TitleLabel"
	headerTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	headerTitle.Position = UDim2.fromScale(0.5, 0.57)
	headerTitle.Size = UDim2.fromScale(0.76, 0.38)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Font = F.TITLE
	headerTitle.TextSize = 19
	headerTitle.TextColor3 = C.TEXT_PRIMARY
	headerTitle.Text = "TRATO FEITO — NEGOCIAÇÃO"
	headerTitle.ZIndex = 16
	headerTitle.Parent = headerRibbon

	-- Indicador discreto da fila
	local queueBadge = Instance.new("Frame")
	queueBadge.Name = "QueueBadge"
	queueBadge.AnchorPoint = Vector2.new(1, 0)
	queueBadge.Position = UDim2.new(1, -16, 0, 26)
	queueBadge.Size = UDim2.new(0, 92, 0, 24)
	queueBadge.ZIndex = 15
	UITheme.applyPanelStyle(queueBadge, C.CARD_DARK, C.BRONZE_DARK, C.GOLD_FRAME, R.PILL, 1.5)
	queueBadge.Parent = dealWindow

	local queueText = Instance.new("TextLabel")
	queueText.Size = UDim2.fromScale(1, 1)
	queueText.BackgroundTransparency = 1
	queueText.Font = F.SUBTITLE
	queueText.TextSize = 12
	queueText.TextColor3 = C.TEXT_GOLD
	queueText.Text = "Fila: 0"
	queueText.ZIndex = 16
	queueText.Parent = queueBadge

	-- Corpo em 2 colunas
	local body = Instance.new("Frame")
	body.Name = "BodyColumns"
	body.BackgroundTransparency = 1
	body.Position = UDim2.new(0, 20, 0, 48)
	body.Size = UDim2.new(1, -40, 1, -104)
	body.ZIndex = 12
	body.Parent = dealWindow

	-- ===== COLUNA ESQUERDA (ITEM) =====
	local leftCol = Instance.new("Frame")
	leftCol.Name = "LeftColumn"
	leftCol.BackgroundTransparency = 1
	leftCol.Size = UDim2.new(0.43, -8, 1, 0)
	leftCol.ZIndex = 12
	leftCol.Parent = body

	local itemFrame = UITheme.createOrnamentFrame(
		leftCol,
		"ItemFrame",
		UDim2.new(1, 0, 0.72, -6),
		UDim2.new(0, 0, 0, 0),
		12,
		UITheme.ASSETS.itemFrame
	)
	local itemFrameStroke = itemFrame:FindFirstChildOfClass("UIStroke")

	-- Placa escura do nome do item no topo da moldura
	local namePlate = Instance.new("Frame")
	namePlate.Name = "ItemNamePlate"
	namePlate.AnchorPoint = Vector2.new(0.5, 0)
	namePlate.Position = UDim2.new(0.5, 0, 0, -10)
	namePlate.Size = UDim2.new(0.84, 0, 0, 32)
	namePlate.ZIndex = 14
	UITheme.applyPanelStyle(namePlate, C.CARD_DARK, Color3.fromRGB(48, 33, 20), C.GOLD_FRAME, R.CARD, 2)
	namePlate.Parent = itemFrame

	local itemNameLabel = Instance.new("TextLabel")
	itemNameLabel.Size = UDim2.new(1, -14, 1, 0)
	itemNameLabel.Position = UDim2.new(0, 7, 0, 0)
	itemNameLabel.BackgroundTransparency = 1
	itemNameLabel.Font = F.TITLE
	itemNameLabel.TextSize = 15
	itemNameLabel.TextColor3 = C.TEXT_GOLD
	itemNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	itemNameLabel.Text = "ITEM"
	itemNameLabel.ZIndex = 15
	itemNameLabel.Parent = namePlate

	-- Área do ícone 2D + suporte a zoom para inspecionar pistas
	local itemPreviewBtn = Instance.new("TextButton")
	itemPreviewBtn.Name = "ItemPreviewButton"
	itemPreviewBtn.AutoButtonColor = false
	itemPreviewBtn.Text = ""
	itemPreviewBtn.BackgroundColor3 = C.CARD_INNER
	itemPreviewBtn.Position = UDim2.new(0, 14, 0, 28)
	itemPreviewBtn.Size = UDim2.new(1, -28, 1, -56)
	itemPreviewBtn.ClipsDescendants = true
	itemPreviewBtn.ZIndex = 13
	itemPreviewBtn.Parent = itemFrame
	UITheme.addCorner(itemPreviewBtn, R.CARD)
	UITheme.addStroke(itemPreviewBtn, C.INNER_BORDER, 1.2, 0.25)

	local itemPreviewScale = Instance.new("UIScale")
	itemPreviewScale.Scale = 1
	itemPreviewScale.Parent = itemPreviewBtn

	local itemIconGlyph = Instance.new("TextLabel")
	itemIconGlyph.Name = "ItemIconPlaceholder"
	itemIconGlyph.AnchorPoint = Vector2.new(0.5, 0.5)
	itemIconGlyph.Position = UDim2.fromScale(0.5, 0.44)
	itemIconGlyph.Size = UDim2.fromScale(0.6, 0.5)
	itemIconGlyph.BackgroundTransparency = 1
	itemIconGlyph.Font = F.TITLE
	itemIconGlyph.TextSize = 54
	itemIconGlyph.TextColor3 = C.BRONZE_DARK
	itemIconGlyph.Text = "🏺"
	itemIconGlyph.ZIndex = 14
	itemIconGlyph.Parent = itemPreviewBtn

	local itemDescLabel = Instance.new("TextLabel")
	itemDescLabel.Name = "ItemDescLabel"
	itemDescLabel.AnchorPoint = Vector2.new(0.5, 1)
	itemDescLabel.Position = UDim2.new(0.5, 0, 1, -10)
	itemDescLabel.Size = UDim2.new(1, -18, 0, 42)
	itemDescLabel.BackgroundTransparency = 1
	itemDescLabel.Font = F.BODY
	itemDescLabel.TextSize = 12
	itemDescLabel.TextColor3 = C.TEXT_MUTED
	itemDescLabel.TextWrapped = true
	itemDescLabel.Text = ""
	itemDescLabel.ZIndex = 14
	itemDescLabel.Parent = itemPreviewBtn

	local zoomHint = Instance.new("TextLabel")
	zoomHint.AnchorPoint = Vector2.new(0.5, 1)
	zoomHint.Position = UDim2.new(0.5, 0, 1, -6)
	zoomHint.Size = UDim2.new(1, -20, 0, 18)
	zoomHint.BackgroundTransparency = 1
	zoomHint.Font = F.SUBTITLE
	zoomHint.TextSize = 11
	zoomHint.TextColor3 = C.TEXT_MUTED
	zoomHint.Text = "Clique na peça para aproximar"
	zoomHint.ZIndex = 14
	zoomHint.Parent = itemFrame

	-- Caixa "Estatísticas do Item" (3 colunas: Valor Pedido, Condição, Categoria / Avaliação)
	local statsBox = Instance.new("Frame")
	statsBox.Name = "ItemStatsBox"
	statsBox.Position = UDim2.new(0, 0, 0.72, 6)
	statsBox.Size = UDim2.new(1, 0, 0.28, -6)
	statsBox.ZIndex = 12
	UITheme.applyPanelStyle(statsBox, C.CARD_INNER, C.PANEL_BG_ALT, C.GOLD_FRAME, R.CARD, 2)
	statsBox.Parent = leftCol

	local statsTitle = Instance.new("TextLabel")
	statsTitle.AnchorPoint = Vector2.new(0.5, 0)
	statsTitle.Position = UDim2.new(0.5, 0, 0, -10)
	statsTitle.Size = UDim2.new(0.62, 0, 0, 22)
	statsTitle.BackgroundColor3 = C.PANEL_BG_ALT
	statsTitle.Font = F.SUBTITLE
	statsTitle.TextSize = 12
	statsTitle.TextColor3 = C.TEXT_PRIMARY
	statsTitle.Text = "Estatísticas do Item"
	statsTitle.ZIndex = 14
	statsTitle.Parent = statsBox
	UITheme.addCorner(statsTitle, R.PILL)
	UITheme.addStroke(statsTitle, C.BRONZE_DARK, 1.4, 0.15)

	local statsRow = Instance.new("Frame")
	statsRow.BackgroundTransparency = 1
	statsRow.Position = UDim2.new(0, 8, 0, 16)
	statsRow.Size = UDim2.new(1, -16, 1, -22)
	statsRow.ZIndex = 13
	statsRow.Parent = statsBox
	local statsLayout = Instance.new("UIListLayout")
	statsLayout.FillDirection = Enum.FillDirection.Horizontal
	statsLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	statsLayout.Padding = UDim.new(0, 6)
	statsLayout.Parent = statsRow

	local function makeStatCol(name: string, caption: string): TextLabel
		local col = Instance.new("Frame")
		col.Name = name
		col.BackgroundTransparency = 1
		col.Size = UDim2.fromScale(0, 1)
		col.ZIndex = 13
		col.Parent = statsRow
		local cap = Instance.new("TextLabel")
		cap.Size = UDim2.new(1, 0, 0, 16)
		cap.BackgroundTransparency = 1
		cap.Font = F.BODY
		cap.TextSize = 11
		cap.TextColor3 = C.TEXT_MUTED
		cap.Text = caption
		cap.ZIndex = 13
		cap.Parent = col
		local val = Instance.new("TextLabel")
		val.Position = UDim2.new(0, 0, 0, 16)
		val.Size = UDim2.new(1, 0, 1, -18)
		val.BackgroundTransparency = 1
		val.Font = F.NUMBER
		val.TextSize = 14
		val.TextColor3 = C.TEXT_PRIMARY
		val.TextWrapped = true
		val.Text = "-"
		val.ZIndex = 13
		val.Parent = col
		return val
	end

	local statAskedVal = makeStatCol("ColAsked", "Valor Pedido")
	local statCondVal = makeStatCol("ColCondition", "Condição")
	local statStatusVal = makeStatCol("ColStatus", "Avaliação")

	-- ===== COLUNA DIREITA (NEGOCIAÇÃO COM CLIENTE) =====
	local rightCol = Instance.new("Frame")
	rightCol.Name = "RightColumn"
	rightCol.BackgroundTransparency = 1
	rightCol.Position = UDim2.new(0.43, 8, 0, 0)
	rightCol.Size = UDim2.new(0.57, -8, 1, 0)
	rightCol.ZIndex = 12
	rightCol.Parent = body

	local sectionHeader = Instance.new("Frame")
	sectionHeader.Name = "SectionHeader"
	sectionHeader.Size = UDim2.new(1, 0, 0, 28)
	sectionHeader.ZIndex = 12
	UITheme.applyPanelStyle(sectionHeader, C.PANEL_BG_ALT, Color3.fromRGB(222, 204, 174), C.INNER_BORDER, R.PILL, 1.4)
	sectionHeader.Parent = rightCol

	local sectionTitle = Instance.new("TextLabel")
	sectionTitle.Size = UDim2.fromScale(1, 1)
	sectionTitle.BackgroundTransparency = 1
	sectionTitle.Font = F.TITLE
	sectionTitle.TextSize = 14
	sectionTitle.TextColor3 = C.TEXT_PRIMARY
	sectionTitle.Text = "◆  NEGOCIAÇÃO COM CLIENTE  ◆"
	sectionTitle.ZIndex = 13
	sectionTitle.Parent = sectionHeader

	-- Cartão do cliente (retrato/emote + nome SEM personalidade + fala letra a letra)
	local clientCard = Instance.new("Frame")
	clientCard.Name = "ClientCard"
	clientCard.Position = UDim2.new(0, 0, 0, 34)
	clientCard.Size = UDim2.new(1, 0, 0, 82)
	clientCard.ZIndex = 12
	UITheme.applyPanelStyle(clientCard, C.CARD_INNER, C.PANEL_BG, C.INNER_BORDER, R.CARD, 1.8)
	clientCard.Parent = rightCol

	local portraitBox = Instance.new("Frame")
	portraitBox.Name = "PortraitBox"
	portraitBox.Position = UDim2.new(0, 10, 0, 10)
	portraitBox.Size = UDim2.new(0, 42, 0, 42)
	portraitBox.ZIndex = 13
	UITheme.applyPanelStyle(portraitBox, C.BRONZE_DARK, C.CARD_DARK, C.GOLD_FRAME, 21, 1.6)
	portraitBox.Parent = clientCard

	local portraitEmoji = Instance.new("TextLabel")
	portraitEmoji.Size = UDim2.fromScale(1, 1)
	portraitEmoji.BackgroundTransparency = 1
	portraitEmoji.TextSize = 22
	portraitEmoji.Text = "🧑"
	portraitEmoji.ZIndex = 14
	portraitEmoji.Parent = portraitBox

	local clientNameLabel = Instance.new("TextLabel")
	clientNameLabel.Name = "ClientNameLabel"
	clientNameLabel.Position = UDim2.new(0, 62, 0, 8)
	clientNameLabel.Size = UDim2.new(1, -72, 0, 20)
	clientNameLabel.BackgroundTransparency = 1
	clientNameLabel.Font = F.TITLE
	clientNameLabel.TextSize = 15
	clientNameLabel.TextColor3 = C.TEXT_PRIMARY
	clientNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	clientNameLabel.Text = "Cliente"
	clientNameLabel.ZIndex = 13
	clientNameLabel.Parent = clientCard

	local dialogueLabel = Instance.new("TextLabel")
	dialogueLabel.Name = "DialogueLabel"
	dialogueLabel.Position = UDim2.new(0, 62, 0, 28)
	dialogueLabel.Size = UDim2.new(1, -72, 0, 48)
	dialogueLabel.BackgroundTransparency = 1
	dialogueLabel.Font = F.BODY
	dialogueLabel.TextSize = 13
	dialogueLabel.TextColor3 = C.TEXT_MUTED
	dialogueLabel.TextXAlignment = Enum.TextXAlignment.Left
	dialogueLabel.TextYAlignment = Enum.TextYAlignment.Top
	dialogueLabel.TextWrapped = true
	dialogueLabel.Text = ""
	dialogueLabel.ZIndex = 13
	dialogueLabel.Parent = clientCard

	-- Barra de Paciência (APENAS visual, 4 faixas — SEM número/%)
	local patienceLabel = Instance.new("TextLabel")
	patienceLabel.Position = UDim2.new(0, 2, 0, 122)
	patienceLabel.Size = UDim2.new(1, -4, 0, 16)
	patienceLabel.BackgroundTransparency = 1
	patienceLabel.Font = F.SUBTITLE
	patienceLabel.TextSize = 11
	patienceLabel.TextColor3 = C.TEXT_PRIMARY
	patienceLabel.TextXAlignment = Enum.TextXAlignment.Left
	patienceLabel.Text = "PACIÊNCIA DO CLIENTE"
	patienceLabel.ZIndex = 12
	patienceLabel.Parent = rightCol

	local patienceTrack = Instance.new("Frame")
	patienceTrack.Name = "PatienceBarTrack"
	patienceTrack.Position = UDim2.new(0, 0, 0, 140)
	patienceTrack.Size = UDim2.new(1, 0, 0, 18)
	patienceTrack.BackgroundColor3 = C.PATIENCE_TRACK
	patienceTrack.BorderSizePixel = 0
	patienceTrack.ClipsDescendants = true
	patienceTrack.ZIndex = 12
	patienceTrack.Parent = rightCol
	UITheme.addCorner(patienceTrack, 9)
	UITheme.addStroke(patienceTrack, C.BRONZE_DARK, 1.8, 0)

	local patienceFill = Instance.new("Frame")
	patienceFill.Name = "PatienceBarFill"
	patienceFill.Size = UDim2.fromScale(1, 1)
	patienceFill.BackgroundColor3 = C.PATIENCE_GREEN
	patienceFill.BorderSizePixel = 0
	patienceFill.ZIndex = 13
	patienceFill.Parent = patienceTrack
	UITheme.addCorner(patienceFill, 9)

	-- Bloco Especialista (Aprendiz ativo no MVP; Júnior/Pleno bloqueados)
	local expertPanel = Instance.new("Frame")
	expertPanel.Name = "ExpertPanel"
	expertPanel.Position = UDim2.new(0, 0, 0, 166)
	expertPanel.Size = UDim2.new(1, 0, 0, 74)
	expertPanel.ZIndex = 12
	UITheme.applyPanelStyle(expertPanel, C.CARD_DARK, Color3.fromRGB(48, 33, 20), C.GOLD_FRAME, R.CARD, 2)
	expertPanel.Parent = rightCol

	local expertStatusLabel = Instance.new("TextLabel")
	expertStatusLabel.Name = "ExpertStatusLabel"
	expertStatusLabel.Position = UDim2.new(0, 10, 0, 6)
	expertStatusLabel.Size = UDim2.new(1, -20, 0, 24)
	expertStatusLabel.BackgroundTransparency = 1
	expertStatusLabel.Font = F.SUBTITLE
	expertStatusLabel.TextSize = 12
	expertStatusLabel.TextColor3 = C.TEXT_GOLD
	expertStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	expertStatusLabel.TextTruncate = Enum.TextTruncate.AtEnd
	expertStatusLabel.Text = "Especialista: aguardando avaliação"
	expertStatusLabel.ZIndex = 13
	expertStatusLabel.Parent = expertPanel

	local appDef = ExpertsConfig.EXPERTS.apprentice
	local junDef = ExpertsConfig.EXPERTS.junior
	local senDef = ExpertsConfig.EXPERTS.senior

	local expertRow = Instance.new("Frame")
	expertRow.BackgroundTransparency = 1
	expertRow.Position = UDim2.new(0, 10, 0, 34)
	expertRow.Size = UDim2.new(1, -20, 0, 32)
	expertRow.ZIndex = 13
	expertRow.Parent = expertPanel
	local exLayout = Instance.new("UIListLayout")
	exLayout.FillDirection = Enum.FillDirection.Horizontal
	exLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	exLayout.Padding = UDim.new(0, 6)
	exLayout.Parent = expertRow

	local apprenticeBtn = UITheme.createBeveledButton(
		expertRow,
		"ApprenticeBtn",
		string.format("%s • %s", appDef.displayName, formatCoins(appDef.cost)),
		UDim2.fromScale(0, 1),
		UDim2.new(),
		C.BTN_EXPERT,
		11,
		14,
		trackConn
	)
	local juniorBtn = UITheme.createBeveledButton(
		expertRow,
		"JuniorLockedBtn",
		string.format("%s (Em breve)", junDef.displayName),
		UDim2.fromScale(0, 1),
		UDim2.new(),
		C.BTN_LOCKED,
		11,
		14,
		trackConn
	)
	juniorBtn.Active = false
	local seniorBtn = UITheme.createBeveledButton(
		expertRow,
		"SeniorLockedBtn",
		string.format("%s (Em breve)", senDef.displayName),
		UDim2.fromScale(0, 1),
		UDim2.new(),
		C.BTN_LOCKED,
		11,
		14,
		trackConn
	)
	seniorBtn.Active = false

	-- Contraproposta (input + ▲/▼ + Enviar)
	local counterLabel = Instance.new("TextLabel")
	counterLabel.Position = UDim2.new(0, 2, 0, 248)
	counterLabel.Size = UDim2.new(1, -4, 0, 16)
	counterLabel.BackgroundTransparency = 1
	counterLabel.Font = F.SUBTITLE
	counterLabel.TextSize = 11
	counterLabel.TextColor3 = C.TEXT_PRIMARY
	counterLabel.TextXAlignment = Enum.TextXAlignment.Left
	counterLabel.Text = "Sua oferta (Moedas)"
	counterLabel.ZIndex = 12
	counterLabel.Parent = rightCol

	local counterRow = Instance.new("Frame")
	counterRow.BackgroundTransparency = 1
	counterRow.Position = UDim2.new(0, 0, 0, 266)
	counterRow.Size = UDim2.new(1, 0, 0, 36)
	counterRow.ZIndex = 12
	counterRow.Parent = rightCol

	local counterBox = Instance.new("TextBox")
	counterBox.Name = "OfferInputBox"
	counterBox.Size = UDim2.new(0.36, -4, 1, 0)
	counterBox.BackgroundColor3 = C.CARD_INNER
	counterBox.TextColor3 = C.TEXT_PRIMARY
	counterBox.PlaceholderColor3 = C.TEXT_MUTED
	counterBox.PlaceholderText = "Digite o valor"
	counterBox.Text = ""
	counterBox.Font = F.NUMBER
	counterBox.TextSize = 14
	counterBox.ClearTextOnFocus = false
	counterBox.BorderSizePixel = 0
	counterBox.ZIndex = 13
	counterBox.Parent = counterRow
	UITheme.addCorner(counterBox, R.BUTTON)
	UITheme.addStroke(counterBox, C.GOLD_FRAME, 1.8, 0)

	local stepUpBtn = UITheme.createBeveledButton(counterRow, "StepUpBtn", "▲", UDim2.new(0, 32, 1, 0), UDim2.new(0.36, 2, 0, 0), C.BTN_ACCEPT, 13, 13, trackConn)
	local stepDownBtn = UITheme.createBeveledButton(counterRow, "StepDownBtn", "▼", UDim2.new(0, 32, 1, 0), UDim2.new(0.36, 38, 0, 0), C.BTN_REJECT, 13, 13, trackConn)
	local sendCounterBtn = UITheme.createBeveledButton(counterRow, "SendCounterBtn", "Enviar Contraproposta", UDim2.new(0.64, -76, 1, 0), UDim2.new(0.36, 76, 0, 0), C.BTN_COUNTER, 13, 13, trackConn)

	-- Botões finais lado a lado: Aceitar / Recusar
	local actionRow = Instance.new("Frame")
	actionRow.BackgroundTransparency = 1
	actionRow.Position = UDim2.new(0, 0, 0, 310)
	actionRow.Size = UDim2.new(1, 0, 0, 38)
	actionRow.ZIndex = 12
	actionRow.Parent = rightCol

	local acceptBtn = UITheme.createBeveledButton(actionRow, "AcceptBtn", "Aceitar Proposta", UDim2.new(0.5, -4, 1, 0), UDim2.new(0, 0, 0, 0), C.BTN_ACCEPT, 14, 13, trackConn)
	local rejectBtn = UITheme.createBeveledButton(actionRow, "RejectBtn", "Recusar Cliente", UDim2.new(0.5, -4, 1, 0), UDim2.new(0.5, 4, 0, 0), C.BTN_REJECT, 14, 13, trackConn)

	-- Histórico compacto das ofertas
	local historyBox = Instance.new("ScrollingFrame")
	historyBox.Name = "OfferHistoryList"
	historyBox.Position = UDim2.new(0, 0, 0, 356)
	historyBox.Size = UDim2.new(1, 0, 1, -356)
	historyBox.BackgroundColor3 = C.CARD_INNER
	historyBox.BorderSizePixel = 0
	historyBox.ScrollBarThickness = 4
	historyBox.ScrollBarImageColor3 = C.BRONZE_DARK
	historyBox.AutomaticCanvasSize = Enum.AutomaticSize.Y
	historyBox.CanvasSize = UDim2.new(0, 0, 0, 0)
	historyBox.ZIndex = 12
	historyBox.Parent = rightCol
	UITheme.addCorner(historyBox, R.PILL)
	UITheme.addStroke(historyBox, C.INNER_BORDER, 1.2, 0.25)
	local histLayout = Instance.new("UIListLayout")
	histLayout.Padding = UDim.new(0, 2)
	histLayout.Parent = historyBox
	local histPad = Instance.new("UIPadding")
	histPad.PaddingLeft = UDim.new(0, 8)
	histPad.PaddingRight = UDim.new(0, 8)
	histPad.PaddingTop = UDim.new(0, 4)
	histPad.PaddingBottom = UDim.new(0, 4)
	histPad.Parent = historyBox

	-- Botão Fechar centralizado na base
	local closeBtn = UITheme.createBeveledButton(
		dealWindow,
		"CloseButton",
		"✕  FECHAR",
		UDim2.new(0, 168, 0, 38),
		UDim2.new(0.5, -84, 1, -44),
		C.BTN_REJECT,
		15,
		16,
		trackConn
	)

	-- ===== DRAWER (Estoque / Melhorias no mesmo tema!) =====
	local drawer = Instance.new("Frame")
	drawer.Name = "SideDrawer"
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -18, 0, 56)
	drawer.Size = UDim2.new(0, 372, 0, 290)
	drawer.Visible = false
	drawer.ZIndex = 20
	UITheme.applyPanelStyle(drawer, C.PANEL_BG, C.PANEL_BG_ALT, C.GOLD_FRAME, R.PANEL, 2.2)
	drawer.Parent = screenGui

	local drawerTitle = Instance.new("TextLabel")
	drawerTitle.BackgroundTransparency = 1
	drawerTitle.Position = UDim2.new(0, 12, 0, 8)
	drawerTitle.Size = UDim2.new(1, -24, 0, 22)
	drawerTitle.Font = F.TITLE
	drawerTitle.TextSize = 15
	drawerTitle.TextColor3 = C.TEXT_PRIMARY
	drawerTitle.TextXAlignment = Enum.TextXAlignment.Left
	drawerTitle.ZIndex = 21
	drawerTitle.Parent = drawer

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.new(0, 10, 0, 36)
	scroll.Size = UDim2.new(1, -20, 1, -46)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = C.BRONZE_DARK
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 21
	scroll.Parent = drawer
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.Parent = scroll

	-- ===== MODAL RESUMO DO DIA =====
	local summaryModal = Instance.new("Frame")
	summaryModal.Name = "SummaryModal"
	summaryModal.AnchorPoint = Vector2.new(0.5, 0.5)
	summaryModal.Position = UDim2.fromScale(0.5, 0.48)
	summaryModal.Size = UDim2.new(0, 380, 0, 260)
	summaryModal.Visible = false
	summaryModal.ZIndex = 30
	UITheme.applyPanelStyle(summaryModal, C.PANEL_BG, C.PANEL_BG_ALT, C.GOLD_FRAME, R.WINDOW, 3)
	summaryModal.Parent = screenGui

	local summaryTitle = Instance.new("TextLabel")
	summaryTitle.BackgroundTransparency = 1
	summaryTitle.Position = UDim2.new(0, 16, 0, 12)
	summaryTitle.Size = UDim2.new(1, -32, 0, 26)
	summaryTitle.Font = F.TITLE
	summaryTitle.TextSize = 18
	summaryTitle.TextColor3 = C.TEXT_PRIMARY
	summaryTitle.Text = "Resumo do Dia"
	summaryTitle.ZIndex = 31
	summaryTitle.Parent = summaryModal

	local summaryBody = Instance.new("TextLabel")
	summaryBody.BackgroundTransparency = 1
	summaryBody.Position = UDim2.new(0, 18, 0, 44)
	summaryBody.Size = UDim2.new(1, -36, 0, 152)
	summaryBody.Font = F.BODY
	summaryBody.TextSize = 14
	summaryBody.TextColor3 = C.TEXT_PRIMARY
	summaryBody.TextXAlignment = Enum.TextXAlignment.Left
	summaryBody.TextYAlignment = Enum.TextYAlignment.Top
	summaryBody.ZIndex = 31
	summaryBody.Parent = summaryModal

	local summaryClose = UITheme.createBeveledButton(summaryModal, "SummaryClose", "Continuar", UDim2.new(0, 148, 0, 34), UDim2.new(0.5, -74, 1, -46), C.BTN_ACCEPT, 13, 31, trackConn)
	janitor:add(summaryClose.Activated:Connect(function()
		summaryModal.Visible = false
	end))

	-- ===== HELPERS DE INTERAÇÃO E ANIMAÇÃO =====
	local function setActionsEnabled(enabled: boolean)
		actionsLocked = not enabled
		sendCounterBtn.Active = enabled
		acceptBtn.Active = enabled
		rejectBtn.Active = enabled
		apprenticeBtn.Active = enabled and not (currentOffer and currentOffer.expertUsed)
		stepUpBtn.Active = enabled
		stepDownBtn.Active = enabled
		local alpha = enabled and 0 or 0.45
		for _, btn in ipairs({ sendCounterBtn, acceptBtn, rejectBtn, apprenticeBtn }) do
			local a = btn.Active and 0 or 0.45
			local btnLbl = btn:FindFirstChild("ButtonLabel") :: TextLabel?
			if btnLbl then
				btnLbl.TextTransparency = a
			else
				btn.TextTransparency = a
			end
		end
	end

	local function playDialogueTypewriter(text: string, delayBefore: number)
		dialogueToken += 1
		local myToken = dialogueToken
		lastDialogueShown = text
		task.spawn(function()
			if delayBefore > 0 then
				dialogueLabel.Text = "..."
				setActionsEnabled(false)
				task.wait(delayBefore)
				if myToken ~= dialogueToken then
					return
				end
			end
			local full = string.format('"%s"', text)
			local len = utf8.len(full) or #full
			for i = 1, len do
				if myToken ~= dialogueToken then
					return
				end
				local byteEnd = utf8.offset(full, i + 1)
				dialogueLabel.Text = byteEnd and string.sub(full, 1, byteEnd - 1) or full
				task.wait(T.TYPEWRITER_CHAR_DELAY)
			end
			setActionsEnabled(true)
		end)
	end

	local function refreshHistory(entries: { OfferHistoryEntry }?)
		for _, child in ipairs(historyBox:GetChildren()) do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		if not entries or #entries == 0 then
			return
		end
		for i = #entries, math.max(1, #entries - 5), -1 do
			local e = entries[i]
			local row = Instance.new("TextLabel")
			row.Size = UDim2.new(1, 0, 0, 16)
			row.BackgroundTransparency = 1
			row.Font = F.BODY
			row.TextSize = 11
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = e.speaker == "Player" and C.BTN_COUNTER or C.TEXT_PRIMARY
			row.Text = string.format("%s: %s", e.speaker == "Player" and "Você" or "Cliente", formatCoins(e.amount))
			row.ZIndex = 13
			row.Parent = historyBox
		end
	end

	local function refreshTop()
		if not currentState then
			return
		end
		topLabel.Text = string.format(
			"%s  |  Rep: %d  |  Dia %d  |  Estoque: %d/%d",
			formatCoins(currentState.money or 0),
			currentState.reputation or 0,
			currentState.day or 1,
			currentState.stock and #currentState.stock or 0,
			currentState.stockCapacity or 10
		)
	end

	local function refreshOffer()
		local shouldShow = currentOffer ~= nil and isBehindCounter and manuallyClosedOfferId ~= (currentOffer and currentOffer.negotiationId)
		if not shouldShow or not currentOffer then
			offerBackdrop.Visible = false
			dealWindow.Visible = false
			if currentOffer and not isBehindCounter then
				feedbackLabel.Text = "  Cliente esperando no balcão! Volte para a zona verde para negociar."
				feedbackLabel.TextColor3 = C.TEXT_GOLD
			end
			return
		end

		local isNew = lastAnimatedOfferId ~= currentOffer.negotiationId or not dealWindow.Visible
		lastAnimatedOfferId = currentOffer.negotiationId
		offerBackdrop.Visible = true
		dealWindow.Visible = true
		if isNew then
			winScale.Scale = 0.92
			TweenService:Create(winScale, TweenInfo.new(T.POP_IN, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end

		local condInfo = CONDITION_META[currentOffer.condition] or CONDITION_META.Worn
		local catLabel = CATEGORY_LABELS[currentOffer.category] or currentOffer.category
		local ask = currentOffer.lastNpcCounter or currentOffer.askingPrice

		itemNameLabel.Text = string.upper(currentOffer.itemName)
		itemDescLabel.Text = currentOffer.description
		statAskedVal.Text = formatCoins(ask)
		statCondVal.Text = condInfo.label
		statCondVal.TextColor3 = condInfo.color

		-- Ícone por categoria (substituível por ImageLabel 2D quando arte final estiver pronta)
		local glyphByCat: { [ItemCategory]: string } = {
			Antiques = "🏺",
			Electronics = "📻",
			Jewelry = "💍",
			Art = "🖼️",
			Collectibles = "🪙",
		}
		itemIconGlyph.Text = glyphByCat[currentOffer.category] or "📦"

		-- Raridade e cores SOMENTE após avaliação do especialista (Seção 4.9 / 4.14)
		if currentOffer.expertReport then
			local rar = RARITY_META[currentOffer.rarity] or RARITY_META.Common
			statStatusVal.Text = string.format("%s\n(%s)", catLabel, rar.label)
			statStatusVal.TextColor3 = rar.color
			if itemFrameStroke then
				itemFrameStroke.Color = rar.color
			end
		else
			statStatusVal.Text = string.format("%s\n(Não avaliado)", catLabel)
			statStatusVal.TextColor3 = C.TEXT_MUTED
			if itemFrameStroke then
				itemFrameStroke.Color = C.BRONZE_DARK
			end
		end

		-- Cliente: APENAS nome (NUNCA rótulo da personalidade!)
		clientNameLabel.Text = currentOffer.npcName
		queueText.Text = string.format("Fila: %d", currentOffer.queueCount or 0)

		-- Diálogo com pausa de 1,2 s nas respostas do NPC (letra a letra)
		if currentOffer.dialogue ~= lastDialogueShown or isNew then
			local pause = (not isNew and currentOffer.dialogue ~= "") and T.NPC_RESPONSE_PAUSE_SECONDS or 0
			playDialogueTypewriter(currentOffer.dialogue, pause)
		end

		-- Barra de paciência em 4 faixas visuais (SEM número/%)
		local ratio = math.clamp(currentOffer.tolerance / math.max(1, currentOffer.maxTolerance), 0, 1)
		local barColor = ratio > 0.55 and C.PATIENCE_GREEN
			or (ratio > 0.25 and C.PATIENCE_YELLOW
			or (ratio > 0.02 and C.PATIENCE_RED or C.PATIENCE_EMPTY))
		TweenService:Create(patienceFill, TweenInfo.new(T.BAR, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = UDim2.fromScale(ratio, 1),
			BackgroundColor3 = barColor,
		}):Play()

		-- Parecer do especialista
		if currentOffer.expertReport then
			local r = currentOffer.expertReport
			local vm = VERDICT_META[r.verdict] or VERDICT_META.Inconclusive
			expertStatusLabel.Text = string.format(
				"%s: %s–%s Moedas • %s",
				r.expertName,
				formatShortNumber(r.estimatedLow),
				formatShortNumber(r.estimatedHigh),
				vm.label
			)
			expertStatusLabel.TextColor3 = vm.color
		else
			expertStatusLabel.Text = "Especialista: aguardando avaliação"
			expertStatusLabel.TextColor3 = C.TEXT_GOLD
		end

		local serverLocked = currentOffer.negotiationState == "NPCResponding"
			or currentOffer.negotiationState == "ExpertAnalyzing"
		setActionsEnabled(not serverLocked)
		refreshHistory(currentOffer.offerHistory)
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
				empty.Font = F.BODY
				empty.TextSize = 13
				empty.TextColor3 = C.TEXT_MUTED
				empty.Text = "Nenhum item no estoque ainda."
				empty.ZIndex = 22
				empty.Parent = scroll
			else
				for _, item in ipairs(stock) do
					local condInfo = CONDITION_META[item.condition]
					local condLabel = condInfo and condInfo.label or item.condition
					local txt = string.format("Vender: %s (%s) — Pago %s", item.itemName, condLabel, formatCoins(item.paidPrice))
					local btn = UITheme.createBeveledButton(scroll, "StockItem_" .. item.uid, txt, UDim2.new(1, -6, 0, 32), UDim2.new(), C.BTN_ACCEPT, 12, 22)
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
					or string.format("%s (%s | Rep %d)", def.name, formatCoins(def.cost), def.requiredReputation)
				local btn = UITheme.createBeveledButton(
					scroll,
					"Upg_" .. id,
					label,
					UDim2.new(1, -6, 0, 34),
					UDim2.new(),
					owned and C.BTN_ACCEPT or C.BTN_EXPERT,
					12,
					22
				)
				btn.Activated:Connect(function()
					PawnShopController.buyUpgrade(id)
				end)
			end
		end
	end

	local function stepOffer(direction: number)
		if not currentOffer or actionsLocked then
			return
		end
		local ref = currentOffer.lastNpcCounter or currentOffer.askingPrice
		local raw = string.gsub(counterBox.Text, "[^%d]", "")
		local currentVal = tonumber(raw) or math.floor(ref * 0.8 + 0.5)
		local delta = math.max(5, math.floor(ref * 0.05 + 0.5))
		counterBox.Text = tostring(math.max(1, currentVal + direction * delta))
	end

	local function submitCounterOffer()
		if actionsLocked then
			return
		end
		local raw = string.gsub(counterBox.Text, "[^%d]", "")
		local val = tonumber(raw)
		if val and val > 0 then
			PawnShopController.counterOffer(val)
			counterBox.Text = ""
		end
	end

	janitor:add(itemPreviewBtn.Activated:Connect(function()
		isItemZoomed = not isItemZoomed
		TweenService:Create(itemPreviewScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Scale = isItemZoomed and 1.24 or 1.0,
		}):Play()
		zoomHint.Text = isItemZoomed and "Clique para afastar" or "Clique na peça para aproximar"
	end))

	janitor:add(nextBtn.Activated:Connect(PawnShopController.nextCustomer))
	janitor:add(stockBtn.Activated:Connect(function()
		activeDrawer = activeDrawer == "Stock" and nil or "Stock"
		renderDrawer()
	end))
	janitor:add(upgBtn.Activated:Connect(function()
		activeDrawer = activeDrawer == "Upgrades" and nil or "Upgrades"
		renderDrawer()
	end))
	janitor:add(stepUpBtn.Activated:Connect(function() stepOffer(1) end))
	janitor:add(stepDownBtn.Activated:Connect(function() stepOffer(-1) end))
	janitor:add(sendCounterBtn.Activated:Connect(submitCounterOffer))
	janitor:add(counterBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submitCounterOffer()
		end
	end))
	janitor:add(acceptBtn.Activated:Connect(function()
		if not actionsLocked then
			PawnShopController.acceptOffer()
		end
	end))
	janitor:add(rejectBtn.Activated:Connect(function()
		if not actionsLocked then
			PawnShopController.rejectOffer()
		end
	end))
	janitor:add(apprenticeBtn.Activated:Connect(function()
		if not actionsLocked and currentOffer and not currentOffer.expertUsed then
			PawnShopController.callExpert("apprentice")
		end
	end))
	janitor:add(closeBtn.Activated:Connect(function()
		if currentOffer then
			manuallyClosedOfferId = currentOffer.negotiationId
		end
		refreshOffer()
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
		manuallyClosedOfferId = nil
		refreshOffer()
	end))
	janitor:add(Remotes.getEvent("PawnClockUpdated").OnClientEvent:Connect(function() end))
	janitor:add(Remotes.getEvent("PawnOfferClosed").OnClientEvent:Connect(function(reason: string)
		dialogueToken += 1
		currentOffer = nil
		manuallyClosedOfferId = nil
		lastAnimatedOfferId = nil
		lastDialogueShown = ""
		isItemZoomed = false
		itemPreviewScale.Scale = 1
		refreshOffer()
		feedbackLabel.Text = "  " .. reason
		feedbackLabel.TextColor3 = C.TEXT_ON_DARK
	end))
	janitor:add(Remotes.getEvent("PawnFeedback").OnClientEvent:Connect(function(ok: boolean, message: string)
		feedbackLabel.Text = "  " .. message
		feedbackLabel.TextColor3 = ok and C.VERDICT_AUTH or C.VERDICT_FAKE
	end))
	janitor:add(Remotes.getEvent("PawnDaySummary").OnClientEvent:Connect(function(s: DaySummary)
		summaryTitle.Text = string.format("Resumo do Dia %d", s.day)
		summaryBody.Text = string.format(
			"Negócios fechados: %d\nClientes perdidos: %d\nGasto em compras: %s\nRecebido em vendas: %s\nMultas: %s\nAluguel pago: %s\n\nLucro líquido: %s\nMeta (%s): %s",
			s.dealsClosed,
			s.dealsLost,
			formatCoins(s.spentOnBuying),
			formatCoins(s.earnedFromSales),
			formatCoins(s.finesPaid),
			formatCoins(s.rentPaid),
			formatCoins(s.netProfit),
			formatCoins(s.goalAmount),
			s.goalMet and "ATINGIDA!" or "Não atingida"
		)
		summaryModal.Visible = true
	end))

	screenGui.Parent = playerGui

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
	Logger.info(SCOPE, "PawnShopGuiController iniciado (tema pergaminho + dourado v0.7).")
end

return PawnShopGuiController
