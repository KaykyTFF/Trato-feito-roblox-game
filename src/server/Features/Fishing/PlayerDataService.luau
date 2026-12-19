--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataStoreService = require(script.Parent.Parent.Parent.Core.DataStoreService)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Gear = require(ReplicatedStorage.Shared.Config.Gear)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)

type PlayerSaveData = FishingTypes.PlayerSaveData

local SCOPE = "PlayerDataService"
local CURRENT_SCHEMA_VERSION = 1
local AUTOSAVE_INTERVAL_SECONDS = 300

local PlayerDataService = {
	Name = "PlayerDataService",
}

local janitor = Janitor.new()
local dataByUserId: { [number]: PlayerSaveData } = {}
local snapshotEvent: RemoteEvent? = nil

local function buildDefaultData(): PlayerSaveData
	local ownedGear: { [string]: boolean } = {}
	for id, def in pairs(Gear) do
		if def.unlockedByDefault then
			ownedGear[id] = true
		end
	end

	local unlockedZones: { [string]: boolean } = {}
	for id, def in pairs(Zones) do
		if def.unlockedByDefault then
			unlockedZones[id] = true
		end
	end

	return {
		schemaVersion = CURRENT_SCHEMA_VERSION,
		money = 0,
		gems = 0,
		luckBonusPercent = 0,
		level = 1,
		xp = 0,
		inventory = {},
		ownedGear = ownedGear,
		equippedGear = {
			Rod = "StarterRod",
			Bait = "SimpleBait",
			Boat = "NoBoat",
		},
		unlockedZones = unlockedZones,
		collection = {},
	}
end

-- Garante que saves antigos recebam campos novos sem quebrar nada.
local function reconcile(data: { [string]: any }): PlayerSaveData
	local defaults = buildDefaultData()
	for key, defaultValue in pairs(defaults :: any) do
		if data[key] == nil then
			data[key] = defaultValue
		end
	end
	if type(data.ownedGear) ~= "table" then
		data.ownedGear = defaults.ownedGear
	end
	if type(data.equippedGear) ~= "table" then
		data.equippedGear = defaults.equippedGear
	end
	if type(data.unlockedZones) ~= "table" then
		data.unlockedZones = defaults.unlockedZones
	end
	if type(data.inventory) ~= "table" then
		data.inventory = {}
	end
	if type(data.collection) ~= "table" then
		data.collection = {}
	end
	data.schemaVersion = CURRENT_SCHEMA_VERSION
	return data :: PlayerSaveData
end

-- Retorna os dados carregados do jogador (ou nil se ainda carregando).
function PlayerDataService.getData(player: Player): PlayerSaveData?
	return dataByUserId[player.UserId]
end

-- Envia o estado atualizado (somente leitura) para o cliente exibir na HUD.
function PlayerDataService.sync(player: Player)
	local data = dataByUserId[player.UserId]
	if data and snapshotEvent then
		snapshotEvent:FireClient(player, data)
	end
end

local function loadPlayer(player: Player)
	local raw = DataStoreService.loadPlayer(player, buildDefaultData() :: any)
	local reconciled = reconcile(raw)
	dataByUserId[player.UserId] = reconciled
	PlayerDataService.sync(player)
	Logger.info(SCOPE, string.format("Perfil pronto para %s (UserId=%d)", player.Name, player.UserId))
end

function PlayerDataService.Init()
	snapshotEvent = Remotes.getEvent("FishingDataUpdated")

	janitor:add(Players.PlayerAdded:Connect(loadPlayer))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		dataByUserId[player.UserId] = nil
	end))
end

function PlayerDataService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(loadPlayer, player)
	end

	-- Autosave periódico para proteção extra contra quedas inesperadas de servidor.
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL_SECONDS)
			for userId in pairs(dataByUserId) do
				DataStoreService.savePlayer(userId, false)
			end
			Logger.info(SCOPE, "Autosave periódico concluído.")
		end
	end)

	Logger.info(SCOPE, "PlayerDataService iniciado.")
end

return PlayerDataService
