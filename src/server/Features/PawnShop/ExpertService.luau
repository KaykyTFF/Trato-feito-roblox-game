--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Experts = require(ReplicatedStorage.Shared.Config.Experts)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnDataService = require(script.Parent.PawnDataService)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ExpertReport = PawnShopTypes.ExpertReport
type ServerGeneratedItem = PawnShopTypes.ServerGeneratedItem

local SCOPE = "ExpertService"

local ExpertService = {
	Name = "ExpertService",
}

-- Avalia um item no servidor. Retorna (report, toleranceCost) ou (nil, 0, erro).
function ExpertService.appraise(
	player: Player,
	expertId: string,
	item: ServerGeneratedItem
): (ExpertReport?, number, string?)
	local def = Experts[expertId]
	local data = PawnDataService.getData(player)
	if not def or not data then
		return nil, 0, "Especialista inválido."
	end
	if data.reputation < def.requiredReputation and not data.unlockedExperts[expertId] then
		return nil, 0, string.format("Requer reputação %d.", def.requiredReputation)
	end
	if not PawnDataService.spendMoney(player, def.cost) then
		return nil, 0, string.format("Dinheiro insuficiente ($%d).", def.cost)
	end

	-- Estimativa central com pequeno ruído baseado na margem de erro
	local noise = (math.random() * 2 - 1) * (def.errorMargin * 0.5)
	local center = item.realValue * (1 + noise)
	-- Falsificação perfeita engana especialistas comuns com mais frequência
	local detectChance = item.eventTag == "PerfectFake" and (def.fakeDetectChance * 0.45) or def.fakeDetectChance

	local verdict: "Authentic" | "Suspicious" | "Fake" | "Inconclusive" = "Inconclusive"
	local notes = "Análise inconclusiva. Negocie com cautela."

	if item.isAuthentic then
		if math.random() <= detectChance then
			verdict = "Authentic"
			notes = "Acabamento e marcações confirmam autenticidade."
		else
			verdict = "Suspicious"
			notes = "Há pequenos sinais de desgaste; difícil cravar."
		end
	else
		if math.random() <= detectChance then
			verdict = "Fake"
			notes = "Inconsistências indicam fortemente uma falsificação!"
		else
			verdict = "Authentic"
			notes = "Parece genuíno à primeira vista..."
			-- Quando erra uma falsificação, estima perto do valor "aparente"
			center = item.realValue * 3.8
		end
	end

	local low = math.max(1, math.floor(center * (1 - def.errorMargin) + 0.5))
	local high = math.max(low + 1, math.floor(center * (1 + def.errorMargin) + 0.5))

	local report: ExpertReport = {
		expertId = def.id,
		expertName = def.name,
		estimatedLow = low,
		estimatedHigh = high,
		verdict = verdict,
		notes = notes,
	}

	return report, def.toleranceCost, nil
end

function ExpertService.Init()
end

function ExpertService.Start()
	Logger.info(SCOPE, "ExpertService iniciado.")
end

return ExpertService
