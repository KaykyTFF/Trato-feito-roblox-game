--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

export type HitCallback = (target: Model, hitPosition: Vector3, direction: Vector3) -> ()

local EFFECTS_FOLDER_NAME = "Effects"
local DEFAULT_RADIUS = 14
local DEFAULT_DURATION = 0.8

local AreaBehavior = {}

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

local function spawnVisualSphere(center: Vector3, radius: number, color: Color3, duration: number)
	local sphere = Instance.new("Part")
	sphere.Name = "SpellAreaVisual"
	sphere.Shape = Enum.PartType.Ball
	sphere.Size = Vector3.new(radius * 2, radius * 2, radius * 2)
	sphere.Position = center
	sphere.Color = color
	sphere.Material = Enum.Material.ForceField
	sphere.Transparency = 0.55
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.CanQuery = false
	sphere.CanTouch = false
	sphere.CastShadow = false
	sphere.Parent = getEffectsFolder()

	task.delay(duration, function()
		if sphere.Parent then
			sphere:Destroy()
		end
	end)
end

-- Executa um ataque instantâneo em área ao redor do ponto de impacto/alcance.
function AreaBehavior.execute(
	casterModel: Model,
	center: Vector3,
	spell: SpellDefinition,
	onHit: HitCallback
)
	local radius = spell.areaRadius or DEFAULT_RADIUS
	local visualDuration = spell.areaDuration or DEFAULT_DURATION
	spawnVisualSphere(center, radius, spell.color, visualDuration)

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { casterModel }

	local parts = Workspace:GetPartBoundsInRadius(center, radius, overlapParams)
	local hitModels: { [Model]: boolean } = {}

	for _, part in ipairs(parts) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and model ~= casterModel and not hitModels[model] then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid and humanoid.Health > 0 then
				hitModels[model] = true
				local hrp = model:FindFirstChild("HumanoidRootPart")
				local hitPos = (hrp and hrp:IsA("BasePart")) and hrp.Position or model:GetPivot().Position
				local pushDir = hitPos - center
				if pushDir.Magnitude < 0.01 then
					pushDir = Vector3.new(0, 1, 0)
				end
				onHit(model, hitPos, pushDir.Unit)
			end
		end
	end
end

return AreaBehavior
