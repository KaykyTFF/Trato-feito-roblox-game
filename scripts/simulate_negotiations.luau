--!strict
-- Simulação de 1.000 negociações para auditar equilíbrio de tolerância e margem de lucro.
-- Pode ser executada diretamente via `execute_luau` no Studio ou com Lune/Luau CLI.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Config.Items)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local NegotiationMath = require(ReplicatedStorage.Shared.Features.PawnShop.NegotiationMath)
local Personalities = require(ReplicatedStorage.Shared.Config.Personalities)

local TOTAL_SIMULATIONS = 1000
local ITEM_LIST = {}
for _, def in pairs(Items) do
	table.insert(ITEM_LIST, def)
end
local PERSONALITY_IDS = { "Greedy", "Desperate", "Naive", "Clever", "Suspicious" }
local CONDITIONS = { "Damaged", "Worn", "Good", "Mint" }

local closed = 0
local walkedAway = 0
local outOfRounds = 0
local fakesBought = 0
local totalSpent = 0
local totalEarned = 0
local totalRoundsUsed = 0

for _ = 1, TOTAL_SIMULATIONS do
	local def = ITEM_LIST[math.random(1, #ITEM_LIST)]
	local condition = CONDITIONS[math.random(1, #CONDITIONS)]
	local condMult = math.clamp(
		(NegotiationConfig.CONDITION_MULTIPLIERS :: any)[condition] or 1.0,
		def.conditionRange.min,
		def.conditionRange.max
	)
	local isAuthentic = math.random() > def.fakeChance
	local realValue = math.floor(def.baseValue * condMult + 0.5)
	if not isAuthentic then
		realValue = math.max(5, math.floor(realValue * NegotiationConfig.FAKE_VALUE_MULTIPLIER + 0.5))
	end

	local p = Personalities[PERSONALITY_IDS[math.random(1, #PERSONALITY_IDS)]]
	local perceivedBase = realValue * p.valueKnowledge + def.baseValue * (1 - p.valueKnowledge)
	local askMarkup = p.askMarkupMin + math.random() * (p.askMarkupMax - p.askMarkupMin)
	local ask = math.max(10, math.floor(perceivedBase * askMarkup + 0.5))
	local minRatio = p.minAcceptRatioMin + math.random() * (p.minAcceptRatioMax - p.minAcceptRatioMin)
	local minAccept = math.max(5, math.floor(ask * minRatio + 0.5))

	local tolerance = p.initialTolerance
	local rounds = NegotiationConfig.MAX_ROUNDS
	local currentAsk = ask
	local dealPrice: number? = nil

	-- Estratégia de jogador médio: oferece ~72% do pedido atual, subindo a cada rodada
	for r = 1, rounds do
		local offer = math.floor(currentAsk * (0.7 + (r - 1) * 0.08))
		totalRoundsUsed += 1
		if offer >= currentAsk then
			dealPrice = currentAsk
			break
		end
		local delta = NegotiationMath.computeToleranceDelta(offer, minAccept, p)
		tolerance = math.clamp(tolerance + delta, 0, NegotiationConfig.MAX_TOLERANCE)
		if tolerance <= 0 then
			walkedAway += 1
			break
		end
		if offer >= minAccept then
			dealPrice = offer
			break
		end
		if r == rounds then
			outOfRounds += 1
			break
		end
		currentAsk = NegotiationMath.computeNpcCounter(currentAsk, minAccept, offer)
	end

	if dealPrice then
		closed += 1
		totalSpent += dealPrice
		local salePrice = NegotiationMath.computeMarketSalePrice(realValue, 1.0)
		totalEarned += salePrice
		if not isAuthentic then
			fakesBought += 1
		end
	end
end

local avgProfit = closed > 0 and ((totalEarned - totalSpent) / closed) or 0
local marginPct = totalSpent > 0 and (((totalEarned - totalSpent) / totalSpent) * 100) or 0

return {
	simulations = TOTAL_SIMULATIONS,
	dealsClosed = closed,
	closeRatePercent = math.floor((closed / TOTAL_SIMULATIONS) * 1000) / 10,
	walkedAway = walkedAway,
	outOfRounds = outOfRounds,
	fakesBought = fakesBought,
	totalSpent = totalSpent,
	totalEarned = totalEarned,
	netProfit = totalEarned - totalSpent,
	avgProfitPerDeal = math.floor(avgProfit * 10) / 10,
	profitMarginPercent = math.floor(marginPct * 10) / 10,
	avgRoundsPerNegotiation = math.floor((totalRoundsUsed / TOTAL_SIMULATIONS) * 100) / 100,
}
