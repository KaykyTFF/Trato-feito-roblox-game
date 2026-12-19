--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

export type HitCallback = (target: Model, hitPosition: Vector3, direction: Vector3) -> ()
export type ShouldStopCallback = () -> boolean

local DEFAULT_DURATION = 2.4
local DEFAULT_TICK_INTERVAL = 0.22
local DEFAULT_LENGTH = 22
local DEFAULT_WIDTH = 4.2

local FlamethrowerBehavior = {}

local function getHandOrigin(casterModel: Model): (Vector3, Vector3)
	local hand = casterModel:FindFirstChild("RightHand") or casterModel:FindFirstChild("Right Arm")
	local hrp = casterModel:FindFirstChild("HumanoidRootPart")
	local lookDir = (hrp and hrp:IsA("BasePart")) and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)

	if hand and hand:IsA("BasePart") then
		return hand.Position + lookDir * 0.6, lookDir
	end
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position + lookDir * 2.0, lookDir
	end
	return casterModel:GetPivot().Position, lookDir
end

-- Mantém um jato contínuo saindo da mão direita do personagem por channelDuration segundos.
function FlamethrowerBehavior.execute(
	casterModel: Model,
	spell: SpellDefinition,
	onHit: HitCallback,
	shouldStop: ShouldStopCallback?
)
	local duration = spell.channelDuration or DEFAULT_DURATION
	local tickInterval = spell.tickInterval or DEFAULT_TICK_INTERVAL
	local length = spell.streamLength or DEFAULT_LENGTH
	local width = spell.streamWidth or DEFAULT_WIDTH

	local elapsed = 0
	local tickAccumulator = tickInterval -- Primeiro tick imediato

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { casterModel }

	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		if not casterModel.Parent then
			stop()
			return
		end
		local humanoid = casterModel:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			stop()
			return
		end
		if shouldStop and shouldStop() then
			stop()
			return
		end

		elapsed += dt
		tickAccumulator += dt

		if tickAccumulator >= tickInterval then
			tickAccumulator -= tickInterval
			local origin, lookDir = getHandOrigin(casterModel)
			local boxCF = CFrame.lookAt(origin + lookDir * (length * 0.5), origin + lookDir * length)
			local boxSize = Vector3.new(width, width, length)

			local parts = Workspace:GetPartBoundsInBox(boxCF, boxSize, overlapParams)
			local hitModels: { [Model]: boolean } = {}

			for _, part in ipairs(parts) do
				local model = part:FindFirstAncestorOfClass("Model")
				if model and model ~= casterModel and not hitModels[model] then
					local targetHum = model:FindFirstChildOfClass("Humanoid")
					if targetHum and targetHum.Health > 0 then
						hitModels[model] = true
						local hrp = model:FindFirstChild("HumanoidRootPart")
						local hitPos = (hrp and hrp:IsA("BasePart")) and hrp.Position or model:GetPivot().Position
						onHit(model, hitPos, lookDir)
					end
				end
			end
		end

		if elapsed >= duration then
			stop()
		end
	end)
end

return FlamethrowerBehavior
