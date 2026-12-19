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
		manaCost = 15,
		cooldown = 1.5,
		castTime = 0.15,
		damage = 24,
		behavior = "Projectile",
		color = Color3.fromRGB(255, 105, 40),
		projectileSpeed = 75,
		projectileRadius = 1.4,
		maxRange = 90,
		statuses = {
			{
				statusId = "Burning",
				chance = 1.0,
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
		behavior = "Projectile",
		color = Color3.fromRGB(255, 235, 85),
		projectileSpeed = 145,
		projectileRadius = 1.0,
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
		damage = 6,
		behavior = "DamageOverTime",
		color = Color3.fromRGB(215, 225, 235),
		maxRange = 40,
		areaRadius = 14,
		areaDuration = 5.0,
		tickInterval = 0.75,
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
		behavior = "Projectile",
		color = Color3.fromRGB(255, 85, 220),
		projectileSpeed = 48,
		projectileRadius = 2.4,
		maxRange = 100,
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
		cooldown = 4.8,
		castTime = 0.35,
		damage = 22,
		behavior = "Area",
		color = Color3.fromRGB(100, 210, 255),
		maxRange = 45,
		areaRadius = 16,
		areaDuration = 1.0,
		bonusDamageIfWet = 20,
		bonusStunIfWetDuration = 1.75,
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
		manaCost = 28,
		cooldown = 3.2,
		castTime = 0.3,
		damage = 38,
		behavior = "Projectile",
		color = Color3.fromRGB(255, 60, 20),
		projectileSpeed = 70,
		projectileRadius = 2.0,
		maxRange = 95,
		statuses = {
			{
				statusId = "Burning",
				chance = 1.0,
				duration = 5.0,
				stacks = 2,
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
		behavior = "Projectile",
		color = Color3.fromRGB(200, 245, 255),
		projectileSpeed = 170,
		projectileRadius = 1.2,
		maxRange = 120,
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
