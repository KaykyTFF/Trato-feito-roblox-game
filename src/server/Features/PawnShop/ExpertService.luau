--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ExpertsConfig = require(ReplicatedStorage.Shared.Config.Experts)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnDataService = require(script.Parent.PawnDataService)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ExpertReport = PawnShopTypes.ExpertReport
type ItemRarity = PawnShopTypes.ItemRarity
type ServerGeneratedItem = PawnShopTypes.ServerGeneratedItem

local SCOPE = "ExpertService"

local ExpertService = {
	Name = "ExpertService",
}

local function roundDownToStep(value: number, step: number): number
	return math.floor(value / step) * step
end

local function roundUpToStep(value: number, step: number): number
	return math.ceil(value / step) * step
end

-- Calcula o delta de paciência e chance de fuga da personalidade ao acionar o especialista.
function ExpertService.getPersonalityReaction(expertId: string, personalityId: string?): (number, number)
	local def = ExpertsConfig.EXPERTS[expertId]
	local defaultLoss = def and -def.patienceCost or -8
	if not personalityId then
		return defaultLoss, 0
	end
	local reaction = ExpertsConfig.EXPERT_REACTIONS[personalityId]
	if not reaction then
		return defaultLoss, 0
	end
	return reaction.patienceDelta, reaction.fleeChance
end

-- Avalia um item no servidor conforme v0.6 Seção 4.4.
-- Retorna (report, patienceDelta, fled, erro).
function ExpertService.appraise(
	player: Player,
	expertId: string,
	item: ServerGeneratedItem,
	itemRarity: ItemRarity?,
	personalityId: string?
): (ExpertReport?, number, boolean, string?)
	local def = ExpertsConfig.EXPERTS[expertId]
	local data = PawnDataService.getData(player)
	if not def or not data then
		return nil, 0, false, "Especialista inválido."
	end
	if not def.enabledInMvp and not data.unlockedExperts[expertId] then
		return nil, 0, false, "Especialista não desbloqueado."
	end
	if not PawnDataService.spendMoney(player, def.cost) then
		return nil, 0, false, string.format("Dinheiro insuficiente ($%d).", def.cost)
	end

	local patienceDelta, fleeChance = ExpertService.getPersonalityReaction(expertId, personalityId)
	if fleeChance > 0 and math.random() <= fleeChance then
		return nil, patienceDelta, true, nil
	end

	local zoneId = data.currentZoneId or "Suburb"
	local accuracy = def.authenticityAccuracyByZone[zoneId] or def.authenticityAccuracyByZone.Suburb or 0.75
	if itemRarity == "Epic" or itemRarity == "Legendary" then
		accuracy -= def.highRarityPenalty
	end
	if item.eventTag == "PerfectFake" then
		accuracy *= ExpertsConfig.PERFECT_FAKE_ACCURACY_FACTOR
	end
	accuracy = math.max(ExpertsConfig.MIN_ACCURACY, accuracy)

	local errorPct = def.baseErrorMargin
	local bias = (math.random() * 2 - 1) * (errorPct * 0.5)
	local referenceValue = item.realValue

	local verdict: "Authentic" | "SuspectFake" | "Suspicious" | "Fake" | "Inconclusive" = "Inconclusive"
	local notes = "Análise inconclusiva. Negocie com cautela."

	if item.isAuthentic then
		if math.random() <= accuracy then
			verdict = "Authentic"
			notes = "Acabamento e marcações confirmam autenticidade."
		else
			verdict = "Suspicious"
			notes = "Há pequenos sinais de desgaste; difícil cravar."
		end
	else
		if math.random() <= accuracy then
			verdict = "SuspectFake"
			notes = "Inconsistências indicam fortemente uma falsificação!"
		else
			verdict = "Authentic"
			notes = "Parece genuíno à primeira vista..."
			-- Se errar a falsificação, estima usando o valor aparente de um item original
			referenceValue = item.realValue * ExpertsConfig.FAKE_APPARENT_VALUE_MULTIPLIER
		end
	end

	local estCenter = referenceValue * (1 + bias)
	local step = ExpertsConfig.ROUND_STEP
	local minEstimate = math.max(step, roundDownToStep(estCenter * (1 - errorPct), step))
	local maxEstimate = math.max(minEstimate + step, roundUpToStep(estCenter * (1 + errorPct), step))

	local report: ExpertReport = {
		expertId = def.id,
		expertName = def.displayName,
		estimatedLow = minEstimate,
		estimatedHigh = maxEstimate,
		verdict = verdict,
		notes = notes,
	}

	return report, patienceDelta, false, nil
end

function ExpertService.Init()
end

function ExpertService.Start()
	Logger.info(SCOPE, "ExpertService iniciado (contrato v0.6 Seção 4.4).")
end

return ExpertService
