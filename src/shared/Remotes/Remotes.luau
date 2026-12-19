--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local REMOTES_FOLDER_NAME = "Remotes"
local WAIT_TIMEOUT_SECONDS = 10

local Remotes = {}

local function getOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	if RunService:IsServer() then
		local folder = Instance.new("Folder")
		folder.Name = REMOTES_FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	end
	return ReplicatedStorage:WaitForChild(REMOTES_FOLDER_NAME, WAIT_TIMEOUT_SECONDS) :: Folder
end

-- Obtém ou cria (no servidor) um RemoteEvent pelo nome padronizado.
function Remotes.getEvent(name: string): RemoteEvent
	local folder = getOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		return event
	end
	local awaited = folder:WaitForChild(name, WAIT_TIMEOUT_SECONDS)
	assert(awaited and awaited:IsA("RemoteEvent"), string.format("RemoteEvent '%s' não encontrado", name))
	return awaited
end

-- Obtém ou cria (no servidor) uma RemoteFunction pelo nome padronizado.
function Remotes.getFunction(name: string): RemoteFunction
	local folder = getOrCreateFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	if RunService:IsServer() then
		local fn = Instance.new("RemoteFunction")
		fn.Name = name
		fn.Parent = folder
		return fn
	end
	local awaited = folder:WaitForChild(name, WAIT_TIMEOUT_SECONDS)
	assert(awaited and awaited:IsA("RemoteFunction"), string.format("RemoteFunction '%s' não encontrada", name))
	return awaited
end

return Remotes
