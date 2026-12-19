--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)

type ZoneDefinition = FishingTypes.ZoneDefinition

local Zones: { [FishingTypes.ZoneId]: ZoneDefinition } = {
	Lake = {
		id = "Lake",
		name = "Lago Calmo",
		description = "Águas tranquilas ideais para iniciantes.",
		unlockedByDefault = true,
		requirement = {
			costMoney = 0,
			minLevel = 1,
			requiredGearId = nil,
		},
		center = Vector3.new(0, 0, -60),
		radius = 45,
		waterColor = Color3.fromRGB(65, 165, 210),
		fishTable = {
			{ fishId = "Tilapia", weight = 60 },
			{ fishId = "Carp", weight = 28 },
			{ fishId = "Catfish", weight = 12 },
		},
	},

	River = {
		id = "River",
		name = "Rio da Serra",
		description = "Correnteza forte com espécies raras e valiosas.",
		unlockedByDefault = false,
		requirement = {
			costMoney = 250,
			minLevel = 2,
			requiredGearId = nil,
		},
		center = Vector3.new(120, 0, -60),
		radius = 50,
		waterColor = Color3.fromRGB(50, 150, 185),
		fishTable = {
			{ fishId = "Trout", weight = 46 },
			{ fishId = "Carp", weight = 22 },
			{ fishId = "Salmon", weight = 20 },
			{ fishId = "Catfish", weight = 8 },
			{ fishId = "GoldenPike", weight = 4 },
		},
	},

	Sea = {
		id = "Sea",
		name = "Mar Aberto",
		description = "Águas profundas repletas de peixes épicos e lendários.",
		unlockedByDefault = false,
		requirement = {
			costMoney = 1200,
			minLevel = 4,
			requiredGearId = "WoodenBoat",
		},
		center = Vector3.new(260, 0, -60),
		radius = 70,
		waterColor = Color3.fromRGB(28, 95, 165),
		fishTable = {
			{ fishId = "Salmon", weight = 32 },
			{ fishId = "Tuna", weight = 40 },
			{ fishId = "Swordfish", weight = 20 },
			{ fishId = "LeviathanRay", weight = 8 },
		},
	},
}

return table.freeze(Zones)
