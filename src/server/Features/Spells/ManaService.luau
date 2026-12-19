--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "ManaService"
local MAX_MANA = 100
local REGEN_PER_SECOND = 12
local SYNC_INTERVAL_SECONDS = 0.2

local ManaService = {
	Name = "ManaService",
}

local janitor = Janitor.new()
local currentMana: { [number]: number } = {}
local manaUpdatedEvent: RemoteEvent? = nil
local syncAccumulator = 0

local function syncPlayer(player: Player)
	local event = manaUpdatedEvent
	if not event then
		return
	end
	event:FireClient(player, currentMana[player.UserId] or MAX_MANA, MAX_MANA)
end

-- Retorna a mana atual do jogador.
function ManaService.getMana(player: Player): number
	return currentMana[player.UserId] or 0
end

-- Retorna a mana máxima configurada.
function ManaService.getMaxMana(): number
	return MAX_MANA
end

-- Tenta consumir mana; retorna true se havia mana suficiente.
function ManaService.consume(player: Player, amount: number): boolean
	local userId = player.UserId
	local available = currentMana[userId] or 0
	if amount < 0 or available < amount then
		return false
	end
	currentMana[userId] = available - amount
	syncPlayer(player)
	return true
end

-- Restaura mana até o máximo.
function ManaService.restore(player: Player, amount: number)
	local userId = player.UserId
	if not currentMana[userId] then
		return
	end
	currentMana[userId] = math.min(MAX_MANA, currentMana[userId] + math.max(0, amount))
	syncPlayer(player)
end

function ManaService.Init()
	manaUpdatedEvent = Remotes.getEvent("ManaUpdated")

	janitor:add(Players.PlayerAdded:Connect(function(player)
		currentMana[player.UserId] = MAX_MANA
		syncPlayer(player)
	end))

	janitor:add(Players.PlayerRemoving:Connect(function(player)
		currentMana[player.UserId] = nil
	end))
end

function ManaService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		currentMana[player.UserId] = MAX_MANA
		syncPlayer(player)
	end

	janitor:add(RunService.Heartbeat:Connect(function(dt)
		syncAccumulator += dt
		local shouldSync = syncAccumulator >= SYNC_INTERVAL_SECONDS
		if shouldSync then
			syncAccumulator = 0
		end

		for _, player in ipairs(Players:GetPlayers()) do
			local userId = player.UserId
			local value = currentMana[userId]
			if value and value < MAX_MANA then
				local updated = math.min(MAX_MANA, value + REGEN_PER_SECOND * dt)
				currentMana[userId] = updated
				if shouldSync then
					syncPlayer(player)
				end
			end
		end
	end))

	Logger.info(SCOPE, "ManaService iniciado.")
end

return ManaService
