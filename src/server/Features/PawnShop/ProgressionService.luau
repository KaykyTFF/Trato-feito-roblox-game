--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ExpertsConfig = require(ReplicatedStorage.Shared.Config.Experts)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnDataService = require(script.Parent.PawnDataService)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

local SCOPE = "ProgressionService"

local ProgressionService = {
	Name = "ProgressionService",
}

local janitor = Janitor.new()
local feedbackEvent: RemoteEvent? = nil

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

function ProgressionService.buyUpgrade(player: Player, upgradeId: string): (boolean, string)
	local data = PawnDataService.getData(player)
	local def = Progression.UPGRADES[upgradeId]
	if not data or not def then
		return false, "Melhoria inválida."
	end
	if data.unlockedUpgrades[upgradeId] then
		return false, "Você já possui esta melhoria."
	end
	if data.reputation < def.requiredReputation then
		return false, string.format("Requer reputação %d.", def.requiredReputation)
	end
	if not PawnDataService.spendMoney(player, def.cost) then
		return false, string.format("Dinheiro insuficiente ($%d).", def.cost)
	end
	data.unlockedUpgrades[upgradeId] = true
	PawnDataService.sync(player)
	return true, string.format("Melhoria adquirida: %s!", def.name)
end

function ProgressionService.unlockExpert(player: Player, expertId: string): (boolean, string)
	local data = PawnDataService.getData(player)
	local def = ExpertsConfig.EXPERTS[expertId]
	if not data or not def then
		return false, "Especialista inválido."
	end
	if data.unlockedExperts[expertId] then
		return false, "Especialista já contratado."
	end
	if def.unlockCost > 0 and not PawnDataService.spendMoney(player, def.unlockCost) then
		return false, string.format("Dinheiro insuficiente ($%d).", def.unlockCost)
	end
	data.unlockedExperts[expertId] = true
	PawnDataService.sync(player)
	return true, string.format("Especialista desbloqueado: %s!", def.displayName)
end

function ProgressionService.Init()
	local buyUpgradeEvent = Remotes.getEvent("PawnBuyUpgrade")
	feedbackEvent = Remotes.getEvent("PawnFeedback")

	janitor:add(buyUpgradeEvent.OnServerEvent:Connect(function(player: Player, upgradeId: unknown)
		if not Validation.checkRateLimit(player, "PawnUpgrade", 4, 1) then
			return
		end
		if not Validation.isValidString(upgradeId, 40) then
			return
		end
		local ok, msg = ProgressionService.buyUpgrade(player, upgradeId :: string)
		sendFeedback(player, ok, msg)
	end))
end

function ProgressionService.Start()
	Logger.info(SCOPE, "ProgressionService iniciado.")
end

return ProgressionService
