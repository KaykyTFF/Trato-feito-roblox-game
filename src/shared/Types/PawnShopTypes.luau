--!strict

export type ItemCategory = "Antiques" | "Electronics" | "Jewelry" | "Art" | "Collectibles"

export type ItemRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type ItemCondition = "Damaged" | "Worn" | "Good" | "Mint"

export type PersonalityId = "Greedy" | "Desperate" | "Naive" | "Clever" | "Suspicious"

export type EventId = "CollectorOffer" | "StolenItemFine" | "PerfectFake"

export type ItemDefinition = {
	id: string,
	name: string,
	category: ItemCategory,
	rarity: ItemRarity,
	description: string,
	baseValue: number,
	conditionRange: { min: number, max: number },
	fakeChance: number,
}

-- Gerado e mantido SOMENTE no servidor. realValue e isAuthentic NUNCA vão ao cliente.
export type ServerGeneratedItem = {
	uid: string,
	itemId: string,
	condition: ItemCondition,
	conditionMultiplier: number,
	isAuthentic: boolean,
	realValue: number,
	eventTag: EventId?,
}

export type OfferHistoryEntry = {
	speaker: "Player" | "Npc",
	amount: number,
}

export type NegotiationState = "Negotiating" | "NPCResponding" | "ExpertAnalyzing" | "Paused"

-- Visão pública segura enviada ao cliente durante a negociação.
export type PublicOfferView = {
	negotiationId: string,
	itemId: string,
	itemName: string,
	category: ItemCategory,
	rarity: ItemRarity,
	description: string,
	condition: ItemCondition,
	npcName: string,
	personalityId: PersonalityId,
	personalityName: string,
	dialogue: string,
	askingPrice: number,
	lastNpcCounter: number?,
	tolerance: number,
	maxTolerance: number,
	roundsRemaining: number,
	maxRounds: number,
	expertUsed: boolean,
	expertReport: ExpertReport?,
	negotiationState: NegotiationState?,
	isFinalWarning: boolean?,
	queueCount: number?,
	offerHistory: { OfferHistoryEntry }?,
}

export type PersonalityDefinition = {
	id: PersonalityId,
	name: string,
	askMarkupMin: number,
	askMarkupMax: number,
	minAcceptRatioMin: number,
	minAcceptRatioMax: number,
	valueKnowledge: number, -- 0 = chuta mal, 1 = conhece valor real muito bem
	initialTolerance: number,
	lowballSensitivity: number, -- multiplicador da perda de tolerância em ofertas baixas
	generousRecovery: number, -- ganho de tolerância em ofertas justas/generosas
	dialogues: {
		greeting: { string },
		counter: { string },
		lowball: { string },
		accept: { string },
		walkAway: { string },
		reject: { string },
	},
}

export type ExpertDefinition = {
	id: string,
	displayName: string,
	cost: number,
	analyzeSeconds: number,
	baseErrorMargin: number, -- ex.: 0.30 = +-30%
	authenticityAccuracyByZone: { [string]: number },
	highRarityPenalty: number, -- aplicado a Epic e Legendary
	unlockCost: number, -- 0 se disponivel desde o inicio
	enabledInMvp: boolean,
	patienceCost: number, -- perda padrao quando personalidade nao define reacao
	description: string,
}

export type ExpertReaction = {
	patienceDelta: number, -- negativo = perde paciencia; positivo = recupera
	fleeChance: number, -- 0..1 chance do NPC fugir ao chamar especialista
}

export type ExpertReport = {
	expertId: string,
	expertName: string,
	estimatedLow: number,
	estimatedHigh: number,
	verdict: "Authentic" | "SuspectFake" | "Suspicious" | "Fake" | "Inconclusive",
	notes: string,
}

export type ShopUpgradeDefinition = {
	id: string,
	name: string,
	cost: number,
	requiredReputation: number,
	stockCapacityBonus: number,
	queueSizeBonus: number,
	description: string,
}

export type EventDefinition = {
	id: EventId,
	name: string,
	probability: number,
	description: string,
	valueMultiplier: number?,
	fineAmount: number?,
}

export type OwnedStockItem = {
	uid: string,
	itemId: string,
	condition: ItemCondition,
	paidPrice: number,
	-- Mantidos no servidor; cliente recebe apenas cópia sanitizada se necessário
	realValue: number,
	isAuthentic: boolean,
	eventTag: EventId?,
	boughtOnDay: number,
}

export type PublicStockItem = {
	uid: string,
	itemId: string,
	itemName: string,
	category: ItemCategory,
	rarity: ItemRarity,
	condition: ItemCondition,
	paidPrice: number,
	boughtOnDay: number,
}

export type DaySummary = {
	day: number,
	dealsClosed: number,
	dealsLost: number,
	spentOnBuying: number,
	earnedFromSales: number,
	finesPaid: number,
	rentPaid: number,
	netProfit: number,
	goalAmount: number,
	goalMet: boolean,
}

export type PawnSaveData = {
	schemaVersion: number,
	money: number,
	reputation: number,
	day: number,
	activeDays: number,
	rentCycleDay: number,
	currentZoneId: string,
	stock: { OwnedStockItem },
	unlockedExperts: { [string]: boolean },
	unlockedUpgrades: { [string]: boolean },
	totalDealsClosed: number,
	totalProfit: number,
}

return {}
