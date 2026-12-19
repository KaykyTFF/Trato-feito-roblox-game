--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Constants = require(ReplicatedStorage.Shared.Config.Constants)

type RateBucket = {
	count: number,
	resetAt: number,
}

local Validation = {}

local bucketsByAction: { [string]: { [number]: RateBucket } } = {}

-- Valida se um valor é um número finito dentro do intervalo [minValue, maxValue].
function Validation.isValidNumber(value: unknown, minValue: number, maxValue: number): boolean
	if type(value) ~= "number" then
		return false
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return false
	end
	return value >= minValue and value <= maxValue
end

-- Valida se um valor é uma string não vazia com tamanho máximo.
function Validation.isValidString(value: unknown, maxLength: number): boolean
	return type(value) == "string" and #value > 0 and #value <= maxLength
end

-- Valida se a instância é um Model vivo com Humanoid.
function Validation.isValidTargetModel(value: unknown): boolean
	if typeof(value) ~= "Instance" or not (value :: Instance):IsA("Model") then
		return false
	end
	local humanoid = (value :: Model):FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Aplica rate limit por jogador e ação. Retorna true se a chamada é permitida.
function Validation.checkRateLimit(
	player: Player,
	actionKey: string,
	maxCalls: number?,
	windowSeconds: number?
): boolean
	local limit = maxCalls or Constants.DEFAULT_RATE_LIMIT_MAX_CALLS
	local window = windowSeconds or Constants.DEFAULT_RATE_LIMIT_WINDOW_SECONDS
	local now = os.clock()

	local actionMap = bucketsByAction[actionKey]
	if not actionMap then
		actionMap = {}
		bucketsByAction[actionKey] = actionMap
	end

	local bucket = actionMap[player.UserId]
	if not bucket or now >= bucket.resetAt then
		actionMap[player.UserId] = {
			count = 1,
			resetAt = now + window,
		}
		return true
	end

	if bucket.count >= limit then
		return false
	end

	bucket.count += 1
	return true
end

-- Limpa o histórico de rate limit quando um jogador sai.
function Validation.clearPlayer(userId: number)
	for _, actionMap in pairs(bucketsByAction) do
		actionMap[userId] = nil
	end
end

return Validation
