--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatService = require(script.Parent.Parent.Combat.CombatService)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)

local SCOPE = "HealthService"

local HealthService = {
	Name = "HealthService",
}

-- Aplica dano centralizado em jogadores e manequins (reaproveita validação de CombatService).
function HealthService.applyDamage(
	target: Model,
	amount: number,
	attacker: Instance?,
	hitPosition: Vector3?
): boolean
	return CombatService.applyDamage(target, {
		amount = amount,
		attacker = attacker,
		hitPosition = hitPosition,
	})
end

-- Aplica empurrão físico (knockback) se o alvo não estiver ancorado.
function HealthService.applyKnockback(target: Model, direction: Vector3, force: number)
	if force <= 0 then
		return
	end
	local hrp = target:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") or hrp.Anchored then
		return
	end
	local flatDir = Vector3.new(direction.X, 0.25, direction.Z)
	if flatDir.Magnitude < 0.01 then
		return
	end
	hrp.AssemblyLinearVelocity = flatDir.Unit * force
end

-- Levanta o alvo verticalmente (ex.: nuvem de Vapor).
function HealthService.applyLift(target: Model, upwardVelocity: number)
	if upwardVelocity <= 0 then
		return
	end
	local hrp = target:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") or hrp.Anchored then
		return
	end
	local current = hrp.AssemblyLinearVelocity
	hrp.AssemblyLinearVelocity = Vector3.new(current.X, math.max(current.Y, upwardVelocity), current.Z)
end

function HealthService.Init()
	-- Pronto para hooks futuros (escudos, imunidade, abate).
end

function HealthService.Start()
	Logger.info(SCOPE, "HealthService iniciado.")
end

return HealthService
