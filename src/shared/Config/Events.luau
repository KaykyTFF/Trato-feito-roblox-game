--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type EventDefinition = PawnShopTypes.EventDefinition

local Events: { [PawnShopTypes.EventId]: EventDefinition } = {
	CollectorOffer = {
		id = "CollectorOffer",
		name = "Colecionador",
		probability = 0.08,
		description = "Um colecionador paga acima do preço de mercado por esta peça!",
		valueMultiplier = 1.45,
	},
	StolenItemFine = {
		id = "StolenItemFine",
		name = "Item Roubado",
		probability = 0.05,
		description = "Polícia confisca item suspeito e aplica multa na revenda!",
		fineAmount = 150,
	},
	PerfectFake = {
		id = "PerfectFake",
		name = "Falsificação Perfeita",
		probability = 0.04,
		description = "Réplica quase idêntica ao original — até especialistas podem se enganar.",
	},
}

return table.freeze(Events)
