--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "PawnShopController"

local PawnShopController = {
	Name = "PawnShopController",
}

local nextEvent: RemoteEvent? = nil
local acceptEvent: RemoteEvent? = nil
local rejectEvent: RemoteEvent? = nil
local counterEvent: RemoteEvent? = nil
local expertEvent: RemoteEvent? = nil
local sellEvent: RemoteEvent? = nil
local upgradeEvent: RemoteEvent? = nil

function PawnShopController.nextCustomer()
	if nextEvent then nextEvent:FireServer() end
end

function PawnShopController.acceptOffer()
	if acceptEvent then acceptEvent:FireServer() end
end

function PawnShopController.rejectOffer()
	if rejectEvent then rejectEvent:FireServer() end
end

function PawnShopController.counterOffer(amount: number)
	if counterEvent then counterEvent:FireServer(amount) end
end

function PawnShopController.callExpert(expertId: string)
	if expertEvent then expertEvent:FireServer(expertId) end
end

function PawnShopController.sellStockItem(uid: string)
	if sellEvent then sellEvent:FireServer(uid) end
end

function PawnShopController.buyUpgrade(upgradeId: string)
	if upgradeEvent then upgradeEvent:FireServer(upgradeId) end
end

function PawnShopController.Init()
	nextEvent = Remotes.getEvent("PawnNextCustomer")
	acceptEvent = Remotes.getEvent("PawnAcceptOffer")
	rejectEvent = Remotes.getEvent("PawnRejectOffer")
	counterEvent = Remotes.getEvent("PawnCounterOffer")
	expertEvent = Remotes.getEvent("PawnCallExpert")
	sellEvent = Remotes.getEvent("PawnSellStockItem")
	upgradeEvent = Remotes.getEvent("PawnBuyUpgrade")
end

function PawnShopController.Start()
	Logger.info(SCOPE, "PawnShopController iniciado.")
end

return PawnShopController
