--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local HitboxUtil = require(ReplicatedStorage.Shared.Features.Mannequin.HitboxUtil)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local MannequinConfig = require(ReplicatedStorage.Shared.Features.Mannequin.MannequinConfig)

local SCOPE = "HitboxDebugController"

local HitboxDebugController = {
	Name = "HitboxDebugController",
}

local visible = Environment.SHOW_HITBOXES_DEFAULT

-- Define a visibilidade local de todas as hitboxes marcadas.
function HitboxDebugController.setAllVisible(state: boolean)
	visible = state
	for _, inst in ipairs(CollectionService:GetTagged(MannequinConfig.TAG)) do
		if inst:IsA("Model") then
			local hitbox = HitboxUtil.getHitbox(inst)
			if hitbox then
				hitbox.LocalTransparencyModifier = state and 0 or 1
				local outline = hitbox:FindFirstChild("HitboxOutline")
				if outline and outline:IsA("SelectionBox") then
					outline.Visible = state
				end
			end
		end
	end
end

-- Alterna a visibilidade local das hitboxes.
function HitboxDebugController.toggle()
	HitboxDebugController.setAllVisible(not visible)
end

function HitboxDebugController.Init()
	-- Ponto de extensão: vincular atalho de debug via InputContext / InputAction.
end

function HitboxDebugController.Start()
	Logger.info(SCOPE, "HitboxDebugController iniciado.")
end

return HitboxDebugController
