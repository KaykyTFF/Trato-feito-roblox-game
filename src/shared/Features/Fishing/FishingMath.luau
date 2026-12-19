--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)

type FishDefinition = FishingTypes.FishDefinition
type FishVariant = FishingTypes.FishVariant
type FishRarity = FishingTypes.FishRarity
type GearDefinition = FishingTypes.GearDefinition
type TimeOfDay = FishingTypes.TimeOfDay
type WeatherId = FishingTypes.WeatherId
type ZoneDefinition = FishingTypes.ZoneDefinition

local BASE_INVENTORY_CAPACITY = 15
local GIANT_CHANCE = 0.12
local SHINY_CHANCE = 0.04

local VARIANT_MULTIPLIER: { [FishVariant]: number } = {
	Normal = 1.0,
	Giant = 1.55,
	Shiny = 2.6,
}

local RARE_RARITIES: { [FishRarity]: boolean } = {
	Rare = true,
	Epic = true,
	Legendary = true,
}

local FishingMath = {
	BASE_INVENTORY_CAPACITY = BASE_INVENTORY_CAPACITY,
	SHOP_MIN_PRICE_FACTOR = 0.8,
	SHOP_MAX_PRICE_FACTOR = 1.4,
}

-- Calcula a capacidade total do inventário somando os bônus dos equipamentos equipados.
function FishingMath.getInventoryCapacity(rod: GearDefinition?, bait: GearDefinition?, boat: GearDefinition?): number
	local total = BASE_INVENTORY_CAPACITY
	if rod then total += rod.capacityBonus end
	if bait then total += bait.capacityBonus end
	if boat then total += boat.capacityBonus end
	return total
end

-- Calcula o valor final do peixe com base em valor base, tamanho relativo e variante.
function FishingMath.calculateFishValue(def: FishDefinition, lengthCm: number, variant: FishVariant): number
	local span = math.max(1, def.maxLengthCm - def.minLengthCm)
	local sizeRatio = math.clamp((lengthCm - def.minLengthCm) / span, 0, 1)
	local sizeMultiplier = 0.85 + sizeRatio * 0.65
	local variantMult = VARIANT_MULTIPLIER[variant] or 1.0
	return math.max(1, math.floor(def.baseValue * sizeMultiplier * variantMult + 0.5))
end

-- Faixa permitida para venda futura na loja própria do jogador (ponto de extensão).
function FishingMath.getAllowedShopPriceRange(baseFishValue: number): (number, number)
	return math.max(1, math.floor(baseFishValue * FishingMath.SHOP_MIN_PRICE_FACTOR)),
		math.max(1, math.ceil(baseFishValue * FishingMath.SHOP_MAX_PRICE_FACTOR))
end

-- Sorteia uma variante rara (Shiny > Giant > Normal).
function FishingMath.rollVariant(rarityBonus: number): FishVariant
	local roll = math.random()
	if roll <= SHINY_CHANCE * rarityBonus then
		return "Shiny"
	elseif roll <= (SHINY_CHANCE + GIANT_CHANCE) * rarityBonus then
		return "Giant"
	end
	return "Normal"
end

-- Verifica se o peixe pode aparecer no horário e clima atuais.
function FishingMath.matchesConditions(def: FishDefinition, currentTime: TimeOfDay, currentWeather: WeatherId): boolean
	if def.allowedTime ~= "Any" and currentTime ~= "Any" and def.allowedTime ~= currentTime then
		return false
	end
	for _, w in ipairs(def.allowedWeathers) do
		if w == currentWeather then
			return true
		end
	end
	return false
end

-- Sorteia um fishId ponderado da zona, respeitando horário, clima e bônus de raridade.
function FishingMath.rollFishId(
	zone: ZoneDefinition,
	fishCatalog: { [string]: FishDefinition },
	currentTime: TimeOfDay,
	currentWeather: WeatherId,
	rarityBonus: number
): string?
	local pool: { { fishId: string, weight: number } } = {}
	local totalWeight = 0

	for _, entry in ipairs(zone.fishTable) do
		local def = fishCatalog[entry.fishId]
		if def and FishingMath.matchesConditions(def, currentTime, currentWeather) then
			local w = entry.weight
			if RARE_RARITIES[def.rarity] then
				w *= rarityBonus
			end
			if w > 0 then
				totalWeight += w
				table.insert(pool, { fishId = entry.fishId, weight = w })
			end
		end
	end

	-- Fallback seguro: se nenhum peixe bater com clima/hora exatos, usa a tabela base da zona.
	if totalWeight <= 0 then
		for _, entry in ipairs(zone.fishTable) do
			if fishCatalog[entry.fishId] and entry.weight > 0 then
				totalWeight += entry.weight
				table.insert(pool, { fishId = entry.fishId, weight = entry.weight })
			end
		end
	end

	if totalWeight <= 0 or #pool == 0 then
		return nil
	end

	local pick = math.random() * totalWeight
	local running = 0
	for _, item in ipairs(pool) do
		running += item.weight
		if pick <= running then
			return item.fishId
		end
	end

	return pool[#pool].fishId
end

return FishingMath
