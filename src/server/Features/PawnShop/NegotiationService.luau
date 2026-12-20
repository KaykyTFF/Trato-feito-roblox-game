--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayCycleService = require(script.Parent.DayCycleService)
local ExpertService = require(script.Parent.ExpertService)
local ItemGeneratorService = require(script.Parent.ItemGeneratorService)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local NegotiationMath = require(ReplicatedStorage.Shared.Features.PawnShop.NegotiationMath)
local NpcQueueService = require(script.Parent.NpcQueueService)
local PawnDataService = require(script.Parent.PawnDataService)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Personalities = require(ReplicatedStorage.Shared.Config.Personalities)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local StockService = require(script.Parent.StockService)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

type PersonalityId = PawnShopTypes.PersonalityId
type PersonalityDefinition = PawnShopTypes.PersonalityDefinition
type PublicOfferView = PawnShopTypes.PublicOfferView
type ServerGeneratedItem = PawnShopTypes.ServerGeneratedItem
type ExpertReport = PawnShopTypes.ExpertReport

type OfferHistoryEntry = PawnShopTypes.OfferHistoryEntry
type NegotiationState = PawnShopTypes.NegotiationState

type ActiveNegotiation = {
	negotiationId: string,
	item: ServerGeneratedItem,
	npcName: string,
	personality: PersonalityDefinition,
	askingPrice: number,
	minAcceptPrice: number, -- OCULTO no servidor!
	lastNpcCounter: number?,
	tolerance: number,
	maxTolerance: number,
	roundsRemaining: number,
	expertUsed: boolean,
	expertReport: ExpertReport?,
	hasArrived: boolean,
	awaySeconds: number,
	lastDialogue: string,
	negotiationState: NegotiationState,
	offerHistory: { OfferHistoryEntry },
}

local SCOPE = "NegotiationService"
local PERSONALITY_IDS: { PersonalityId } = { "Greedy", "Desperate", "Naive", "Clever", "Suspicious" }

local NegotiationService = {
	Name = "NegotiationService",
}

local janitor = Janitor.new()
local activeByUserId: { [number]: ActiveNegotiation } = {}
local offerEvent: RemoteEvent? = nil
local closeEvent: RemoteEvent? = nil
local feedbackEvent: RemoteEvent? = nil

