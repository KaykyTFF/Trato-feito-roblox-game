--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ExpertDefinition = PawnShopTypes.ExpertDefinition

local Experts: { [string]: ExpertDefinition } = {
	Intern = {
		id = "Intern",
		name = "Estagiário",
		cost = 35,
		errorMargin = 0.22,
		fakeDetectChance = 0.58,
		toleranceCost = 10,
		requiredReputation = 0,
		description = "Barato e rápido, mas pode errar a margem.",
	},
	Appraiser = {
		id = "Appraiser",
		name = "Avaliador Sênior",
		cost = 95,
		errorMargin = 0.11,
		fakeDetectChance = 0.84,
		toleranceCost = 16,
		requiredReputation = 25,
		description = "Estimativa precisa e ótima detecção de falsificações.",
	},
	Master = {
		id = "Master",
		name = "Curador Mestre",
		cost = 210,
		errorMargin = 0.04,
		fakeDetectChance = 0.97,
		toleranceCost = 22,
		requiredReputation = 80,
		description = "Quase infalível, mas exige paciência do cliente.",
	},
}

return table.freeze(Experts)
