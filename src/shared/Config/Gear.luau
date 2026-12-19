--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)

type GearDefinition = FishingTypes.GearDefinition

local Gear: { [string]: GearDefinition } = {
	-- VARAS
	StarterRod = {
		id = "StarterRod",
		name = "Vara de Bambu",
		category = "Rod",
		price = 0,
		unlockedByDefault = true,
		rarityBonus = 1.0,
		biteSpeedMultiplier = 1.0,
		capacityBonus = 0,
		castRangeBonus = 0,
		description = "Vara simples para começar no Lago Calmo.",
	},

	CarbonRod = {
		id = "CarbonRod",
		name = "Vara de Carbono",
		category = "Rod",
		price = 320,
		unlockedByDefault = false,
		rarityBonus = 1.35,
		biteSpeedMultiplier = 1.3,
		capacityBonus = 5,
		castRangeBonus = 10,
		description = "Mais leve e rápida, aumenta chance de peixes raros.",
	},

	MythicRod = {
		id = "MythicRod",
		name = "Vara Oceânica",
		category = "Rod",
		price = 1500,
		unlockedByDefault = false,
		rarityBonus = 1.85,
		biteSpeedMultiplier = 1.65,
		capacityBonus = 10,
		castRangeBonus = 22,
		description = "Ideal para águas profundas e peixes lendários.",
	},

	-- ISCAS
	SimpleBait = {
		id = "SimpleBait",
		name = "Isca de Pão",
		category = "Bait",
		price = 0,
		unlockedByDefault = true,
		rarityBonus = 1.0,
		biteSpeedMultiplier = 1.0,
		capacityBonus = 0,
		castRangeBonus = 0,
		description = "Isca básica com fisgada moderada.",
	},

	WormBait = {
		id = "WormBait",
		name = "Isca de Minhoca",
		category = "Bait",
		price = 180,
		unlockedByDefault = false,
		rarityBonus = 1.25,
		biteSpeedMultiplier = 1.25,
		capacityBonus = 0,
		castRangeBonus = 0,
		description = "Atrai peixes incomuns e raros mais rápido.",
	},

	LureBait = {
		id = "LureBait",
		name = "Isca Luminosa",
		category = "Bait",
		price = 800,
		unlockedByDefault = false,
		rarityBonus = 1.65,
		biteSpeedMultiplier = 1.4,
		capacityBonus = 0,
		castRangeBonus = 0,
		description = "Brilho atrativo para peixes noturnos e lendários.",
	},

	-- BARCOS
	NoBoat = {
		id = "NoBoat",
		name = "Sem Barco",
		category = "Boat",
		price = 0,
		unlockedByDefault = true,
		rarityBonus = 1.0,
		biteSpeedMultiplier = 1.0,
		capacityBonus = 0,
		castRangeBonus = 0,
		description = "Pesca apenas da margem.",
	},

	WoodenBoat = {
		id = "WoodenBoat",
		name = "Barco de Madeira",
		category = "Boat",
		price = 650,
		unlockedByDefault = false,
		rarityBonus = 1.15,
		biteSpeedMultiplier = 1.0,
		capacityBonus = 10,
		castRangeBonus = 15,
		description = "Libera acesso ao Mar Aberto e amplia o inventário.",
	},

	SpeedBoat = {
		id = "SpeedBoat",
		name = "Lancha de Pesca",
		category = "Boat",
		price = 2600,
		unlockedByDefault = false,
		rarityBonus = 1.3,
		biteSpeedMultiplier = 1.15,
		capacityBonus = 25,
		castRangeBonus = 30,
		description = "Grande capacidade de armazenamento para expedições longas.",
	},
}

return table.freeze(Gear)