local function pickLine(lines: { string }): string
	return lines[math.random(1, #lines)]
end

-- Gera uma fala curta de chegada combinando o item e a personalidade (sem vazar valor real/autenticidade).
local function buildGreetingBubble(itemName: string, personalityId: PersonalityId): string
	local templates: { [PersonalityId]: { string } } = {
		Greedy = {
			string.format("Trouxe um(a) %s! Isso vale uma fortuna!", itemName),
			string.format("Esse(a) %s é coisa fina. Não aceito migalhas.", itemName),
			string.format("Olha só esse(a) %s — quero um preço bem alto!", itemName),
		},
		Desperate = {
			string.format("Preciso vender esse(a) %s rápido... me ajuda?", itemName),
			string.format("Tô apertado! Leva esse(a) %s hoje, por favor.", itemName),
			string.format("Aceito conversar bem sobre esse(a) %s!", itemName),
		},
		Naive = {
			string.format("Achei esse(a) %s em casa, quer dar uma olhada?", itemName),
			string.format("Não entendo muito desse(a) %s, quanto paga?", itemName),
			string.format("Será que esse(a) %s interessa pra sua loja?", itemName),
		},
		Clever = {
			string.format("Pesquisei bem sobre esse(a) %s antes de vir.", itemName),
			string.format("Trouxe um(a) %s. Conheço o mercado, vamos negociar.", itemName),
			string.format("Peça boa: %s. Faz uma oferta justa.", itemName),
		},
		Suspicious = {
			string.format("Trouxe um(a) %s, mas nada de truques comigo.", itemName),
			string.format("Fala sério sobre esse(a) %s que eu não tenho paciência.", itemName),
			string.format("Vou mostrar esse(a) %s, mas fica esperto com a oferta.", itemName),
		},
	}
	local list = templates[personalityId]
	if list and #list > 0 then
		return pickLine(list)
	end
	return string.format("Oi! Quero negociar este(a) %s.", itemName)
end

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

-- Converte o estado interno em PublicOfferView (NUNCA inclui realValue, isAuthentic ou minAcceptPrice!).
local function toPublicView(player: Player, neg: ActiveNegotiation, dialogue: string): PublicOfferView
	local def = Items[neg.item.itemId]
	return {
		negotiationId = neg.negotiationId,
		itemId = neg.item.itemId,
		itemName = def and def.name or neg.item.itemId,
		category = def and def.category or "Antiques",
		rarity = def and def.rarity or "Common",
		description = def and def.description or "",
		condition = neg.item.condition,
		npcName = neg.npcName,
		personalityId = neg.personality.id,
		personalityName = neg.personality.name,
		dialogue = dialogue,
		askingPrice = neg.askingPrice,
		lastNpcCounter = neg.lastNpcCounter,
		tolerance = neg.tolerance,
		maxTolerance = neg.maxTolerance,
		roundsRemaining = neg.roundsRemaining,
		maxRounds = NegotiationConfig.MAX_ROUNDS,
		expertUsed = neg.expertUsed,
		expertReport = neg.expertReport,
		negotiationState = neg.negotiationState,
		isFinalWarning = neg.tolerance <= math.max(20, neg.maxTolerance * 0.2),
		queueCount = NpcQueueService.getQueueCount(player),
		offerHistory = table.clone(neg.offerHistory),
	}
end

local function pushOffer(player: Player, neg: ActiveNegotiation, dialogue: string)
	neg.lastDialogue = dialogue
	NpcQueueService.showSpeechBubble(player, dialogue, 6.5)
	if offerEvent then
		offerEvent:FireClient(player, toPublicView(player, neg, dialogue))
	end
end

local function closeNegotiation(player: Player, reason: string)
	activeByUserId[player.UserId] = nil
	NpcQueueService.dismissNpcForPlayer(player)
	if closeEvent then
		closeEvent:FireClient(player, reason)
	end
end

function NegotiationService.startNextCustomer(player: Player)
	if activeByUserId[player.UserId] then
		sendFeedback(player, false, "Finalize a negociação atual primeiro.")
		return
	end
	local data = PawnDataService.getData(player)
	if not data then
		return
	end

	local item = ItemGeneratorService.generateForReputation(data.reputation)
	local pId = PERSONALITY_IDS[math.random(1, #PERSONALITY_IDS)]
	local personality = Personalities[pId]
	local def = Items[item.itemId]

	-- NPCs com pouco conhecimento estimam em torno do valor base aparente em vez do valor real
	local perceivedBase = item.realValue * personality.valueKnowledge + def.baseValue * (1 - personality.valueKnowledge)
	local markup = personality.askMarkupMin + math.random() * (personality.askMarkupMax - personality.askMarkupMin)
	local askingPrice = math.max(10, math.floor(perceivedBase * markup + 0.5))

	local minRatio = personality.minAcceptRatioMin
		+ math.random() * (personality.minAcceptRatioMax - personality.minAcceptRatioMin)
	local minAcceptPrice = math.max(5, math.floor(askingPrice * minRatio + 0.5))

	local negId = HttpService:GenerateGUID(false)
	local neg: ActiveNegotiation = {
		negotiationId = negId,
		item = item,
		npcName = "",
		personality = personality,
		askingPrice = askingPrice,
		minAcceptPrice = minAcceptPrice,
		lastNpcCounter = nil,
		tolerance = personality.initialTolerance,
		maxTolerance = NegotiationConfig.MAX_TOLERANCE,
		roundsRemaining = NegotiationConfig.MAX_ROUNDS,
		expertUsed = false,
		expertReport = nil,
		hasArrived = false,
		awaySeconds = 0,
		lastDialogue = pickLine(personality.dialogues.greeting),
		negotiationState = "Negotiating",
		offerHistory = { { speaker = "Npc", amount = askingPrice } },
	}

	activeByUserId[player.UserId] = neg
	-- Só mostra o cartão de proposta e inicia perda de paciência quando o NPC chegar bem na frente do balcão!
	local greetingBubble = buildGreetingBubble(def and def.name or item.itemId, pId)
	local npcName = NpcQueueService.spawnNpcForPlayer(player, function()
		if activeByUserId[player.UserId] == neg then
			neg.hasArrived = true
			NpcQueueService.showSpeechBubble(player, greetingBubble, 7.5)
			pushOffer(player, neg, greetingBubble)
		end
	end)
	neg.npcName = npcName
end

local function handleAccept(player: Player)
	local neg = activeByUserId[player.UserId]
	if not neg then
		return
	end
	local finalPrice = neg.lastNpcCounter or neg.askingPrice
	if not PawnDataService.spendMoney(player, finalPrice) then
		sendFeedback(player, false, string.format("Dinheiro insuficiente ($%d).", finalPrice))
		return
	end
	local ok, err = StockService.addPurchasedItem(player, neg.item, finalPrice)
	if not ok then
		PawnDataService.addMoney(player, finalPrice)
		sendFeedback(player, false, err or "Não foi possível guardar no estoque.")
		return
	end

	local data = PawnDataService.getData(player)
	if data then
		data.totalDealsClosed += 1
	end
	PawnDataService.adjustReputation(player, NegotiationConfig.REP_GAIN_FAIR_DEAL)
	DayCycleService.recordDealClosed(player, finalPrice)
	local msg = pickLine(neg.personality.dialogues.accept)
	closeNegotiation(player, msg)
	sendFeedback(player, true, string.format("Comprou por $%d! Item enviado ao estoque.", finalPrice))
end

local function handleReject(player: Player)
	local neg = activeByUserId[player.UserId]
	if not neg then
		return
	end
	DayCycleService.recordDealLost(player)
	closeNegotiation(player, pickLine(neg.personality.dialogues.reject))
	sendFeedback(player, true, "Oferta recusada.")
end

local function handleCounter(player: Player, offerAmount: unknown)
	local neg = activeByUserId[player.UserId]
	if not neg then
		return
	end
	local maxAllowed = (neg.lastNpcCounter or neg.askingPrice) * 2
	if not Validation.isValidNumber(offerAmount, 1, math.max(1000, maxAllowed)) then
		sendFeedback(player, false, "Valor de contraproposta inválido.")
		return
	end

	local offer = math.floor(offerAmount :: number)
	local currentAsk = neg.lastNpcCounter or neg.askingPrice
	table.insert(neg.offerHistory, { speaker = "Player", amount = offer })

	-- Se o jogador oferece >= pedido atual, fecha na hora
	if offer >= currentAsk then
		neg.lastNpcCounter = currentAsk
		handleAccept(player)
		return
	end

	-- Calcula reação de tolerância
	local delta, tone = NegotiationMath.computeToleranceDelta(offer, neg.minAcceptPrice, neg.personality)
	neg.tolerance = math.clamp(neg.tolerance + delta, 0, neg.maxTolerance)
	neg.roundsRemaining -= 1

	if neg.tolerance <= 0 then
		PawnDataService.adjustReputation(player, -NegotiationConfig.REP_LOSS_WALK_AWAY)
		DayCycleService.recordDealLost(player)
		closeNegotiation(player, pickLine(neg.personality.dialogues.walkAway))
		sendFeedback(player, false, "O cliente perdeu a paciência e foi embora!")
		return
	end

	-- Se ofereceu >= mínimo oculto, chance alta de aceitar direto
	if offer >= neg.minAcceptPrice then
		neg.lastNpcCounter = offer
		handleAccept(player)
		return
	end

	if neg.roundsRemaining <= 0 then
		DayCycleService.recordDealLost(player)
		closeNegotiation(player, pickLine(neg.personality.dialogues.walkAway))
		sendFeedback(player, false, "Acabaram as rodadas! O cliente desistiu.")
		return
	end

	local nextCounter = NegotiationMath.computeNpcCounter(currentAsk, neg.minAcceptPrice, offer)
	neg.lastNpcCounter = nextCounter
	table.insert(neg.offerHistory, { speaker = "Npc", amount = nextCounter })
	local line = tone == "offensive" and pickLine(neg.personality.dialogues.lowball)
		or pickLine(neg.personality.dialogues.counter)
	pushOffer(player, neg, line)
end

local function handleExpert(player: Player, expertId: unknown)
	local neg = activeByUserId[player.UserId]
	if not neg then
		return
	end
	if not isPlayerInNegotiationZone(player) then
		sendFeedback(player, false, "Volte para trás do balcão para chamar um especialista.")
		return
	end
	if neg.expertUsed then
		sendFeedback(player, false, "Você já chamou um especialista nesta negociação.")
		return
	end
	if not Validation.isValidString(expertId, 32) then
		return
	end

	local itemDef = Items[neg.item.itemId]
	local report, patienceDelta, fled, err = ExpertService.appraise(
		player,
		expertId :: string,
		neg.item,
		itemDef and itemDef.rarity,
		neg.personality.id
	)
	if fled then
		PawnDataService.adjustReputation(player, -NegotiationConfig.REP_LOSS_WALK_AWAY)
		DayCycleService.recordDealLost(player)
		closeNegotiation(player, pickLine(neg.personality.dialogues.walkAway))
		sendFeedback(player, false, "O cliente se assustou com o especialista e fugiu!")
		return
	end
	if not report then
		sendFeedback(player, false, err or "Não foi possível chamar o especialista.")
		return
	end

	neg.expertUsed = true
	neg.expertReport = report
	neg.tolerance = math.clamp(neg.tolerance + patienceDelta, 0, neg.maxTolerance)

	if neg.tolerance <= 0 then
		PawnDataService.adjustReputation(player, -NegotiationConfig.REP_LOSS_WALK_AWAY)
		DayCycleService.recordDealLost(player)
		closeNegotiation(player, pickLine(neg.personality.dialogues.walkAway))
		sendFeedback(player, false, "Enquanto o especialista analisava, o cliente foi embora!")
		return
	end

	pushOffer(player, neg, string.format("Avaliação de %s concluída!", report.expertName))
	sendFeedback(player, true, string.format("%s: $%d–$%d (%s)", report.expertName, report.estimatedLow, report.estimatedHigh, report.verdict))
end

function NegotiationService.Init()
	offerEvent = Remotes.getEvent("PawnOfferUpdated")
	closeEvent = Remotes.getEvent("PawnOfferClosed")
	feedbackEvent = Remotes.getEvent("PawnFeedback")

	local nextEvent = Remotes.getEvent("PawnNextCustomer")
	local acceptEvent = Remotes.getEvent("PawnAcceptOffer")
	local rejectEvent = Remotes.getEvent("PawnRejectOffer")
	local counterEvent = Remotes.getEvent("PawnCounterOffer")
	local expertEvent = Remotes.getEvent("PawnCallExpert")

	StockService.setSaleCallback(function(player, earned, fine)
		DayCycleService.recordSale(player, earned, fine)
	end)

	NpcQueueService.setNegotiationHooks(
		function(player: Player): boolean
			return activeByUserId[player.UserId] ~= nil
		end,
		function(player: Player)
			NegotiationService.startNextCustomer(player)
		end
	)

	janitor:add(nextEvent.OnServerEvent:Connect(function(player)
		if not Validation.checkRateLimit(player, "PawnNext", 4, 1) then return end
		NegotiationService.startNextCustomer(player)
	end))
	janitor:add(acceptEvent.OnServerEvent:Connect(function(player)
		if not Validation.checkRateLimit(player, "PawnAccept", 4, 1) then return end
		handleAccept(player)
	end))
	janitor:add(rejectEvent.OnServerEvent:Connect(function(player)
		if not Validation.checkRateLimit(player, "PawnReject", 4, 1) then return end
		handleReject(player)
	end))
	janitor:add(counterEvent.OnServerEvent:Connect(function(player, amount)
		if not Validation.checkRateLimit(player, "PawnCounter", 6, 1) then return end
		handleCounter(player, amount)
	end))
	janitor:add(expertEvent.OnServerEvent:Connect(function(player, expertId)
		if not Validation.checkRateLimit(player, "PawnExpert", 3, 1) then return end
		handleExpert(player, expertId)
	end))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		activeByUserId[player.UserId] = nil
	end))
end

local function isPlayerInNegotiationZone(player: Player): boolean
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

function NegotiationService.Start()
	-- Decaimento contínuo da paciência SOMENTE quando o jogador estiver FORA da zona do balcão.
	task.spawn(function()
		local interval = NegotiationConfig.PATIENCE_UPDATE_INTERVAL_SECONDS
		local decayPerTick = NegotiationConfig.PATIENCE_DECAY_PER_SECOND * interval
		while true do
			task.wait(interval)
			for userId, neg in pairs(activeByUserId) do
				if neg.hasArrived then
					local player = Players:GetPlayerByUserId(userId)
					if player then
						if isPlayerInNegotiationZone(player) then
							-- Dentro do balcão: reseta a carência e não desce a paciência.
							neg.awaySeconds = 0
						else
							neg.awaySeconds += interval
							-- Só começa a baixar a paciência após acabar o tempo de carência (ex.: 30s).
							if neg.awaySeconds > NegotiationConfig.PATIENCE_GRACE_PERIOD_SECONDS then
								neg.tolerance = math.max(0, neg.tolerance - decayPerTick)
								if neg.tolerance <= 0 then
									PawnDataService.adjustReputation(player, -NegotiationConfig.REP_LOSS_WALK_AWAY)
									DayCycleService.recordDealLost(player)
									closeNegotiation(player, pickLine(neg.personality.dialogues.walkAway))
									sendFeedback(player, false, string.format("%s cansou de esperar e foi embora!", neg.npcName))
								else
									pushOffer(player, neg, neg.lastDialogue)
								end
							end
						end
					else
						activeByUserId[userId] = nil
					end
				end
			end
		end
	end)

	Logger.info(SCOPE, "NegotiationService iniciado (paciência só cai fora da zona do balcão).")
end

return NegotiationService
