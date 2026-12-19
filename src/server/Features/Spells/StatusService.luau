--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)
local Statuses = require(ReplicatedStorage.Shared.Config.Statuses)

local HealthService = require(script.Parent.HealthService)
local SpellService = require(script.Parent.SpellService)

type StatusId = SpellTypes.StatusId
type SpellDefinition = SpellTypes.SpellDefinition

type ActiveStatus = {
	statusId: StatusId,
	expiresAt: number,
	stacks: number,
	tickAccumulator: number,
}

type SavedMovement = {
	walkSpeed: number,
	jumpPower: number,
	jumpHeight: number,
}

local SCOPE = "StatusService"

local StatusService = {
	Name = "StatusService",
}

local janitor = Janitor.new()
local activeByModel: { [Model]: { [StatusId]: ActiveStatus } } = {}
local savedMovementByModel: { [Model]: SavedMovement } = {}
local statusChangedEvent: RemoteEvent? = nil

local function getOrCreateMap(model: Model): { [StatusId]: ActiveStatus }
	local map = activeByModel[model]
	if not map then
		map = {}
		activeByModel[model] = map
	end
	return map
end

local function notifyStatus(model: Model, statusId: StatusId, stacks: number, duration: number)
	if statusChangedEvent then
		statusChangedEvent:FireAllClients(model, statusId, stacks, duration)
	end
end

local function setStunState(model: Model, stunned: boolean)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if stunned then
		if not savedMovementByModel[model] then
			savedMovementByModel[model] = {
				walkSpeed = humanoid.WalkSpeed,
				jumpPower = humanoid.JumpPower,
				jumpHeight = humanoid.JumpHeight,
			}
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		local saved = savedMovementByModel[model]
		if saved then
			humanoid.WalkSpeed = saved.walkSpeed
			humanoid.JumpPower = saved.jumpPower
			humanoid.JumpHeight = saved.jumpHeight
			savedMovementByModel[model] = nil
		end
	end
end

-- Remove um status de um modelo e restaura estado se necessário.
function StatusService.removeStatus(model: Model, statusId: StatusId)
	local map = activeByModel[model]
	if not map or not map[statusId] then
		return
	end
	map[statusId] = nil
	if statusId == "Stunned" then
		setStunState(model, false)
	end
	notifyStatus(model, statusId, 0, 0)
	if next(map) == nil then
		activeByModel[model] = nil
	end
end

-- Verifica se o modelo possui um status ativo.
function StatusService.hasStatus(model: Model, statusId: StatusId): boolean
	local map = activeByModel[model]
	local entry = map and map[statusId]
	return entry ~= nil and os.clock() < entry.expiresAt
end

-- Retorna o multiplicador de precisão do modelo (1.0 = normal).
function StatusService.getAccuracyMultiplier(model: Model): number
	local map = activeByModel[model]
	if not map then
		return 1.0
	end
	local multiplier = 1.0
	for statusId in pairs(map) do
		local def = Statuses[statusId]
		if def and def.accuracyMultiplier then
			multiplier = math.min(multiplier, def.accuracyMultiplier)
		end
	end
	return multiplier
end

-- Aplica um status respeitando empilhamento, duração e reações entre elementos.
function StatusService.applyStatus(model: Model, statusId: StatusId, duration: number?, stacksToAdd: number?)
	local def = Statuses[statusId]
	if not def or not model.Parent then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Reações básicas: Água apaga Fogo; Fogo seca Água.
	if statusId == "Wet" and StatusService.hasStatus(model, "Burning") then
		StatusService.removeStatus(model, "Burning")
		Logger.info(SCOPE, string.format("Reação: Água apagou Queimadura em %s", model.Name))
	elseif statusId == "Burning" and StatusService.hasStatus(model, "Wet") then
		StatusService.removeStatus(model, "Wet")
		Logger.info(SCOPE, string.format("Reação: Fogo evaporou Molhado em %s", model.Name))
		return
	end

	local map = getOrCreateMap(model)
	local finalDuration = duration or def.defaultDuration
	local addStacks = stacksToAdd or 1
	local existing = map[statusId]

	if existing then
		existing.stacks = math.min(def.maxStacks, existing.stacks + addStacks)
		existing.expiresAt = math.max(existing.expiresAt, os.clock() + finalDuration)
		notifyStatus(model, statusId, existing.stacks, finalDuration)
	else
		map[statusId] = {
			statusId = statusId,
			expiresAt = os.clock() + finalDuration,
			stacks = math.min(def.maxStacks, addStacks),
			tickAccumulator = 0,
		}
		if statusId == "Stunned" then
			setStunState(model, true)
		end
		notifyStatus(model, statusId, map[statusId].stacks, finalDuration)
	end
end

-- Aplica todos os status e reações de uma magia no alvo atingido.
function StatusService.applySpellStatuses(target: Model, spell: SpellDefinition, hitPos: Vector3)
	-- Reação especial orientada a dados: Tempestade em alvo Molhado causa dano extra + atordoamento.
	if StatusService.hasStatus(target, "Wet") then
		if spell.bonusDamageIfWet and spell.bonusDamageIfWet > 0 then
			HealthService.applyDamage(target, spell.bonusDamageIfWet, nil, hitPos)
			Logger.info(SCOPE, string.format("Reação Molhado+%s: +%d dano em %s", spell.id, spell.bonusDamageIfWet, target.Name))
		end
		if spell.bonusStunIfWetDuration and spell.bonusStunIfWetDuration > 0 then
			StatusService.applyStatus(target, "Stunned", spell.bonusStunIfWetDuration, 1)
		end
	end

	for _, app in ipairs(spell.statuses) do
		if math.random() <= app.chance then
			StatusService.applyStatus(target, app.statusId, app.duration, app.stacks)
		end
	end
end

function StatusService.Init()
	statusChangedEvent = Remotes.getEvent("StatusChanged")

	SpellService.setStatusHooks(
		StatusService.applySpellStatuses,
		function(model: Model)
			return StatusService.hasStatus(model, "Stunned")
		end,
		StatusService.getAccuracyMultiplier
	)
end

function StatusService.Start()
	janitor:add(RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for model, map in pairs(activeByModel) do
			if not model.Parent then
				activeByModel[model] = nil
				savedMovementByModel[model] = nil
			else
				for statusId, entry in pairs(map) do
					if now >= entry.expiresAt then
						StatusService.removeStatus(model, statusId)
					else
						local def = Statuses[statusId]
						if def and def.tickInterval and def.damagePerTickPerStack then
							entry.tickAccumulator += dt
							if entry.tickAccumulator >= def.tickInterval then
								entry.tickAccumulator -= def.tickInterval
								HealthService.applyDamage(model, def.damagePerTickPerStack * entry.stacks, nil, nil)
							end
						end
					end
				end
			end
		end
	end))

	Logger.info(SCOPE, "StatusService iniciado.")
end

return StatusService
