--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "CooldownService"

local CooldownService = {
	Name = "CooldownService",
}

local janitor = Janitor.new()
local cooldowns: { [number]: { [string]: number } } = {}
local cooldownEvent: RemoteEvent? = nil

-- Retorna o tempo restante de cooldown (em segundos) para a magia do jogador.
function CooldownService.getRemaining(player: Player, spellId: string): number
	local userMap = cooldowns[player.UserId]
	if not userMap then
		return 0
	end
	local expiresAt = userMap[spellId]
	if not expiresAt then
		return 0
	end
	return math.max(0, expiresAt - os.clock())
end

-- Retorna true se a magia está pronta para uso.
function CooldownService.isReady(player: Player, spellId: string): boolean
	return CooldownService.getRemaining(player, spellId) <= 0
end

-- Inicia o cooldown da magia para o jogador e notifica o cliente.
function CooldownService.start(player: Player, spellId: string, duration: number)
	if duration <= 0 then
		return
	end
	local userId = player.UserId
	local userMap = cooldowns[userId]
	if not userMap then
		userMap = {}
		cooldowns[userId] = userMap
	end
	userMap[spellId] = os.clock() + duration

	if cooldownEvent then
		cooldownEvent:FireClient(player, spellId, duration)
	end
end

function CooldownService.Init()
	cooldownEvent = Remotes.getEvent("SpellCooldownStarted")

	janitor:add(Players.PlayerRemoving:Connect(function(player)
		cooldowns[player.UserId] = nil
	end))
end

function CooldownService.Start()
	Logger.info(SCOPE, "CooldownService iniciado.")
end

return CooldownService
