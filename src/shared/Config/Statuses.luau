--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type StatusDefinition = SpellTypes.StatusDefinition

local Statuses: { [SpellTypes.StatusId]: StatusDefinition } = {
	Burning = {
		id = "Burning",
		name = "Queimando",
		defaultDuration = 4.0,
		maxStacks = 3,
		tickInterval = 0.8,
		damagePerTickPerStack = 4,
		color = Color3.fromRGB(255, 110, 35),
	},

	Wet = {
		id = "Wet",
		name = "Molhado",
		defaultDuration = 6.0,
		maxStacks = 2,
		color = Color3.fromRGB(70, 175, 255),
	},

	Stunned = {
		id = "Stunned",
		name = "Atordoado",
		defaultDuration = 1.0,
		maxStacks = 1,
		preventsCasting = true,
		preventsMovement = true,
		color = Color3.fromRGB(255, 235, 80),
	},

	Obscured = {
		id = "Obscured",
		name = "Ofuscado",
		defaultDuration = 2.0,
		maxStacks = 1,
		accuracyMultiplier = 0.55,
		color = Color3.fromRGB(210, 220, 230),
	},
}

return table.freeze(Statuses)
