--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

export type HitCallback = (target: Model, hitPosition: Vector3, direction: Vector3) -> ()

local EFFECTS_FOLDER_NAME = "Effects"
local DEFAULT_SPEED = 75
local DEFAULT_RADIUS = 1.4
local DEFAULT_RANGE = 90

local ProjectileBehavior = {}

local function getEffectsFolder(): Folder
	local existing = Workspace:FindFirstChild(EFFECTS_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = EFFECTS_FOLDER_NAME
	folder.Parent = Workspace
	return folder
end

local function createProjectilePart(spell: SpellDefinition, origin: Vector3, radius: number): Part
	local part = Instance.new("Part")
	part.Name = "SpellProjectile_" .. spell.id
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
	part.Color = spell.color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = origin
	part.Parent = getEffectsFolder()
	return part
end

local function findHitTarget(part: BasePart, casterModel: Model): Model?
	local model = part:FindFirstAncestorOfClass("Model")
	if not model or model == casterModel then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return model
end

-- Dispara um projétil controlado 100% pelo servidor e chama onHit ao acertar um alvo.
function ProjectileBehavior.execute(
	casterModel: Model,
	origin: Vector3,
	direction: Vector3,
	spell: SpellDefinition,
	onHit: HitCallback
)
	local speed = spell.projectileSpeed or DEFAULT_SPEED
	local radius = spell.projectileRadius or DEFAULT_RADIUS
	local maxRange = spell.maxRange or DEFAULT_RANGE
	local unitDir = direction.Unit

	local projectile = createProjectilePart(spell, origin, radius)
	local traveled = 0
	local currentPos = origin
	local finished = false

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { casterModel, projectile }

	local conn: RBXScriptConnection? = nil
	local function stop()
		if finished then
			return
		end
		finished = true
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if projectile.Parent then
			projectile:Destroy()
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		if finished then
			return
		end

		local step = speed * dt
		local nextPos = currentPos + unitDir * step
		traveled += step
		projectile.Position = nextPos
		currentPos = nextPos

		local parts = Workspace:GetPartBoundsInRadius(currentPos, radius, overlapParams)
		for _, part in ipairs(parts) do
			local target = findHitTarget(part, casterModel)
			if target then
				stop()
				onHit(target, currentPos, unitDir)
				return
			end
		end

		if traveled >= maxRange then
			stop()
		end
	end)
end

return ProjectileBehavior
