--!strict

export type FishRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"

export type FishVariant = "Normal" | "Giant" | "Shiny"

export type TimeOfDay = "Any" | "Day" | "Night"

export type WeatherId = "Sunny" | "Rain" | "Fog"

export type GearCategory = "Rod" | "Bait" | "Boat"

export type ZoneId = "Lake" | "River" | "Sea"

export type FishDefinition = {
	id: string,
	name: string,
	rarity: FishRarity,
	minLengthCm: number,
	maxLengthCm: number,
	minWeightKg: number,
	maxWeightKg: number,
	baseValue: number,
	zones: { ZoneId },
	allowedTime: TimeOfDay,
	allowedWeathers: { WeatherId },
	drawWeight: number,
	minigameDifficulty: number, -- 1 (fácil) a 5 (muito difícil)
	color: Color3,
}

export type CaughtFish = {
	uid: string,
	fishId: string,
	lengthCm: number,
	weightKg: number,
	variant: FishVariant,
	value: number,
	caughtAt: number,
}

export type ZoneFishEntry = {
	fishId: string,
	weight: number,
}

export type ZoneRequirement = {
	costMoney: number,
	minLevel: number,
	requiredGearId: string?,
}

export type ZoneDefinition = {
	id: ZoneId,
	name: string,
	description: string,
	unlockedByDefault: boolean,
	requirement: ZoneRequirement,
	center: Vector3,
	radius: number,
	waterColor: Color3,
	fishTable: { ZoneFishEntry },
}

export type GearDefinition = {
	id: string,
	name: string,
	category: GearCategory,
	price: number,
	unlockedByDefault: boolean,
	rarityBonus: number, -- Multiplicador para peixes raros/épicos/lendários
	biteSpeedMultiplier: number, -- >1 reduz o tempo de espera
	capacityBonus: number, -- Espaço extra no inventário
	castRangeBonus: number, -- Alcance extra
	description: string,
}

export type EquippedGear = {
	Rod: string,
	Bait: string,
	Boat: string,
}

export type PlayerSaveData = {
	schemaVersion: number,
	money: number,
	gems: number,
	luckBonusPercent: number,
	level: number,
	xp: number,
	inventory: { CaughtFish },
	ownedGear: { [string]: boolean },
	equippedGear: EquippedGear,
	unlockedZones: { [string]: boolean },
	collection: { [string]: number }, -- fishId -> quantidade já capturada
}

export type ActiveFishingSession = {
	sessionId: string,
	zoneId: ZoneId,
	startedAt: number,
	biteAt: number,
	rolledFishId: string,
	difficulty: number,
	minDurationSeconds: number,
	maxDurationSeconds: number,
	state: "Waiting" | "Biting" | "Minigame",
}

return {}
