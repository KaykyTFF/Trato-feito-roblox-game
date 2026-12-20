--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ShopUpgradeDefinition = PawnShopTypes.ShopUpgradeDefinition
type ItemCategory = PawnShopTypes.ItemCategory

local Progression = {
	BASE_STOCK_CAPACITY = 10,
	BASE_QUEUE_SIZE = 2,

	-- Reputação mínima para desbloquear cada categoria de item
	CATEGORY_REPUTATION = {
		Antiques = 0,
		Electronics = 0,
		Jewelry = 15,
		Art = 40,
		Collectibles = 75,
	} :: { [ItemCategory]: number },

	UPGRADES = {
		ShelfExpansion = {
			id = "ShelfExpansion",
			name = "Prateleiras Extras",
			cost = 400,
			requiredReputation = 15,
			stockCapacityBonus = 8,
			queueSizeBonus = 0,
			description = "+8 vagas no estoque da loja.",
		},
		DisplayWindow = {
			id = "DisplayWindow",
			name = "Vitrine Principal",
			cost = 950,
			requiredReputation = 40,
			stockCapacityBonus = 6,
			queueSizeBonus = 2,
			description = "+6 vagas no estoque e +2 clientes na fila.",
		},
		VaultRoom = {
			id = "VaultRoom",
			name = "Sala-Cofre VIP",
			cost = 2200,
			requiredReputation = 85,
			stockCapacityBonus = 16,
			queueSizeBonus = 2,
			description = "+16 vagas no estoque e +2 clientes na fila.",
		},
	} :: { [string]: ShopUpgradeDefinition },
}

return table.freeze(Progression)
