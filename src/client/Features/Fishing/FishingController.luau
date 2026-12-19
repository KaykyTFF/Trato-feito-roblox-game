--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "FishingController"

local FishingController = {
	Name = "FishingController",
}

local janitor = Janitor.new()
local castEvent: RemoteEvent? = nil
local sellEvent: RemoteEvent? = nil
local sellAllEvent: RemoteEvent? = nil
local gearEvent: RemoteEvent? = nil
local zoneEvent: RemoteEvent? = nil

function FishingController.castLine()
	if castEvent then
		castEvent:FireServer()
	end
end

function FishingController.sellFish(uid: string)
	if sellEvent then
		sellEvent:FireServer(uid)
	end
end

function FishingController.sellAllFish()
	if sellAllEvent then
		sellAllEvent:FireServer()
	end
end

function FishingController.buyOrEquipGear(gearId: string)
	if gearEvent then
		gearEvent:FireServer(gearId)
	end
end

function FishingController.selectZone(zoneId: string)
	if zoneEvent then
		zoneEvent:FireServer(zoneId)
	end
end

function FishingController.Init()
	castEvent = Remotes.getEvent("FishingCast")
	sellEvent = Remotes.getEvent("FishingSellFish")
	sellAllEvent = Remotes.getEvent("FishingSellAllFish")
	gearEvent = Remotes.getEvent("FishingBuyOrEquipGear")
	zoneEvent = Remotes.getEvent("FishingSelectZone")

	janitor:add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F then
			FishingController.castLine()
		end
	end))
end

function FishingController.Start()
	Logger.info(SCOPE, "FishingController iniciado (pressione F ou use o botão Pescar).")
end

return FishingController
