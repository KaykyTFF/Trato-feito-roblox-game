--!strict

local RunService = game:GetService("RunService")

local IS_STUDIO = RunService:IsStudio()

local Environment = {
	IS_STUDIO = IS_STUDIO,
	ENV = IS_STUDIO and "dev" or "prod",
	DEBUG_LOGS_ENABLED = IS_STUDIO,
	SHOW_HITBOXES_DEFAULT = IS_STUDIO,
}

return table.freeze(Environment)
