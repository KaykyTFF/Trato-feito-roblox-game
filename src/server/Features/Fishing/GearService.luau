--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyService = require(script.Parent.EconomyService)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Gear = require(ReplicatedStorage.Shared.Config.Gear)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

type GearDefinition = FishingTypes.GearDefinition

local SCOPE = "GearService"

local GearService = {
	Name = "GearService",
}

local janitor = Janitor.new()
local feedbackEvent: RemoteEvent? = nil

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

function GearService.getEquipped(player: Player): (GearDefinition?, GearDefinition?, GearDefinition?)
	local data = PlayerDataService.getData(player)
	if not data then
		return nil, nil, nil
	end
	return Gear[data.equippedGear.Rod], Gear[data.equippedGear.Bait], Gear[data.equippedGear.Boat]
end

function GearService.hasGear(player: Player, gearId: string): boolean
	local data = PlayerDataService.getData(player)
	return data ~= nil and data.ownedGear[gearId] == true
end

function GearService.buyOrEquip(player: Player, gearId: string): (boolean, string)
	local data = PlayerDataService.getData(player)
	local def = Gear[gearId]
	if not data or not def then
		return false, "Equipamento inválido."
	end

	if data.ownedGear[gearId] then
		(data.equippedGear :: any)[def.category] = gearId
		PlayerDataService.sync(player)
		return true, string.format("%s equipado!", def.name)
	end

	if not EconomyService.spendMoney(player, def.price, "BuyGear:" .. gearId) then
		return false, string.format("Dinheiro insuficiente ($%d).", def.price)
	end

	data.ownedGear[gearId] = true;
	(data.equippedGear :: any)[def.category] = gearId
	PlayerDataService.sync(player)
	return true, string.format("Comprou e equipou %s!", def.name)
end

function GearService.Init()
	local gearEvent = Remotes.getEvent("FishingBuyOrEquipGear")
	feedbackEvent = Remotes.getEvent("FishingFeedback")

	janitor:add(gearEvent.OnServerEvent:Connect(function(player: Player, gearId: unknown)
		if not Validation.checkRateLimit(player, "FishingGear", 6, 1) then
			return
		end
		if not Validation.isValidString(gearId, 40) then
			return
		end
		local ok, msg = GearService.buyOrEquip(player, gearId :: string)
		sendFeedback(player, ok, msg)
	end))
end

function GearService.Start()
	Logger.info(SCOPE, "GearService iniciado.")
end

return GearService
