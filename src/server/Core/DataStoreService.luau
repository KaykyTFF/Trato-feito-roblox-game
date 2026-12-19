--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Config.Constants)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)

local SCOPE = "DataStoreService"
local STORE_NAME = "PlayerData_v1"

type SessionRecord = {
	data: { [string]: any },
	lockOwner: string?,
	lockedAt: number?,
}

local Service = {
	Name = "DataStoreService",
}

local store: DataStore? = nil
local sessionCache: { [number]: { [string]: any } } = {}
local activeLocks: { [number]: boolean } = {}
local jobId = game.JobId ~= "" and game.JobId or "STUDIO_SESSION"

local function getKey(userId: number): string
	return string.format("player_%d", userId)
end

local function retryWithBackoff<T>(operationName: string, fn: () -> T): (boolean, T?)
	for attempt = 1, Constants.DATASTORE_MAX_RETRIES do
		local ok, result = pcall(fn)
		if ok then
			return true, result
		end
		local waitTime = Constants.DATASTORE_BASE_BACKOFF_SECONDS * (2 ^ (attempt - 1))
		Logger.warn(
			SCOPE,
			string.format("%s falhou (tentativa %d/%d): %s", operationName, attempt, Constants.DATASTORE_MAX_RETRIES, tostring(result))
		)
		if attempt < Constants.DATASTORE_MAX_RETRIES then
			task.wait(waitTime)
		end
	end
	return false, nil
end

-- Retorna o store isolado (nil se Studio sem acesso à API).
local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		return store
	end
	Logger.warn(SCOPE, string.format("DataStore indisponível neste ambiente: %s", tostring(result)))
	return nil
end

-- Carrega os dados do jogador com session lock e backoff.
function Service.loadPlayer(player: Player, defaultData: { [string]: any }): { [string]: any }
	local userId = player.UserId
	local targetStore = getStore()
	if not targetStore then
		sessionCache[userId] = table.clone(defaultData)
		activeLocks[userId] = false
		return sessionCache[userId]
	end

	local loadedData: { [string]: any } = table.clone(defaultData)
	local now = os.time()

	local ok = retryWithBackoff("UpdateAsync(load)", function()
		return targetStore:UpdateAsync(getKey(userId), function(existing: SessionRecord?)
			local record: SessionRecord = existing or {
				data = table.clone(defaultData),
				lockOwner = nil,
				lockedAt = nil,
			}

			local lockExpired = record.lockedAt == nil
				or (now - record.lockedAt) > Constants.DATASTORE_SESSION_LOCK_TIMEOUT_SECONDS
			if record.lockOwner ~= nil and record.lockOwner ~= jobId and not lockExpired then
				error("Sessão bloqueada por outro servidor")
			end

			record.lockOwner = jobId
			record.lockedAt = now
			loadedData = record.data or table.clone(defaultData)
			return record
		end)
	end)

	if ok then
		activeLocks[userId] = true
		Logger.info(SCOPE, string.format("Dados carregados para UserId=%d", userId))
	else
		Logger.error(SCOPE, string.format("Não foi possível carregar dados para UserId=%d", userId))
	end

	sessionCache[userId] = loadedData
	return loadedData
end

-- Salva os dados em cache do jogador e libera o session lock se releaseLock for true.
function Service.savePlayer(userId: number, releaseLock: boolean?): boolean
	local data = sessionCache[userId]
	if not data then
		return false
	end

	local targetStore = getStore()
	if not targetStore or not activeLocks[userId] then
		if releaseLock then
			sessionCache[userId] = nil
			activeLocks[userId] = nil
		end
		return false
	end

	local ok = retryWithBackoff("UpdateAsync(save)", function()
		return targetStore:UpdateAsync(getKey(userId), function(existing: SessionRecord?)
			local record: SessionRecord = existing or {
				data = data,
				lockOwner = jobId,
				lockedAt = os.time(),
			}
			if record.lockOwner ~= jobId then
				return nil
			end
			record.data = data
			if releaseLock then
				record.lockOwner = nil
				record.lockedAt = nil
			else
				record.lockedAt = os.time()
			end
			return record
		end)
	end)

	if releaseLock then
		sessionCache[userId] = nil
		activeLocks[userId] = nil
	end

	if not ok then
		Logger.error(SCOPE, string.format("Falha ao salvar dados de UserId=%d", userId))
	end
	return ok
end

function Service.getCachedData(userId: number): { [string]: any }?
	return sessionCache[userId]
end

function Service.Init()
	Players.PlayerRemoving:Connect(function(player)
		Service.savePlayer(player.UserId, true)
	end)

	game:BindToClose(function()
		for userId in pairs(sessionCache) do
			Service.savePlayer(userId, true)
		end
	end)
end

function Service.Start()
	Logger.info(SCOPE, "DataStoreService pronto (aguardando integração de schema).")
end

return Service
