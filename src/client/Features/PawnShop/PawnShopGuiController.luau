--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Experts = require(ReplicatedStorage.Shared.Config.Experts)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local PawnShopController = require(script.Parent.PawnShopController)

type PublicOfferView = PawnShopTypes.PublicOfferView
type PublicStockItem = PawnShopTypes.PublicStockItem
type DaySummary = PawnShopTypes.DaySummary

local SCOPE = "PawnShopGuiController"

local PawnShopGuiController = {
	Name = "PawnShopGuiController",
}

local janitor = Janitor.new()
local currentState: any = nil
local currentOffer: PublicOfferView? = nil
local activeDrawer: "Stock" | "Upgrades" | nil = nil
local isBehindCounter = false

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
		if k == 0 then break end
	end
	return "$" .. formatted
end

local function makeButton(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Text = text
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.BorderSizePixel = 0
	btn.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = btn
	return btn
end

local function buildUi(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("PawnShopHud")
	if existing then existing:Destroy() end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "PawnShopHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	-- ===== TOP HUD (Dinheiro, Reputação, Dia, Estoque) =====
	local topLabel = Instance.new("TextLabel")
	topLabel.Position = UDim2.new(0, 18, 0, 16)
	topLabel.Size = UDim2.new(0, 480, 0, 32)
	topLabel.BackgroundTransparency = 1
	topLabel.Font = Enum.Font.GothamBlack
	topLabel.TextSize = 22
	topLabel.TextColor3 = Color3.fromRGB(155, 228, 148)
	topLabel.TextXAlignment = Enum.TextXAlignment.Left
	topLabel.Text = "$500  |  Rep: 0  |  Dia 1  |  Estoque: 0/10"
	topLabel.Parent = screenGui
	local topStroke = Instance.new("UIStroke")
	topStroke.Color = Color3.fromRGB(16, 20, 24)
	topStroke.Thickness = 2.2
	topStroke.Parent = topLabel

	local feedbackLabel = Instance.new("TextLabel")
	feedbackLabel.Position = UDim2.new(0, 18, 0, 52)
	feedbackLabel.Size = UDim2.new(0, 480, 0, 24)
	feedbackLabel.BackgroundColor3 = Color3.fromRGB(22, 24, 32)
	feedbackLabel.BackgroundTransparency = 0.22
	feedbackLabel.Font = Enum.Font.Gotham
	feedbackLabel.TextSize = 12
	feedbackLabel.TextColor3 = Color3.fromRGB(225, 235, 250)
	feedbackLabel.TextXAlignment = Enum.TextXAlignment.Left
	feedbackLabel.Text = "  Clique em 'Próximo Cliente' para começar a negociar."
	feedbackLabel.BorderSizePixel = 0
	feedbackLabel.Parent = screenGui
	local fbC = Instance.new("UICorner"); fbC.CornerRadius = UDim.new(0, 6); fbC.Parent = feedbackLabel

	-- Nav buttons (direita)
	local nav = Instance.new("Frame")
	nav.AnchorPoint = Vector2.new(1, 0)
	nav.Position = UDim2.new(1, -16, 0, 16)
	nav.Size = UDim2.new(0, 368, 0, 36)
	nav.BackgroundTransparency = 1
	nav.Parent = screenGui

	local nextBtn = makeButton(nav, "Próximo Cliente", UDim2.new(0, 136, 1, 0), UDim2.new(0, 0, 0, 0), Color3.fromRGB(48, 168, 112))
	local stockBtn = makeButton(nav, "Estoque", UDim2.new(0, 102, 1, 0), UDim2.new(0, 144, 0, 0), Color3.fromRGB(60, 120, 200))
	local upgBtn = makeButton(nav, "Melhorias", UDim2.new(0, 114, 1, 0), UDim2.new(0, 254, 0, 0), Color3.fromRGB(138, 88, 215))

	-- ===== CARTÃO DE NEGOCIAÇÃO =====
	local card = Instance.new("Frame")
	card.Name = "OfferCard"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -16)
	card.Size = UDim2.new(0, 560, 0, 258)
	card.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = screenGui
	local cc = Instance.new("UICorner"); cc.CornerRadius = UDim.new(0, 12); cc.Parent = card
	local cs = Instance.new("UIStroke"); cs.Color = Color3.fromRGB(85, 92, 118); cs.Thickness = 2; cs.Parent = card

	local itemTitle = Instance.new("TextLabel")
	itemTitle.BackgroundTransparency = 1
	itemTitle.Position = UDim2.new(0, 16, 0, 10)
	itemTitle.Size = UDim2.new(1, -160, 0, 24)
	itemTitle.Font = Enum.Font.GothamBlack
	itemTitle.TextSize = 18
	itemTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	itemTitle.TextXAlignment = Enum.TextXAlignment.Left
	itemTitle.Parent = card

	local askLabel = Instance.new("TextLabel")
	askLabel.BackgroundTransparency = 1
	askLabel.AnchorPoint = Vector2.new(1, 0)
	askLabel.Position = UDim2.new(1, -16, 0, 10)
	askLabel.Size = UDim2.new(0, 140, 0, 24)
	askLabel.Font = Enum.Font.GothamBlack
	askLabel.TextSize = 18
	askLabel.TextColor3 = Color3.fromRGB(250, 212, 95)
	askLabel.TextXAlignment = Enum.TextXAlignment.Right
	askLabel.Parent = card

	local metaLabel = Instance.new("TextLabel")
	metaLabel.BackgroundTransparency = 1
	metaLabel.Position = UDim2.new(0, 16, 0, 34)
	metaLabel.Size = UDim2.new(1, -32, 0, 18)
	metaLabel.Font = Enum.Font.Gotham
	metaLabel.TextSize = 12
	metaLabel.TextColor3 = Color3.fromRGB(185, 198, 220)
	metaLabel.TextXAlignment = Enum.TextXAlignment.Left
	metaLabel.Parent = card

	local dialogueLabel = Instance.new("TextLabel")
	dialogueLabel.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
	dialogueLabel.Position = UDim2.new(0, 16, 0, 56)
	dialogueLabel.Size = UDim2.new(1, -32, 0, 34)
	dialogueLabel.Font = Enum.Font.GothamMedium
	dialogueLabel.TextSize = 13
	dialogueLabel.TextColor3 = Color3.fromRGB(238, 242, 252)
	dialogueLabel.TextWrapped = true
	dialogueLabel.BorderSizePixel = 0
	dialogueLabel.Parent = card
	local dc = Instance.new("UICorner"); dc.CornerRadius = UDim.new(0, 6); dc.Parent = dialogueLabel

	-- Barra de Tolerância
	local tolBg = Instance.new("Frame")
	tolBg.Position = UDim2.new(0, 16, 0, 98)
	tolBg.Size = UDim2.new(1, -150, 0, 18)
	tolBg.BackgroundColor3 = Color3.fromRGB(45, 48, 60)
	tolBg.BorderSizePixel = 0
	tolBg.Parent = card
	local tbC = Instance.new("UICorner"); tbC.CornerRadius = UDim.new(0, 6); tbC.Parent = tolBg

	local tolFill = Instance.new("Frame")
	tolFill.Size = UDim2.new(1, 0, 1, 0)
	tolFill.BackgroundColor3 = Color3.fromRGB(78, 205, 118)
	tolFill.BorderSizePixel = 0
	tolFill.Parent = tolBg
	local tfC = Instance.new("UICorner"); tfC.CornerRadius = UDim.new(0, 6); tfC.Parent = tolFill

	local tolText = Instance.new("TextLabel")
	tolText.BackgroundTransparency = 1
	tolText.Size = UDim2.new(1, 0, 1, 0)
	tolText.Font = Enum.Font.GothamBold
	tolText.TextSize = 11
	tolText.TextColor3 = Color3.fromRGB(255, 255, 255)
	tolText.Text = "Tolerância: 100%"
	tolText.Parent = tolBg

	local roundsLabel = Instance.new("TextLabel")
	roundsLabel.BackgroundTransparency = 1
	roundsLabel.AnchorPoint = Vector2.new(1, 0)
	roundsLabel.Position = UDim2.new(1, -16, 0, 98)
	roundsLabel.Size = UDim2.new(0, 120, 0, 18)
	roundsLabel.Font = Enum.Font.GothamBold
	roundsLabel.TextSize = 12
	roundsLabel.TextColor3 = Color3.fromRGB(215, 220, 235)
	roundsLabel.TextXAlignment = Enum.TextXAlignment.Right
	roundsLabel.Parent = card

	-- Linha de Parecer do Especialista
	local reportLabel = Instance.new("TextLabel")
	reportLabel.BackgroundTransparency = 1
	reportLabel.Position = UDim2.new(0, 16, 0, 120)
	reportLabel.Size = UDim2.new(1, -32, 0, 22)
	reportLabel.Font = Enum.Font.GothamBold
	reportLabel.TextSize = 12
	reportLabel.TextColor3 = Color3.fromRGB(165, 215, 255)
	reportLabel.TextXAlignment = Enum.TextXAlignment.Left
	reportLabel.Text = "Parecer do especialista: (nenhum)"
	reportLabel.Parent = card

	-- Contraproposta
	local counterBox = Instance.new("TextBox")
	counterBox.Position = UDim2.new(0, 16, 0, 150)
	counterBox.Size = UDim2.new(0, 180, 0, 34)
	counterBox.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
	counterBox.TextColor3 = Color3.fromRGB(255, 255, 255)
	counterBox.PlaceholderColor3 = Color3.fromRGB(150, 156, 174)
	counterBox.PlaceholderText = "Sua oferta ($)"
	counterBox.Text = ""
	counterBox.Font = Enum.Font.GothamBold
	counterBox.TextSize = 14
	counterBox.ClearTextOnFocus = false
	counterBox.BorderSizePixel = 0
	counterBox.Parent = card
	local cbC = Instance.new("UICorner"); cbC.CornerRadius = UDim.new(0, 6); cbC.Parent = counterBox

	local counterBtn = makeButton(card, "Contraproposta", UDim2.new(0, 128, 0, 34), UDim2.new(0, 204, 0, 150), Color3.fromRGB(65, 130, 225))
	local acceptBtn = makeButton(card, "Aceitar", UDim2.new(0, 102, 0, 34), UDim2.new(0, 340, 0, 150), Color3.fromRGB(48, 172, 108))
	local rejectBtn = makeButton(card, "Recusar", UDim2.new(0, 94, 0, 34), UDim2.new(0, 450, 0, 150), Color3.fromRGB(195, 72, 72))

	-- Botões de Especialistas
	local internBtn = makeButton(card, "Estagiário ($35)", UDim2.new(0, 168, 0, 30), UDim2.new(0, 16, 0, 198), Color3.fromRGB(92, 98, 120))
	local appraiserBtn = makeButton(card, "Avaliador ($95)", UDim2.new(0, 172, 0, 30), UDim2.new(0, 194, 0, 198), Color3.fromRGB(108, 86, 168))
	local masterBtn = makeButton(card, "Mestre ($210)", UDim2.new(0, 168, 0, 30), UDim2.new(0, 376, 0, 198), Color3.fromRGB(178, 132, 48))

	-- ===== DRAWER (Estoque / Melhorias) =====
	local drawer = Instance.new("Frame")
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -16, 0, 62)
	drawer.Size = UDim2.new(0, 368, 0, 290)
	drawer.BackgroundColor3 = Color3.fromRGB(22, 25, 34)
	drawer.BackgroundTransparency = 0.06
	drawer.BorderSizePixel = 0
	drawer.Visible = false
	drawer.Parent = screenGui
	local dwC = Instance.new("UICorner"); dwC.CornerRadius = UDim.new(0, 10); dwC.Parent = drawer

	local drawerTitle = Instance.new("TextLabel")
	drawerTitle.BackgroundTransparency = 1
	drawerTitle.Position = UDim2.new(0, 12, 0, 8)
	drawerTitle.Size = UDim2.new(1, -24, 0, 22)
	drawerTitle.Font = Enum.Font.GothamBlack
	drawerTitle.TextSize = 15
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
	local list = Instance.new("UIListLayout"); list.Padding = UDim.new(0, 6); list.Parent = scroll

	-- ===== MODAL RESUMO DO DIA =====
	local summaryModal = Instance.new("Frame")
	summaryModal.AnchorPoint = Vector2.new(0.5, 0.5)
	summaryModal.Position = UDim2.new(0.5, 0, 0.45, 0)
	summaryModal.Size = UDim2.new(0, 360, 0, 240)
	summaryModal.BackgroundColor3 = Color3.fromRGB(24, 28, 40)
	summaryModal.BorderSizePixel = 0
	summaryModal.Visible = false
	summaryModal.Parent = screenGui
	local smC = Instance.new("UICorner"); smC.CornerRadius = UDim.new(0, 12); smC.Parent = summaryModal
	local smS = Instance.new("UIStroke"); smS.Color = Color3.fromRGB(235, 195, 85); smS.Thickness = 2; smS.Parent = summaryModal

	local summaryTitle = Instance.new("TextLabel")
	summaryTitle.BackgroundTransparency = 1
	summaryTitle.Position = UDim2.new(0, 16, 0, 12)
	summaryTitle.Size = UDim2.new(1, -32, 0, 26)
	summaryTitle.Font = Enum.Font.GothamBlack
	summaryTitle.TextSize = 18
	summaryTitle.TextColor3 = Color3.fromRGB(255, 220, 100)
	summaryTitle.Text = "Resumo do Dia"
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
	summaryBody.Parent = summaryModal

	local summaryClose = makeButton(summaryModal, "Continuar", UDim2.new(0, 140, 0, 32), UDim2.new(0.5, -70, 1, -44), Color3.fromRGB(52, 168, 108))
	janitor:add(summaryClose.Activated:Connect(function() summaryModal.Visible = false end))

	local function refreshTop()
		if not currentState then return end
		topLabel.Text = string.format(
			"%s  |  Rep: %d  |  Dia %d  |  Estoque: %d/%d",
			formatMoney(currentState.money or 0),
			currentState.reputation or 0,
			currentState.day or 1,
			currentState.stock and #currentState.stock or 0,
			currentState.stockCapacity or 10
		)
	end

	local function refreshOffer()
		if not currentOffer or not isBehindCounter then
			card.Visible = false
			if currentOffer and not isBehindCounter then
				feedbackLabel.Text = "  Cliente esperando no balcão! Volte atrás do balcão para negociar."
			end
			return
		end
		card.Visible = true
		local ask = currentOffer.lastNpcCounter or currentOffer.askingPrice
		itemTitle.Text = string.format("%s (%s)", currentOffer.itemName, currentOffer.condition)
		askLabel.Text = formatMoney(ask)
		metaLabel.Text = string.format("%s • %s • %s • %s", currentOffer.npcName, currentOffer.personalityName, currentOffer.category, currentOffer.rarity)
		dialogueLabel.Text = string.format('"%s"', currentOffer.dialogue)

		local tolRatio = math.clamp(currentOffer.tolerance / math.max(1, currentOffer.maxTolerance), 0, 1)
		tolFill.Size = UDim2.new(tolRatio, 0, 1, 0)
		tolFill.BackgroundColor3 = tolRatio > 0.55 and Color3.fromRGB(78, 205, 118)
			or (tolRatio > 0.25 and Color3.fromRGB(235, 185, 65) or Color3.fromRGB(220, 72, 72))
		tolText.Text = string.format("Tolerância: %d%%", math.floor(currentOffer.tolerance + 0.5))
		roundsLabel.Text = string.format("Rodadas: %d/%d", currentOffer.roundsRemaining, currentOffer.maxRounds)

		if currentOffer.expertReport then
			local r = currentOffer.expertReport
			reportLabel.Text = string.format("Parecer (%s): %s–%s | %s — %s", r.expertName, formatMoney(r.estimatedLow), formatMoney(r.estimatedHigh), r.verdict, r.notes)
		else
			reportLabel.Text = "Parecer do especialista: (ainda não avaliado)"
		end
	end

	local function renderDrawer()
		for _, child in ipairs(scroll:GetChildren()) do
			if not child:IsA("UIListLayout") then child:Destroy() end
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
				empty.BackgroundTransparency = 1; empty.Size = UDim2.new(1, -6, 0, 28)
				empty.Font = Enum.Font.Gotham; empty.TextSize = 13; empty.TextColor3 = Color3.fromRGB(185, 195, 210)
				empty.Text = "Nenhum item no estoque ainda."; empty.Parent = scroll
			else
				for _, item in ipairs(stock) do
					local txt = string.format("Vender: %s (%s) — Pago %s", item.itemName, item.condition, formatMoney(item.paidPrice))
					local btn = makeButton(scroll, txt, UDim2.new(1, -6, 0, 32), UDim2.new(), Color3.fromRGB(52, 138, 92))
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
				local btn = makeButton(scroll, label, UDim2.new(1, -6, 0, 34), UDim2.new(), owned and Color3.fromRGB(60, 145, 95) or Color3.fromRGB(128, 86, 208))
				btn.Activated:Connect(function()
					PawnShopController.buyUpgrade(id)
				end)
			end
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
	janitor:add(counterBtn.Activated:Connect(function()
		local val = tonumber(counterBox.Text)
		if val then
			PawnShopController.counterOffer(val)
			counterBox.Text = ""
		end
	end))

	janitor:add(internBtn.Activated:Connect(function() PawnShopController.callExpert("Intern") end))
	janitor:add(appraiserBtn.Activated:Connect(function() PawnShopController.callExpert("Appraiser") end))
	janitor:add(masterBtn.Activated:Connect(function() PawnShopController.callExpert("Master") end))

	janitor:add(Remotes.getEvent("PawnDataUpdated").OnClientEvent:Connect(function(data)
		currentState = data
		refreshTop()
		if activeDrawer then renderDrawer() end
	end))
	janitor:add(Remotes.getEvent("PawnOfferUpdated").OnClientEvent:Connect(function(offer: PublicOfferView)
		currentOffer = offer
		refreshOffer()
	end))
	janitor:add(Remotes.getEvent("PawnOfferClosed").OnClientEvent:Connect(function(reason: string)
		currentOffer = nil
		refreshOffer()
		feedbackLabel.Text = "  " .. reason
	end))
	janitor:add(Remotes.getEvent("PawnFeedback").OnClientEvent:Connect(function(ok: boolean, message: string)
		feedbackLabel.Text = "  " .. message
		feedbackLabel.TextColor3 = ok and Color3.fromRGB(165, 255, 190) or Color3.fromRGB(255, 155, 150)
	end))
	janitor:add(Remotes.getEvent("PawnDaySummary").OnClientEvent:Connect(function(s: DaySummary)
		summaryTitle.Text = string.format("Resumo do Dia %d", s.day)
		summaryBody.Text = string.format(
			"Negócios fechados: %d\nClientes perdidos: %d\nGasto em compras: %s\nRecebido em vendas: %s\nMultas: %s\nAluguel pago: %s\n\nLucro líquido: %s\nMeta (%s): %s",
			s.dealsClosed, s.dealsLost, formatMoney(s.spentOnBuying), formatMoney(s.earnedFromSales),
			formatMoney(s.finesPaid), formatMoney(s.rentPaid), formatMoney(s.netProfit),
			formatMoney(s.goalAmount), s.goalMet and "ATINGIDA!" or "Não atingida"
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
