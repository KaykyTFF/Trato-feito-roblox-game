--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local SpellMixer = require(ReplicatedStorage.Shared.Features.Spells.SpellMixer)
local Spells = require(ReplicatedStorage.Shared.Config.Spells)

local SpellInputController = require(script.Parent.SpellInputController)

local SCOPE = "SpellGuiController"
local BASE_SPELL_IDS = { "Fire", "Water", "Lightning" }

local SpellGuiController = {
	Name = "SpellGuiController",
}

local janitor = Janitor.new()
local slotA: string? = nil
local slotB: string? = nil

local function makeButton(parent: Instance, name: string, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Text = text
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = color
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.AutoButtonColor = true
	btn.BorderSizePixel = 0
	btn.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = btn

	return btn
end

local function buildGui(playerGui: PlayerGui)
	local existing = playerGui:FindFirstChild("SpellHud")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SpellHud"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui
	janitor:add(screenGui)

	local panel = Instance.new("Frame")
	panel.Name = "BottomPanel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -18)
	panel.Size = UDim2.new(0, 440, 0, 138)
	panel.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
	panel.BackgroundTransparency = 0.15
	panel.BorderSizePixel = 0
	panel.Parent = screenGui

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 10)
	panelCorner.Parent = panel

	-- Barra de Mana
	local manaBg = Instance.new("Frame")
	manaBg.Name = "ManaBarBg"
	manaBg.Position = UDim2.new(0, 14, 0, 12)
	manaBg.Size = UDim2.new(1, -28, 0, 18)
	manaBg.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
	manaBg.BorderSizePixel = 0
	manaBg.Parent = panel

	local manaBgCorner = Instance.new("UICorner")
	manaBgCorner.CornerRadius = UDim.new(0, 6)
	manaBgCorner.Parent = manaBg

	local manaFill = Instance.new("Frame")
	manaFill.Name = "ManaBarFill"
	manaFill.Size = UDim2.new(1, 0, 1, 0)
	manaFill.BackgroundColor3 = Color3.fromRGB(65, 165, 255)
	manaFill.BorderSizePixel = 0
	manaFill.Parent = manaBg

	local manaFillCorner = Instance.new("UICorner")
	manaFillCorner.CornerRadius = UDim.new(0, 6)
	manaFillCorner.Parent = manaFill

	local manaLabel = Instance.new("TextLabel")
	manaLabel.Name = "ManaLabel"
	manaLabel.BackgroundTransparency = 1
	manaLabel.Size = UDim2.new(1, 0, 1, 0)
	manaLabel.Font = Enum.Font.GothamBold
	manaLabel.TextSize = 12
	manaLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	manaLabel.Text = "Mana: 100 / 100"
	manaLabel.Parent = manaBg

	-- Status / Feedback
	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "StatusLabel"
	statusLabel.BackgroundTransparency = 1
	statusLabel.Position = UDim2.new(0, 14, 0, 34)
	statusLabel.Size = UDim2.new(1, -28, 0, 20)
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 13
	statusLabel.TextColor3 = Color3.fromRGB(235, 235, 245)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Text = "Ativa: Fogo  |  Slots: [ - ] + [ - ]"
	statusLabel.Parent = panel

	local function refreshStatus(extraMessage: string?)
		local activeDef = Spells[SpellInputController.getSelectedSpell()]
		local activeName = activeDef and activeDef.name or SpellInputController.getSelectedSpell()
		local nameA = slotA and Spells[slotA] and Spells[slotA].name or "-"
		local nameB = slotB and Spells[slotB] and Spells[slotB].name or "-"
		local text = string.format("Ativa: %s  |  Slots: [%s] + [%s]", activeName, nameA, nameB)
		if extraMessage and extraMessage ~= "" then
			text = extraMessage
		end
		statusLabel.Text = text
	end

	-- Botões das 3 magias base (clique normal: seleciona para lançar E preenche slot de mistura)
	for i, spellId in ipairs(BASE_SPELL_IDS) do
		local def = Spells[spellId]
		local btn = makeButton(
			panel,
			"SpellBtn_" .. spellId,
			string.format("[%d] %s", i, def.name),
			UDim2.new(0, 130, 0, 36),
			UDim2.new(0, 14 + (i - 1) * 141, 0, 58),
			def.color
		)
		janitor:add(btn.Activated:Connect(function()
			SpellInputController.setSelectedSpell(spellId)
			if not slotA then
				slotA = spellId
			elseif not slotB then
				slotB = spellId
			else
				slotA = slotB
				slotB = spellId
			end
			refreshStatus(nil)
		end))
	end

	-- Botão Misturar e Botão Limpar
	local mixBtn = makeButton(
		panel,
		"MixButton",
		"Misturar",
		UDim2.new(0, 272, 0, 30),
		UDim2.new(0, 14, 0, 100),
		Color3.fromRGB(130, 85, 225)
	)
	local clearBtn = makeButton(
		panel,
		"ClearButton",
		"Limpar",
		UDim2.new(0, 130, 0, 30),
		UDim2.new(0, 296, 0, 100),
		Color3.fromRGB(70, 70, 84)
	)

	janitor:add(mixBtn.Activated:Connect(function()
		if not slotA or not slotB then
			refreshStatus("Escolha 2 magias base primeiro.")
			return
		end
		local result, err = SpellMixer.resolve(slotA, slotB, nil)
		if not result then
			refreshStatus(err or "Receita inválida.")
			return
		end
		SpellInputController.requestMix(slotA, slotB)
		SpellInputController.setSelectedSpell(result.id)
		refreshStatus(string.format("Mistura ativa: %s (%d mana, %.1fs)", result.name, result.manaCost, result.cooldown))
	end))

	janitor:add(clearBtn.Activated:Connect(function()
		slotA = nil
		slotB = nil
		SpellInputController.setSelectedSpell("Fire")
		refreshStatus(nil)
	end))

	SpellInputController.setSelectionCallback(function()
		refreshStatus(nil)
	end)

	-- Listeners dos Remotes
	local manaEvent = Remotes.getEvent("ManaUpdated")
	janitor:add(manaEvent.OnClientEvent:Connect(function(current: number, maxVal: number)
		local ratio = maxVal > 0 and math.clamp(current / maxVal, 0, 1) or 0
		manaFill.Size = UDim2.new(ratio, 0, 1, 0)
		manaLabel.Text = string.format("Mana: %d / %d", math.floor(current + 0.5), math.floor(maxVal + 0.5))
	end))

	local feedbackEvent = Remotes.getEvent("SpellFeedback")
	janitor:add(feedbackEvent.OnClientEvent:Connect(function(ok: boolean, message: string)
		statusLabel.TextColor3 = ok and Color3.fromRGB(165, 255, 190) or Color3.fromRGB(255, 155, 145)
		refreshStatus(message)
		task.delay(1.8, function()
			if statusLabel.Parent then
				statusLabel.TextColor3 = Color3.fromRGB(235, 235, 245)
				refreshStatus(nil)
			end
		end)
	end))

	refreshStatus(nil)
end

function SpellGuiController.Init()
	-- Construção feita em Start para garantir PlayerGui pronto.
end

function SpellGuiController.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	buildGui(playerGui)
	Logger.info(SCOPE, "SpellGuiController iniciado.")
end

return SpellGuiController
