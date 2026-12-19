--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.Features.Combat.CombatConfig)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Types = require(ReplicatedStorage.Shared.Types.Types)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

local SCOPE = "CombatService"

local CombatService = {
	Name = "CombatService",
}

-- Aplica dano validado em um modelo alvo no servidor.
function CombatService.applyDamage(target: Model, damageInfo: Types.DamageInfo): boolean
	if not Validation.isValidTargetModel(target) then
		return false
	end

	local rawAmount = damageInfo.amount or CombatConfig.DEFAULT_DAMAGE
	if not Validation.isValidNumber(rawAmount, CombatConfig.MIN_DAMAGE_PER_HIT, CombatConfig.MAX_DAMAGE_PER_HIT) then
		Logger.warn(SCOPE, string.format("Quantidade de dano inválida ignorada: %s", tostring(rawAmount)))
		return false
	end

	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end

	humanoid:TakeDamage(rawAmount)
	return true
end

function CombatService.Init()
	-- Ponto de extensão: conectar Remotes de combate e validação de rate limit.
end

function CombatService.Start()
	Logger.info(SCOPE, "CombatService iniciado.")
end

return CombatService
