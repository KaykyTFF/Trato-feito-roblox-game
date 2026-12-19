--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local HitboxUtil = require(ReplicatedStorage.Shared.Features.Mannequin.HitboxUtil)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local MannequinConfig = require(ReplicatedStorage.Shared.Features.Mannequin.MannequinConfig)

local SCOPE = "MannequinService"

local MannequinService = {
	Name = "MannequinService",
}

local rootJanitor = Janitor.new()
local trackedJanitors: { [Model]: Janitor.Janitor } = {}

local function updateHitboxVisibility(model: Model)
	local hitbox = HitboxUtil.getHitbox(model)
	if not hitbox then
		return
	end
	local outline = hitbox:FindFirstChild("HitboxOutline")
	local show = model:GetAttribute("ShowHitbox")
	if show == nil then
		show = Environment.SHOW_HITBOXES_DEFAULT
	end
	hitbox.Transparency = show and MannequinConfig.DEFAULT_HITBOX_TRANSPARENCY or 1
	if outline and outline:IsA("SelectionBox") then
		outline.Visible = show
	end
end

local function setupMannequin(model: Model)
	if trackedJanitors[model] then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hitbox = HitboxUtil.getHitbox(model)
	if not humanoid or not hitbox then
		Logger.warn(SCOPE, string.format("Modelo '%s' marcado como Mannequin sem Humanoid ou Hitbox.", model:GetFullName()))
		return
	end

	local modelJanitor = Janitor.new()
	local lastHealth = humanoid.Health
	local outline = hitbox:FindFirstChild("HitboxOutline") :: SelectionBox?

	modelJanitor:add(model:GetAttributeChangedSignal("ShowHitbox"):Connect(function()
		updateHitboxVisibility(model)
	end))

	modelJanitor:add(humanoid.HealthChanged:Connect(function(newHealth)
		if newHealth < lastHealth then
			hitbox.Color = MannequinConfig.HIT_FLASH_COLOR
			if outline then
				outline.Color3 = MannequinConfig.HIT_FLASH_COLOR
			end
			if model:GetAttribute("ShowHitbox") ~= false then
				hitbox.Transparency = MannequinConfig.FLASH_HITBOX_TRANSPARENCY
			end
			task.delay(MannequinConfig.HIT_FLASH_DURATION_SECONDS, function()
				if hitbox.Parent then
					hitbox.Color = MannequinConfig.DEFAULT_HITBOX_COLOR
					if outline then
						outline.Color3 = MannequinConfig.DEFAULT_HITBOX_COLOR
					end
					updateHitboxVisibility(model)
				end
			end)
		end
		lastHealth = newHealth
	end))

	updateHitboxVisibility(model)
	trackedJanitors[model] = modelJanitor
	Logger.info(SCOPE, string.format("Mannequin registrado: %s", model:GetFullName()))
end

local function teardownMannequin(model: Model)
	local modelJanitor = trackedJanitors[model]
	if not modelJanitor then
		return
	end
	modelJanitor:destroy()
	trackedJanitors[model] = nil
end

function MannequinService.Init()
	local tag = MannequinConfig.TAG
	rootJanitor:add(CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
		if inst:IsA("Model") then
			setupMannequin(inst)
		end
	end))
	rootJanitor:add(CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
		if inst:IsA("Model") then
			teardownMannequin(inst)
		end
	end))
end

function MannequinService.Start()
	for _, inst in ipairs(CollectionService:GetTagged(MannequinConfig.TAG)) do
		if inst:IsA("Model") then
			setupMannequin(inst)
		end
	end
end

return MannequinService
