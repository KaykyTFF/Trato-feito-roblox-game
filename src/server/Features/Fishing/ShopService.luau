--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyService = require(script.Parent.EconomyService)
local InventoryService = require(script.Parent.InventoryService)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

local SCOPE = "ShopService"

local ShopService = {
	Name = "ShopService",
}

local janitor = Janitor.new()
local feedbackEvent: RemoteEvent? = nil

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

-- Venda direta de um peixe específico pelo uid.
function ShopService.sellFish(player: Player, uid: string): (boolean, string)
	local removed = InventoryService.removeFishByUid(player, uid)
	if not removed then
		return false, "Peixe não encontrado no inventário."
	end
	EconomyService.addMoney(player, removed.value, "SellFish:" .. removed.fishId)
	return true, string.format("Vendeu por $%d!", removed.value)
end

-- Venda direta de todos os peixes do inventário.
function ShopService.sellAllFish(player: Player): (boolean, string)
	local items = InventoryService.popAllFish(player)
	if #items == 0 then
		return false, "Seu inventário está vazio."
	end
	local total = 0
	for _, fish in ipairs(items) do
		total += fish.value
	end
	EconomyService.addMoney(player, total, "SellAllFish")
	return true, string.format("Vendeu %d peixe(s) por $%d!", #items, total)
end

-- Ponto de extensão para a Fase 2:
-- ShopService.listFishOnShelf(player, uid, customPrice) -> valida FishingMath.getAllowedShopPriceRange(fish.value)
-- e processa compra por clientes NPC ao longo do tempo.

function ShopService.Init()
	local sellEvent = Remotes.getEvent("FishingSellFish")
	local sellAllEvent = Remotes.getEvent("FishingSellAllFish")
	feedbackEvent = Remotes.getEvent("FishingFeedback")

	janitor:add(sellEvent.OnServerEvent:Connect(function(player: Player, uid: unknown)
		if not Validation.checkRateLimit(player, "FishingSell", 8, 1) then
			return
		end
		if not Validation.isValidString(uid, 64) then
			return
		end
		local ok, msg = ShopService.sellFish(player, uid :: string)
		sendFeedback(player, ok, msg)
	end))

	janitor:add(sellAllEvent.OnServerEvent:Connect(function(player: Player)
		if not Validation.checkRateLimit(player, "FishingSellAll", 3, 1) then
			return
		end
		local ok, msg = ShopService.sellAllFish(player)
		sendFeedback(player, ok, msg)
	end))
end

function ShopService.Start()
	Logger.info(SCOPE, "ShopService iniciado (venda direta pronta; ponto de extensão para loja própria reservado).")
end

return ShopService
