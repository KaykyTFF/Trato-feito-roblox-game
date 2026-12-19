--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

local SCOPE = "SpellInputController"
local MAX_AIM_DISTANCE = 250

local SpellInputController = {
	Name = "SpellInputController",
}

local janitor = Janitor.new()
local selectedSpellId = "Fire"
local castEvent: RemoteEvent? = nil
local mixEvent: RemoteEvent? = nil
local onSelectionChanged: ((string) -> ())? = nil

-- Define a magia ativa que será enviada ao servidor no próximo lançamento.
function SpellInputController.setSelectedSpell(spellId: string)
	selectedSpellId = spellId
	if onSelectionChanged then
		onSelectionChanged(spellId)
	end
end

function SpellInputController.getSelectedSpell(): string
	return selectedSpellId
end

function SpellInputController.setSelectionCallback(cb: (string) -> ())
	onSelectionChanged = cb
end

-- Envia pedido de mistura ao servidor (validação autoritativa no servidor).
function SpellInputController.requestMix(idA: string, idB: string)
	if mixEvent then
		mixEvent:FireServer(idA, idB)
	end
end

-- Calcula a direção do personagem até a mira do cursor e solicita lançamento ao servidor.
function SpellInputController.castAtCursor()
	if not castEvent then
		return
	end
	local player = Players.LocalPlayer
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not hrp or not hrp:IsA("BasePart") or not camera then
		return
	end

	local mousePos = UserInputService:GetMouseLocation()
	local unitRay = camera:ViewportPointToRay(mousePos.X, mousePos.Y)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }

	local hit = Workspace:Raycast(unitRay.Origin, unitRay.Direction * MAX_AIM_DISTANCE, rayParams)
	local targetPos = hit and hit.Position or (unitRay.Origin + unitRay.Direction * MAX_AIM_DISTANCE)
	local direction = targetPos - hrp.Position
	if direction.Magnitude < 0.01 then
		direction = hrp.CFrame.LookVector
	end

	castEvent:FireServer(selectedSpellId, direction.Unit)
end

function SpellInputController.Init()
	castEvent = Remotes.getEvent("CastSpell")
	mixEvent = Remotes.getEvent("MixSpell")

	janitor:add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			SpellInputController.castAtCursor()
		elseif input.KeyCode == Enum.KeyCode.One then
			SpellInputController.setSelectedSpell("Fire")
		elseif input.KeyCode == Enum.KeyCode.Two then
			SpellInputController.setSelectedSpell("Water")
		elseif input.KeyCode == Enum.KeyCode.Three then
			SpellInputController.setSelectedSpell("Lightning")
		end
	end))
end

function SpellInputController.Start()
	Logger.info(SCOPE, "SpellInputController iniciado (clique para lançar; 1/2/3 para selecionar base).")
end

return SpellInputController
