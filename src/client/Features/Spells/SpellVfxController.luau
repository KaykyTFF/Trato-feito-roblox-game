--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)
local Statuses = require(ReplicatedStorage.Shared.Config.Statuses)

local SCOPE = "SpellVfxController"

local SpellVfxController = {
	Name = "SpellVfxController",
}

local janitor = Janitor.new()
local statusHighlights: { [Model]: Highlight } = {}

local function getEffectsFolder(): Folder
	local existing = Workspace:FindFirstChild("Effects")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = Workspace
	return folder
end

local function spawnBurst(position: Vector3, color: Color3, startSize: number, endSize: number, duration: number)
	local part = Instance.new("Part")
	part.Name = "SpellVfxBurst"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(startSize, startSize, startSize)
	part.Position = position
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Transparency = 0.25
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = getEffectsFolder()

	local tween = TweenService:Create(part, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endSize, endSize, endSize),
		Transparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		if part.Parent then
			part:Destroy()
		end
	end)
end

local function handleSpellEffect(kind: string, _spellId: string, position: Vector3, color: Color3)
	if kind == "Cast" then
		spawnBurst(position, color, 1.0, 3.2, 0.22)
	elseif kind == "Hit" then
		spawnBurst(position, color, 1.4, 5.5, 0.3)
	end
end

local function handleStatusChanged(model: Model, statusId: SpellTypes.StatusId, stacks: number, _duration: number)
	if not model or not model.Parent then
		return
	end
	if stacks <= 0 then
		local existing = statusHighlights[model]
		if existing then
			existing:Destroy()
			statusHighlights[model] = nil
		end
		return
	end

	local def = Statuses[statusId]
	if not def then
		return
	end

	local hl = statusHighlights[model]
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = "StatusHighlight"
		hl.FillTransparency = 0.72
		hl.OutlineTransparency = 0.2
		hl.Parent = model
		statusHighlights[model] = hl
	end
	hl.FillColor = def.color
	hl.OutlineColor = def.color
end

function SpellVfxController.Init()
	local effectEvent = Remotes.getEvent("SpellEffect")
	local statusEvent = Remotes.getEvent("StatusChanged")

	janitor:add(effectEvent.OnClientEvent:Connect(handleSpellEffect))
	janitor:add(statusEvent.OnClientEvent:Connect(handleStatusChanged))
end

function SpellVfxController.Start()
	Logger.info(SCOPE, "SpellVfxController iniciado.")
end

return SpellVfxController
