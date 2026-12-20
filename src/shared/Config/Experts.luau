--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ExpertDefinition = PawnShopTypes.ExpertDefinition
type ExpertReaction = PawnShopTypes.ExpertReaction

-- Contrato v0.6 (Seção 4.4): margem base, precisão por zona e penalidade em Épico/Lendário.
local Experts: { [string]: ExpertDefinition } = {
	apprentice = {
		id = "apprentice",
		displayName = "Aprendiz",
		cost = 25,
		analyzeSeconds = 4,
		baseErrorMargin = 0.30,
		authenticityAccuracyByZone = {
			Suburb = 0.75,
			Downtown = 0.55,
			NobleDistrict = 0.30,
		},
		highRarityPenalty = 0.10,
		unlockCost = 0,
		enabledInMvp = true,
		patienceCost = 8,
		description = "Barato e disponível no MVP, mas com margem ampla.",
	},
	junior = {
		id = "junior",
		displayName = "Avaliador Júnior",
		cost = 75,
		analyzeSeconds = 5,
		baseErrorMargin = 0.18,
		authenticityAccuracyByZone = {
			Suburb = 0.90,
			Downtown = 0.75,
			NobleDistrict = 0.50,
		},
		highRarityPenalty = 0.08,
		unlockCost = 250,
		enabledInMvp = false,
		patienceCost = 10,
		description = "Boa precisão para o Centro e itens incomuns.",
	},
	senior = {
		id = "senior",
		displayName = "Perito Pleno",
		cost = 200,
		analyzeSeconds = 6,
		baseErrorMargin = 0.10,
		authenticityAccuracyByZone = {
			Suburb = 0.97,
			Downtown = 0.88,
			NobleDistrict = 0.70,
		},
		highRarityPenalty = 0.05,
		unlockCost = 800,
		enabledInMvp = false,
		patienceCost = 12,
		description = "Estimativa firme e alta detecção de falsificações.",
	},
	master = {
		id = "master",
		displayName = "Mestre Restaurador",
		cost = 500,
		analyzeSeconds = 7,
		baseErrorMargin = 0.04,
		authenticityAccuracyByZone = {
			Suburb = 0.99,
			Downtown = 0.95,
			NobleDistrict = 0.88,
		},
		highRarityPenalty = 0.02,
		unlockCost = 2000,
		enabledInMvp = false,
		patienceCost = 14,
		description = "Especialista de elite para itens raros e Distrito Nobre.",
	},
}

-- Reações de paciência por personalidade ao chamar um especialista (v0.6 Seção 4.8).
local EXPERT_REACTIONS: { [string]: ExpertReaction } = {
	Naive = { patienceDelta = 5, fleeChance = 0 },
	Collector = { patienceDelta = 5, fleeChance = 0 },
	Desperate = { patienceDelta = -20, fleeChance = 0 },
	Suspicious = { patienceDelta = -25, fleeChance = 0 },
	Hasty = { patienceDelta = -30, fleeChance = 0 },
	ConArtist = { patienceDelta = -10, fleeChance = 0.60 },
	Thief = { patienceDelta = -10, fleeChance = 0.80 },
}

return table.freeze({
	EXPERTS = table.freeze(Experts),
	EXPERT_REACTIONS = table.freeze(EXPERT_REACTIONS),
	ROUND_STEP = 5,
	FAKE_APPARENT_VALUE_MULTIPLIER = 10, -- fallback se o item falso enganar o especialista
	MIN_ACCURACY = 0.05,
	PERFECT_FAKE_ACCURACY_FACTOR = 0.45,
})
