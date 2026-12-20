--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventService = require(script.Parent.EventService)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local NegotiationMath = require(ReplicatedStorage.Shared.Features.PawnShop.NegotiationMath)
local PawnDataService = require(script.Parent.PawnDataService)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

type ServerGeneratedItem = PawnShopTypes.ServerGeneratedItem

local SCOPE = "StockService"

local StockService = {
	Name = "StockService",
}

local janitor = Janitor.new()
local feedbackEvent: RemoteEvent? = nil
local onSaleCallback: ((player: Player, earned: number, fine: number) -> ())? = nil

function StockService.setSaleCallback(cb: (player: Player, earned: number, fine: number) -> ())
	onSaleCallback = cb
end

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

function StockService.addPurchasedItem(player: Player, item: ServerGeneratedItem, paidPrice: number): (boolean, string?)
	local data = PawnDataService.getData(player)
	if not data then
		return false, "Perfil não carregado."
	end
	if #data.stock >= PawnDataService.getStockCapacity(player) then
		return false, "Estoque cheio! Venda itens ou amplie a loja."
	end

	table.insert(data.stock, {
		uid = item.uid,
		itemId = item.itemId,
		condition = item.condition,
		paidPrice = paidPrice,
		realValue = item.realValue,
		isAuthentic = item.isAuthentic,
		eventTag = item.eventTag,
		boughtOnDay = data.day,
	})
	PawnDataService.sync(player)
	return true, nil
end

function StockService.sellItem(player: Player, uid: string): (boolean, string)
	local data = PawnDataService.getData(player)
	if not data then
		return false, "Perfil não carregado."
	end

	local idx: number? = nil
	for i, entry in ipairs(data.stock) do
		if entry.uid == uid then
			idx = i
			break
		end
	end
	if not idx then
		return false, "Item não encontrado no estoque."
	end

	local entry = table.remove(data.stock, idx) :: PawnShopTypes.OwnedStockItem
	local def = Items[entry.itemId]
	local itemName = def and def.name or entry.itemId

	-- Evento: Item Roubado -> confiscado com multa
	if entry.eventTag == "StolenItemFine" then
		local evDef = EventService.getEventDefinition("StolenItemFine")
		local fine = (evDef and evDef.fineAmount) or 150
		PawnDataService.spendMoney(player, math.min(data.money, fine))
		data.totalProfit -= (entry.paidPrice + fine)
		PawnDataService.sync(player)
		if onSaleCallback then
			onSaleCallback(player, 0, fine)
		end
		return false, string.format("POLÍCIA! '%s' era roubado. Confiscado + multa de $%d!", itemName, fine)
	end

	local evMult = 1.0
	local bonusLabel = ""
	if entry.eventTag == "CollectorOffer" then
		local evDef = EventService.getEventDefinition("CollectorOffer")
		evMult = (evDef and evDef.valueMultiplier) or 1.45
		bonusLabel = " [COLECIONADOR!]"
	end

	local salePrice = NegotiationMath.computeMarketSalePrice(entry.realValue, evMult)
	local profit = salePrice - entry.paidPrice
	PawnDataService.addMoney(player, salePrice)
	data.totalProfit += profit
	PawnDataService.adjustReputation(player, NegotiationConfig.REP_GAIN_SALE)
	if onSaleCallback then
		onSaleCallback(player, salePrice, 0)
	end

	local sign = profit >= 0 and "+" or ""
	return true, string.format("Vendeu %s por $%d (%s$%d lucro)%s", itemName, salePrice, sign, profit, bonusLabel)
end

function StockService.Init()
	local sellEvent = Remotes.getEvent("PawnSellStockItem")
	feedbackEvent = Remotes.getEvent("PawnFeedback")

	janitor:add(sellEvent.OnServerEvent:Connect(function(player: Player, uid: unknown)
		if not Validation.checkRateLimit(player, "PawnSell", 8, 1) then
			return
		end
		if not Validation.isValidString(uid, 64) then
			return
		end
		local ok, msg = StockService.sellItem(player, uid :: string)
		sendFeedback(player, ok, msg)
	end))
end

function StockService.Start()
	Logger.info(SCOPE, "StockService iniciado.")
end

return StockService
