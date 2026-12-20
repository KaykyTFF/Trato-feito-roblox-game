--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type ItemDefinition = PawnShopTypes.ItemDefinition

local Items: { [string]: ItemDefinition } = {
	BrassCompass = {
		id = "BrassCompass",
		name = "Bússola de Latão",
		category = "Antiques",
		rarity = "Common",
		description = "Bússola náutica antiga com tampa gravada.",
		baseValue = 120,
		conditionRange = { min = 0.65, max = 1.2 },
		fakeChance = 0.1,
	},
	PocketWatch = {
		id = "PocketWatch",
		name = "Relógio de Bolso",
		category = "Antiques",
		rarity = "Uncommon",
		description = "Relógio mecânico suíço do início do século.",
		baseValue = 320,
		conditionRange = { min = 0.6, max = 1.25 },
		fakeChance = 0.18,
	},
	RetroConsole = {
		id = "RetroConsole",
		name = "Console Retrô",
		category = "Electronics",
		rarity = "Common",
		description = "Videogame clássico de cartucho em caixa simples.",
		baseValue = 180,
		conditionRange = { min = 0.55, max = 1.2 },
		fakeChance = 0.08,
	},
	VintageCamera = {
		id = "VintageCamera",
		name = "Câmera Analógica",
		category = "Electronics",
		rarity = "Uncommon",
		description = "Câmera de filme com lente manual de vidro.",
		baseValue = 360,
		conditionRange = { min = 0.6, max = 1.3 },
		fakeChance = 0.12,
	},
	SilverRing = {
		id = "SilverRing",
		name = "Anel de Prata",
		category = "Jewelry",
		rarity = "Common",
		description = "Anel trabalhado com pedra pequena.",
		baseValue = 220,
		conditionRange = { min = 0.7, max = 1.2 },
		fakeChance = 0.22,
	},
	GoldNecklace = {
		id = "GoldNecklace",
		name = "Colar de Ouro",
		category = "Jewelry",
		rarity = "Rare",
		description = "Corrente fina de ouro com pingente raro.",
		baseValue = 680,
		conditionRange = { min = 0.75, max = 1.3 },
		fakeChance = 0.28,
	},
	OilPainting = {
		id = "OilPainting",
		name = "Pintura a Óleo",
		category = "Art",
		rarity = "Rare",
		description = "Quadro assinado de paisagem costeira.",
		baseValue = 820,
		conditionRange = { min = 0.55, max = 1.35 },
		fakeChance = 0.3,
	},
	MarbleBust = {
		id = "MarbleBust",
		name = "Busto de Mármore",
		category = "Art",
		rarity = "Epic",
		description = "Escultura pesada atribuída a um atelier antigo.",
		baseValue = 1450,
		conditionRange = { min = 0.6, max = 1.35 },
		fakeChance = 0.26,
	},
	SignedCard = {
		id = "SignedCard",
		name = "Carta Autografada",
		category = "Collectibles",
		rarity = "Epic",
		description = "Carta rara de coleção protegida em acrílico.",
		baseValue = 1200,
		conditionRange = { min = 0.5, max = 1.4 },
		fakeChance = 0.34,
	},
	RoyalCrownReplica = {
		id = "RoyalCrownReplica",
		name = "Coroa Histórica",
		category = "Collectibles",
		rarity = "Legendary",
		description = "Peça de exposição cravejada de gemas raras.",
		baseValue = 2600,
		conditionRange = { min = 0.75, max = 1.35 },
		fakeChance = 0.32,
	},
}

return table.freeze(Items)
