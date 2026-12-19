--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PlayerDataService = require(script.Parent.PlayerDataService)

local SCOPE = "EconomyService"
local XP_PER_LEVEL_BASE = 100

local EconomyService = {
	Name = "EconomyService",
}

local transactionHook: ((player: Player, delta: number, reason: string) -> ())? = nil

-- Ponto de extensão para missões, métricas ou rankings futuros.
function EconomyService.setTransactionHook(hook: (player: Player, delta: number, reason: string) -> ())
	transactionHook = hook
end

function EconomyService.getMoney(player: Player): number
	local data = PlayerDataService.getData(player)
	return data and data.money or 0
end

function EconomyService.addMoney(player: Player, amount: number, reason: string): boolean
	if amount <= 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local data = PlayerDataService.getData(player)
	if not data then
		return false
	end
	data.money += math.floor(amount)
	PlayerDataService.sync(player)
	if transactionHook then
		transactionHook(player, amount, reason)
	end
	return true
end

function EconomyService.spendMoney(player: Player, amount: number, reason: string): boolean
	if amount < 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local cost = math.floor(amount)
	local data = PlayerDataService.getData(player)
	if not data or data.money < cost then
		return false
	end
	data.money -= cost
	PlayerDataService.sync(player)
	if transactionHook then
		transactionHook(player, -cost, reason)
	end
	return true
end

function EconomyService.getGems(player: Player): number
	local data = PlayerDataService.getData(player)
	return data and data.gems or 0
end

function EconomyService.addGems(player: Player, amount: number, reason: string): boolean
	if amount <= 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local data = PlayerDataService.getData(player)
	if not data then
		return false
	end
	data.gems += math.floor(amount)
	PlayerDataService.sync(player)
	if transactionHook then
		transactionHook(player, amount, "Gems:" .. reason)
	end
	return true
end

function EconomyService.spendGems(player: Player, amount: number, reason: string): boolean
	if amount < 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local cost = math.floor(amount)
	local data = PlayerDataService.getData(player)
	if not data or data.gems < cost then
		return false
	end
	data.gems -= cost
	PlayerDataService.sync(player)
	if transactionHook then
		transactionHook(player, -cost, "Gems:" .. reason)
	end
	return true
end

function EconomyService.addXp(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local data = PlayerDataService.getData(player)
	if not data then
		return
	end
	data.xp += math.floor(amount)
	local needed = data.level * XP_PER_LEVEL_BASE
	while data.xp >= needed do
		data.xp -= needed
		data.level += 1
		needed = data.level * XP_PER_LEVEL_BASE
		Logger.info(SCOPE, string.format("%s subiu para o nível %d!", player.Name, data.level))
	end
	PlayerDataService.sync(player)
end

function EconomyService.Init()
end

function EconomyService.Start()
	Logger.info(SCOPE, "EconomyService iniciado.")
end

return EconomyService
