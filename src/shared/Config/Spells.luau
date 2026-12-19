--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

local Spells: { [string]: SpellDefinition } = {
	-- MAGIAS BASE (desbloqueadas por padrão para teste)
	Fire = {
		id = "Fire",
		name = "Fogo",
		elements = { "Fire" },
		isMixed = false,
		unlockedByDefault = true,
		manaCost = 18,
		cooldown = 3.0,
		castTime = 0.1,
		damage = 5,
		behavior = "Flamethrower",
		color = Color3.fromRGB(255, 105, 40),
		channelDuration = 2.4,
		tickInterval = 0.22,
		streamLength = 22,
		streamWidth = 4.2,
		statuses = {
			{
				statusId = "Burning",
				chance = 0.65,
				duration = 4.0,
				stacks = 1,
			},
		},
	},

	Water = {
		id = "Water",
		name = "Água",
		elements = { "Water" },
		isMixed = false,
		unlockedByDefault = true,
		manaCost = 12,
		cooldown = 1.2,
		castTime = 0.1,
		damage = 10,
		behavior = "Projectile",
		color = Color3.fromRGB(65, 165, 255),
		projectileSpeed = 70,
		projectileRadius = 1.8,
		maxRange = 80,
		knockbackForce = 45,
		statuses = {
			{
				statusId = "Wet",
				chance = 1.0,
				duration = 6.0,
				stacks = 1,
			},
		},
	},

	Lightning = {
		id = "Lightning",
		name = "Raio",
		elements = { "Lightning" },
		isMixed = false,
		unlockedByDefault = true,
		manaCost = 18,
		cooldown = 1.8,
		castTime = 0.1,
		damage = 18,
		behavior = "Beam",
		color = Color3.fromRGB(255, 235, 85),
		beamWidth = 0.75,
		maxRange = 110,
		statuses = {
			{
				statusId = "Stunned",
				chance = 0.35,
				duration = 1.0,
				stacks = 1,
			},
		},
	},

	-- MISTURAS (dois elementos distintos — custo e cooldown maiores que base)
	Vapor = {
		id = "Vapor",
		name = "Vapor",
		elements = { "Fire", "Water" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 28,
		cooldown = 4.0,
		castTime = 0.25,
		damage = 8,
		behavior = "DamageOverTime",
		color = Color3.fromRGB(215, 225, 235),
		maxRange = 45,
		areaRadius = 14,
		areaDuration = 4.0,
		tickInterval = 0.75,
		liftVelocity = 44,
		accuracyMultiplier = 0.55,
		statuses = {
			{
				statusId = "Obscured",
				chance = 1.0,
				duration = 2.0,
				stacks = 1,
			},
		},
	},

	Plasma = {
		id = "Plasma",
		name = "Plasma",
		elements = { "Fire", "Lightning" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 42,
		cooldown = 5.5,
		castTime = 0.7,
		damage = 58,
		behavior = "Beam",
		color = Color3.fromRGB(175, 55, 255),
		beamWidth = 2.2,
		maxRange = 115,
		statuses = {
			{
				statusId = "Burning",
				chance = 1.0,
				duration = 3.0,
				stacks = 2,
			},
		},
	},

	Storm = {
		id = "Storm",
		name = "Tempestade",
		elements = { "Lightning", "Water" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 36,
		cooldown = 5.5,
		castTime = 0.35,
		damage = 14,
		behavior = "DamageOverTime",
		color = Color3.fromRGB(95, 195, 255),
		maxRange = 50,
		areaRadius = 18,
		areaDuration = 4.5,
		tickInterval = 0.65,
		cloudHeight = 18,
		bonusDamageIfWet = 12,
		bonusStunIfWetDuration = 1.25,
		statuses = {
			{
				statusId = "Wet",
				chance = 1.0,
				duration = 4.0,
				stacks = 1,
			},
		},
	},

	-- VERSÕES REFORÇADAS (mesmo elemento duas vezes)
	FirePlus = {
		id = "FirePlus",
		name = "Fogo Intenso",
		elements = { "Fire", "Fire" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 32,
		cooldown = 4.8,
		castTime = 0.15,
		damage = 8,
		behavior = "Flamethrower",
		color = Color3.fromRGB(255, 55, 15),
		channelDuration = 3.2,
		tickInterval = 0.2,
		streamLength = 28,
		streamWidth = 5.6,
		statuses = {
			{
				statusId = "Burning",
				chance = 0.85,
				duration = 5.0,
				stacks = 1,
			},
		},
	},

	WaterPlus = {
		id = "WaterPlus",
		name = "Onda de Pressão",
		elements = { "Water", "Water" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 24,
		cooldown = 2.8,
		castTime = 0.25,
		damage = 16,
		behavior = "Area",
		color = Color3.fromRGB(30, 120, 255),
		maxRange = 35,
		areaRadius = 12,
		areaDuration = 0.6,
		knockbackForce = 75,
		statuses = {
			{
				statusId = "Wet",
				chance = 1.0,
				duration = 8.0,
				stacks = 2,
			},
		},
	},

	LightningPlus = {
		id = "LightningPlus",
		name = "Descarga Dupla",
		elements = { "Lightning", "Lightning" },
		isMixed = true,
		unlockedByDefault = false,
		manaCost = 32,
		cooldown = 3.5,
		castTime = 0.2,
		damage = 30,
		behavior = "Beam",
		color = Color3.fromRGB(185, 245, 255),
		beamWidth = 1.25,
		maxRange = 125,
		statuses = {
			{
				statusId = "Stunned",
				chance = 0.6,
				duration = 1.35,
				stacks = 1,
			},
		},
	},
}

return table.freeze(Spells)
