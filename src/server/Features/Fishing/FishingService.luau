--!strict

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyService = require(script.Parent.EconomyService)
local Fish = require(ReplicatedStorage.Shared.Config.Fish)
local FishingMath = require(ReplicatedStorage.Shared.Features.Fishing.FishingMath)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local GearService = require(script.Parent.GearService)
local InventoryService = require(script.Parent.InventoryService)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)
local WorldTimeService = require(script.Parent.WorldTimeService)
local ZoneService = require(script.Parent.ZoneService)

type ActiveFishingSession = FishingTypes.ActiveFishingSession

local SCOPE = "FishingService"
local BASE_MIN_BITE_SECONDS = 2.0
local BASE_MAX_BITE_SECONDS = 5.0
local MIN_MINIGAME_SECONDS = 0.7
local MAX_MINIGAME_SECONDS = 20.0
local XP_BY_RARITY: { [FishingTypes.FishRarity]: number } = {
	Common = 12,
	Uncommon = 22,
	Rare = 40,
	Epic = 75,
	Legendary = 150,
}

local FishingService = {
	Name = "FishingService",
}

local janitor = Janitor.new()
local sessions: { [number]: ActiveFishingSession } = {}
local minigameEvent: RemoteEvent? = nil
local feedbackEvent: RemoteEvent? = nil
local catchEvent: RemoteEvent? = nil

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

local function handleCast(player: Player)
	if not Validation.checkRateLimit(player, "FishingCast", 3, 1) then
		return
	end
	if sessions[player.UserId] then
		sendFeedback(player, false, "Você já está pescando!")
		return
	end
	if InventoryService.isFull(player) then
		sendFeedback(player, false, "Inventário cheio! Venda alguns peixes na loja.")
		return
	end

	local zone = ZoneService.getPlayerZone(player)
	if not zone then
		sendFeedback(player, false, "Vá até uma zona de pesca para lançar a linha!")
		return
	end
	if not ZoneService.isUnlocked(player, zone.id) then
		sendFeedback(player, false, string.format("Zona '%s' bloqueada.", zone.name))
		return
	end

	local rod, bait, boat = GearService.getEquipped(player)
	if not rod then
		sendFeedback(player, false, "Equipe uma vara para pescar.")
		return
	end

	local rarityBonus = rod.rarityBonus * (bait and bait.rarityBonus or 1) * (boat and boat.rarityBonus or 1)
	local biteSpeed = rod.biteSpeedMultiplier * (bait and bait.biteSpeedMultiplier or 1) * (boat and boat.biteSpeedMultiplier or 1)
	local minWait = BASE_MIN_BITE_SECONDS / math.max(0.5, biteSpeed)
	local maxWait = BASE_MAX_BITE_SECONDS / math.max(0.5, biteSpeed)
	local waitDuration = minWait + math.random() * (maxWait - minWait)

	local rolledFishId = FishingMath.rollFishId(
		zone,
		Fish,
		WorldTimeService.getTimeOfDay(),
		WorldTimeService.getWeather(),
		rarityBonus
	)
	if not rolledFishId then
		sendFeedback(player, false, "Nenhum peixe disponível nesta zona agora.")
		return
	end

	local def = Fish[rolledFishId]
	local sessionId = HttpService:GenerateGUID(false)
	local session: ActiveFishingSession = {
		sessionId = sessionId,
		zoneId = zone.id,
		startedAt = os.clock(),
		biteAt = os.clock() + waitDuration,
		rolledFishId = rolledFishId,
		difficulty = def.minigameDifficulty,
		minDurationSeconds = MIN_MINIGAME_SECONDS,
		maxDurationSeconds = MAX_MINIGAME_SECONDS,
		state = "Waiting",
	}
	sessions[player.UserId] = session
	sendFeedback(player, true, string.format("Linha lançada em %s! Aguardando fisgada...", zone.name))

	task.delay(waitDuration, function()
		local current = sessions[player.UserId]
		if not current or current.sessionId ~= sessionId then
			return
		end
		current.state = "Minigame"
		current.biteAt = os.clock()
		if minigameEvent then
			minigameEvent:FireClient(player, sessionId, current.difficulty, def.name)
		end
	end)
end

local function handleMinigameResult(player: Player, sessionId: unknown, success: unknown)
	if not Validation.checkRateLimit(player, "FishingResult", 5, 1) then
		return
	end
	if not Validation.isValidString(sessionId, 64) or type(success) ~= "boolean" then
		return
	end

	local session = sessions[player.UserId]
	if not session or session.sessionId ~= sessionId or session.state ~= "Minigame" then
		return
	end

	sessions[player.UserId] = nil

	local elapsed = os.clock() - session.biteAt
	if elapsed < session.minDurationSeconds or elapsed > session.maxDurationSeconds then
		Logger.warn(SCOPE, string.format("Resultado suspeito de %s (elapsed=%.2fs).", player.Name, elapsed))
		sendFeedback(player, false, "A fisgada escapou (tempo inválido).")
		return
	end

	if not success then
		sendFeedback(player, false, "O peixe escapou!")
		return
	end

	local def = Fish[session.rolledFishId]
	if not def then
		return
	end

	local rod, bait, boat = GearService.getEquipped(player)
	local rarityBonus = (rod and rod.rarityBonus or 1) * (bait and bait.rarityBonus or 1) * (boat and boat.rarityBonus or 1)
	local variant = FishingMath.rollVariant(rarityBonus)
	local lengthCm = math.floor((def.minLengthCm + math.random() * (def.maxLengthCm - def.minLengthCm)) * 10 + 0.5) / 10
	local weightKg = math.floor((def.minWeightKg + math.random() * (def.maxWeightKg - def.minWeightKg)) * 100 + 0.5) / 100

	local caught, err = InventoryService.addFish(player, def.id, lengthCm, weightKg, variant)
	if not caught then
		sendFeedback(player, false, err or "Erro ao guardar peixe.")
		return
	end

	EconomyService.addXp(player, XP_BY_RARITY[def.rarity] or 10)
	if catchEvent then
		catchEvent:FireClient(player, caught, def.name, def.rarity)
	end
	sendFeedback(player, true, string.format("Pescou %s (%s) — %.1fcm ($%d)!", def.name, variant, lengthCm, caught.value))
end

function FishingService.Init()
	local castEvent = Remotes.getEvent("FishingCast")
	local resultEvent = Remotes.getEvent("FishingMinigameResult")
	minigameEvent = Remotes.getEvent("FishingStartMinigame")
	feedbackEvent = Remotes.getEvent("FishingFeedback")
	catchEvent = Remotes.getEvent("FishingCatch")

	janitor:add(castEvent.OnServerEvent:Connect(handleCast))
	janitor:add(resultEvent.OnServerEvent:Connect(handleMinigameResult))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		sessions[player.UserId] = nil
	end))
end

function FishingService.Start()
	Logger.info(SCOPE, "FishingService iniciado.")
end

return FishingService
