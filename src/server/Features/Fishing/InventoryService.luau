--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fish = require(ReplicatedStorage.Shared.Config.Fish)
local FishingMath = require(ReplicatedStorage.Shared.Features.Fishing.FishingMath)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Gear = require(ReplicatedStorage.Shared.Config.Gear)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PlayerDataService = require(script.Parent.PlayerDataService)

type CaughtFish = FishingTypes.CaughtFish
type FishVariant = FishingTypes.FishVariant

local SCOPE = "InventoryService"

local InventoryService = {
	Name = "InventoryService",
}

local catchHook: ((player: Player, fish: CaughtFish) -> ())? = nil

-- Ponto de extensão para missões, eventos ou rankings de pesca.
function InventoryService.setCatchHook(hook: (player: Player, fish: CaughtFish) -> ())
	catchHook = hook
end

function InventoryService.getCapacity(player: Player): number
	local data = PlayerDataService.getData(player)
	if not data then
		return FishingMath.BASE_INVENTORY_CAPACITY
	end
	local rod = Gear[data.equippedGear.Rod]
	local bait = Gear[data.equippedGear.Bait]
	local boat = Gear[data.equippedGear.Boat]
	return FishingMath.getInventoryCapacity(rod, bait, boat)
end

function InventoryService.isFull(player: Player): boolean
	local data = PlayerDataService.getData(player)
	if not data then
		return true
	end
	return #data.inventory >= InventoryService.getCapacity(player)
end

-- Cria e adiciona um peixe capturado ao inventário + atualiza a coleção (dex).
function InventoryService.addFish(
	player: Player,
	fishId: string,
	lengthCm: number,
	weightKg: number,
	variant: FishVariant
): (CaughtFish?, string?)
	local data = PlayerDataService.getData(player)
	local def = Fish[fishId]
	if not data or not def then
		return nil, "Dados ou peixe inválido."
	end
	if #data.inventory >= InventoryService.getCapacity(player) then
		return nil, "Inventário cheio! Venda alguns peixes na loja."
	end

	local value = FishingMath.calculateFishValue(def, lengthCm, variant)
	local caught: CaughtFish = {
		uid = HttpService:GenerateGUID(false),
		fishId = fishId,
		lengthCm = lengthCm,
		weightKg = weightKg,
		variant = variant,
		value = value,
		caughtAt = os.time(),
	}

	table.insert(data.inventory, caught)
	data.collection[fishId] = (data.collection[fishId] or 0) + 1
	PlayerDataService.sync(player)

	if catchHook then
		catchHook(player, caught)
	end

	return caught, nil
end

-- Remove um peixe específico pelo uid (usado por venda direta ou prateleira futura).
function InventoryService.removeFishByUid(player: Player, uid: string): CaughtFish?
	local data = PlayerDataService.getData(player)
	if not data then
		return nil
	end
	for index, item in ipairs(data.inventory) do
		if item.uid == uid then
			table.remove(data.inventory, index)
			PlayerDataService.sync(player)
			return item
		end
	end
	return nil
end

-- Remove e retorna todos os peixes do inventário (usado em "Vender Tudo").
function InventoryService.popAllFish(player: Player): { CaughtFish }
	local data = PlayerDataService.getData(player)
	if not data then
		return {}
	end
	local items = data.inventory
	data.inventory = {}
	PlayerDataService.sync(player)
	return items
end

function InventoryService.Init()
end

function InventoryService.Start()
	Logger.info(SCOPE, "InventoryService iniciado.")
end

return InventoryService
