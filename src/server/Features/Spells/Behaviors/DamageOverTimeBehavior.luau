--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

export type HitCallback = (target: Model, hitPosition: Vector3, direction: Vector3) -> ()
export type StrikeVisualCallback = (cloudPos: Vector3, strikePos: Vector3) -> ()

local EFFECTS_FOLDER_NAME = "Effects"
local DEFAULT_RADIUS = 14
local DEFAULT_DURATION = 4.5
local DEFAULT_TICK_INTERVAL = 0.75

local DamageOverTimeBehavior = {}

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

local function createCloudPart(center: Vector3, radius: number, color: Color3, isStormCloud: boolean): Part
	local cloud = Instance.new("Part")
	cloud.Name = isStormCloud and "StormCloud" or "SpellDoTCloud"
	cloud.Shape = Enum.PartType.Ball
	cloud.Size = isStormCloud
		and Vector3.new(radius * 1.9, radius * 0.55, radius * 1.9)
		or Vector3.new(radius * 2, radius * 1.1, radius * 2)
	cloud.Position = center
	cloud.Color = isStormCloud and Color3.fromRGB(48, 56, 72) or color
	cloud.Material = Enum.Material.SmoothPlastic
	cloud.Transparency = isStormCloud and 0.18 or 0.58
	cloud.Anchored = true
	cloud.CanCollide = false
	cloud.CanQuery = false
	cloud.CanTouch = false
	cloud.CastShadow = isStormCloud
	cloud.Parent = getEffectsFolder()
	return cloud
end

-- Cria uma nuvem/zona de dano contínuo (Vapor no chão ou Tempestade flutuando no céu).
function DamageOverTimeBehavior.execute(
	casterModel: Model,
	center: Vector3,
	spell: SpellDefinition,
	onHit: HitCallback,
	onStrikeVisual: StrikeVisualCallback?
)
	local radius = spell.areaRadius or DEFAULT_RADIUS
	local duration = spell.areaDuration or DEFAULT_DURATION
	local tickInterval = spell.tickInterval or DEFAULT_TICK_INTERVAL
	local isStormCloud = spell.cloudHeight ~= nil and spell.cloudHeight > 0
	local cloudCenter = isStormCloud and (center + Vector3.new(0, spell.cloudHeight :: number, 0)) or center

	local cloud = createCloudPart(cloudCenter, radius, spell.color, isStormCloud)
	local elapsed = 0
	local tickAccumulator = tickInterval -- Primeiro tick imediato

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { casterModel, cloud }

	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
		if cloud.Parent then
			cloud:Destroy()
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		tickAccumulator += dt

		if tickAccumulator >= tickInterval then
			tickAccumulator -= tickInterval

			if isStormCloud and onStrikeVisual then
				local angle = math.random() * math.pi * 2
				local dist = math.random() * (radius * 0.65)
				local strikePos = center + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				onStrikeVisual(cloudCenter, strikePos)
			end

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
						if isStormCloud and onStrikeVisual then
							onStrikeVisual(cloudCenter, hitPos)
						end
						onHit(model, hitPos, Vector3.new(0, 1, 0))
					end
				end
			end
		end

		if elapsed >= duration then
			stop()
		end
	end)
end

return DamageOverTimeBehavior
