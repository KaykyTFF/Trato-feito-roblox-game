--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

export type HitCallback = (target: Model, hitPosition: Vector3, direction: Vector3) -> ()
export type BeamVisualCallback = (origin: Vector3, endPos: Vector3) -> ()

local DEFAULT_RANGE = 110
local DEFAULT_WIDTH = 0.8

local BeamBehavior = {}

local function findHitTarget(inst: Instance, casterModel: Model): Model?
	local model = inst:FindFirstAncestorOfClass("Model")
	if not model or model == casterModel then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return model
end

-- Dispara um feixe de energia instantâneo autoritativo no servidor (Raycast/Spherecast).
function BeamBehavior.execute(
	casterModel: Model,
	origin: Vector3,
	direction: Vector3,
	spell: SpellDefinition,
	onHit: HitCallback,
	onVisual: BeamVisualCallback?
)
	local maxRange = spell.maxRange or DEFAULT_RANGE
	local beamWidth = spell.beamWidth or DEFAULT_WIDTH
	local unitDir = direction.Unit

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { casterModel }

	-- Spherecast dá uma largura justa ao feixe sem depender de pixel-perfect.
	local hitResult = Workspace:Spherecast(origin, beamWidth * 0.55, unitDir * maxRange, rayParams)
	local endPos = hitResult and hitResult.Position or (origin + unitDir * maxRange)

	if onVisual then
		onVisual(origin, endPos)
	end

	if hitResult and hitResult.Instance then
		local target = findHitTarget(hitResult.Instance, casterModel)
		if target then
			onHit(target, endPos, unitDir)
		end
	end
end

return BeamBehavior
