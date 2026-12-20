--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type PersonalityDefinition = PawnShopTypes.PersonalityDefinition

local NegotiationMath = {}

-- Calcula o delta de tolerância quando o jogador faz uma contraproposta.
function NegotiationMath.computeToleranceDelta(
	offer: number,
	minAcceptPrice: number,
	personality: PersonalityDefinition
): (number, "offensive" | "low" | "fair" | "generous")
	local rules = NegotiationConfig.TOLERANCE
	local ratio = minAcceptPrice > 0 and (offer / minAcceptPrice) or 1

	if ratio < rules.OFFENSIVE_RATIO_THRESHOLD then
		return -math.floor(rules.OFFENSIVE_LOSS * personality.lowballSensitivity + 0.5), "offensive"
	elseif ratio < rules.LOW_RATIO_THRESHOLD then
		return -math.floor(rules.LOW_LOSS * personality.lowballSensitivity + 0.5), "low"
	elseif ratio < rules.FAIR_RATIO_THRESHOLD then
		return -math.floor(rules.SLIGHT_LOSS * personality.lowballSensitivity + 0.5), "fair"
	else
		return math.floor(rules.GENEROUS_GAIN + personality.generousRecovery * 0.5 + 0.5), "generous"
	end
end

-- Calcula a próxima contraproposta do NPC, aproximando-se do preço mínimo sem nunca cair abaixo dele.
function NegotiationMath.computeNpcCounter(
	currentAsk: number,
	minAcceptPrice: number,
	playerOffer: number
): number
	local rate = NegotiationConfig.NPC_CONCESSION_RATE_MIN
		+ math.random() * (NegotiationConfig.NPC_CONCESSION_RATE_MAX - NegotiationConfig.NPC_CONCESSION_RATE_MIN)
	local target = math.max(minAcceptPrice, playerOffer)
	local nextAsk = currentAsk - (currentAsk - target) * rate
	return math.max(minAcceptPrice, math.floor(nextAsk + 0.5))
end

-- Calcula o valor de revenda direta no mercado com variação configurável.
function NegotiationMath.computeMarketSalePrice(realValue: number, eventMultiplier: number?): number
	local minM = NegotiationConfig.MARKET_SALE_MIN_MULTIPLIER
	local maxM = NegotiationConfig.MARKET_SALE_MAX_MULTIPLIER
	local roll = minM + math.random() * (maxM - minM)
	local mult = eventMultiplier or 1.0
	return math.max(1, math.floor(realValue * roll * mult + 0.5))
end

-- Calcula o aluguel e a meta diária do dia atual.
function NegotiationMath.getDayEconomics(day: number): (number, number)
	local rent = NegotiationConfig.DAILY_RENT_BASE + math.max(0, day - 1) * NegotiationConfig.DAILY_RENT_PER_DAY
	local goal = NegotiationConfig.DAILY_GOAL_BASE + math.max(0, day - 1) * NegotiationConfig.DAILY_GOAL_PER_DAY
	return rent, goal
end

return NegotiationMath
