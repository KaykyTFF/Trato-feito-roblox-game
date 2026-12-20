--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataStoreService = require(script.Parent.Parent.Parent.Core.DataStoreService)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

type PawnSaveData = PawnShopTypes.PawnSaveData
type PublicStockItem = PawnShopTypes.PublicStockItem

local SCOPE = "PawnDataService"
local CURRENT_SCHEMA_VERSION = 1
local STARTING_MONEY = 500
local AUTOSAVE_INTERVAL_SECONDS = 300

local PawnDataService = {
	Name = "PawnDataService",
}

local janitor = Janitor.new()
local dataByUserId: { [number]: PawnSaveData } = {}
local syncEvent: RemoteEvent? = nil

local function buildDefaultData(): PawnSaveData
	return {
		schemaVersion = CURRENT_SCHEMA_VERSION,
		money = STARTING_MONEY,
		reputation = 0,
		day = 1,
		activeDays = 0,
		rentCycleDay = 0,
		currentZoneId = "Suburb",
		stock = {},
		unlockedExperts = {
			apprentice = true,
		},
		unlockedUpgrades = {},
		totalDealsClosed = 0,
		totalProfit = 0,
	}
end

local function reconcile(raw: { [string]: any }): PawnSaveData
	local defaults = buildDefaultData()
	for k, v in pairs(defaults :: any) do
		if raw[k] == nil then
			raw[k] = v
		end
	end
	if type(raw.stock) ~= "table" then raw.stock = {} end
	if type(raw.unlockedExperts) ~= "table" then raw.unlockedExperts = { apprentice = true } end
	if type(raw.unlockedUpgrades) ~= "table" then raw.unlockedUpgrades = {} end
	raw.schemaVersion = CURRENT_SCHEMA_VERSION
	return raw :: PawnSaveData
end

-- Retorna os dados completos (SOMENTE no servidor).
function PawnDataService.getData(player: Player): PawnSaveData?
	return dataByUserId[player.UserId]
end

function PawnDataService.getStockCapacity(player: Player): number
	local data = dataByUserId[player.UserId]
	local cap = Progression.BASE_STOCK_CAPACITY
	if not data then
		return cap
	end
	for upgradeId, owned in pairs(data.unlockedUpgrades) do
		local def = Progression.UPGRADES[upgradeId]
		if owned and def then
			cap += def.stockCapacityBonus
		end
	end
	return cap
end

function PawnDataService.addMoney(player: Player, amount: number): boolean
	if amount <= 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local data = dataByUserId[player.UserId]
	if not data then return false end
	data.money += math.floor(amount)
	PawnDataService.sync(player)
	return true
end

function PawnDataService.spendMoney(player: Player, amount: number): boolean
	if amount < 0 or amount ~= amount or amount == math.huge then
		return false
	end
	local cost = math.floor(amount)
	local data = dataByUserId[player.UserId]
	if not data or data.money < cost then return false end
	data.money -= cost
	PawnDataService.sync(player)
	return true
end

function PawnDataService.adjustReputation(player: Player, delta: number)
	local data = dataByUserId[player.UserId]
	if not data then return end
	data.reputation = math.max(0, data.reputation + delta)
	PawnDataService.sync(player)
end

-- Envia SOMENTE campos públicos (sem realValue nem isAuthentic).
function PawnDataService.sync(player: Player)
	local data = dataByUserId[player.UserId]
	if not data or not syncEvent then
		return
	end
	local publicStock: { PublicStockItem } = {}
	for _, entry in ipairs(data.stock) do
		local def = Items[entry.itemId]
		table.insert(publicStock, {
			uid = entry.uid,
			itemId = entry.itemId,
			itemName = def and def.name or entry.itemId,
			category = def and def.category or "Antiques",
			rarity = def and def.rarity or "Common",
			condition = entry.condition,
			paidPrice = entry.paidPrice,
			boughtOnDay = entry.boughtOnDay,
		})
	end

	syncEvent:FireClient(player, {
		money = data.money,
		reputation = data.reputation,
		day = data.day,
		activeDays = data.activeDays,
		rentCycleDay = data.rentCycleDay,
		currentZoneId = data.currentZoneId,
		stock = publicStock,
		stockCapacity = PawnDataService.getStockCapacity(player),
		unlockedExperts = data.unlockedExperts,
		unlockedUpgrades = data.unlockedUpgrades,
		totalDealsClosed = data.totalDealsClosed,
		totalProfit = data.totalProfit,
	})
end

local function loadPlayer(player: Player)
	local raw = DataStoreService.loadPlayer(player, buildDefaultData() :: any)
	dataByUserId[player.UserId] = reconcile(raw)
	PawnDataService.sync(player)
	Logger.info(SCOPE, string.format("Perfil de loja carregado para %s", player.Name))
end

function PawnDataService.Init()
	syncEvent = Remotes.getEvent("PawnDataUpdated")
	janitor:add(Players.PlayerAdded:Connect(loadPlayer))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		dataByUserId[player.UserId] = nil
	end))
end

function PawnDataService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayer, player)
	end
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL_SECONDS)
			for userId in pairs(dataByUserId) do
				DataStoreService.savePlayer(userId, false)
			end
		end
	end)
	Logger.info(SCOPE, "PawnDataService iniciado.")
end

return PawnDataService
