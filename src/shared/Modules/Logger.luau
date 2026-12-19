--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)

local SIDE_LABEL = RunService:IsServer() and "SERVER" or "CLIENT"

local Logger = {}

local function formatMessage(level: string, scope: string, message: string): string
	return string.format("[%s][%s][%s] %s", SIDE_LABEL, string.upper(level), scope, message)
end

-- Registra mensagem informativa (exibida apenas quando DEBUG_LOGS_ENABLED estiver ativo).
function Logger.info(scope: string, message: string)
	if not Environment.DEBUG_LOGS_ENABLED then
		return
	end
	print(formatMessage("info", scope, message))
end

-- Registra aviso.
function Logger.warn(scope: string, message: string)
	warn(formatMessage("warn", scope, message))
end

-- Registra erro sem interromper o fluxo do chamador.
function Logger.error(scope: string, message: string)
	warn(formatMessage("error", scope, message))
end

return Logger
