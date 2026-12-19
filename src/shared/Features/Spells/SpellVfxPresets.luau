--!strict

export type CastAnimationStyle =
	"Thrust"
	| "WaveSweep"
	| "SnapBolt"
	| "OpenPush"
	| "HeavyCharge"
	| "SkyCall"

export type HitVfxStyle =
	"FireBurst"
	| "WaterSplash"
	| "LightningStrike"
	| "SteamCloud"
	| "PlasmaNova"
	| "StormTempest"

export type SpellVfxPreset = {
	animationStyle: CastAnimationStyle,
	hitStyle: HitVfxStyle,
	primaryColor: Color3,
	secondaryColor: Color3,
	particleCount: number,
	ringSize: number,
	shakeIntensity: number,
	shakeDuration: number,
	castDuration: number,
}

local SpellVfxPresets: { [string]: SpellVfxPreset } = {
	Fire = {
		animationStyle = "Thrust",
		hitStyle = "FireBurst",
		primaryColor = Color3.fromRGB(255, 110, 35),
		secondaryColor = Color3.fromRGB(255, 220, 90),
		particleCount = 12,
		ringSize = 7,
		shakeIntensity = 0.25,
		shakeDuration = 0.16,
		castDuration = 0.32,
	},

	FirePlus = {
		animationStyle = "Thrust",
		hitStyle = "FireBurst",
		primaryColor = Color3.fromRGB(255, 55, 15),
		secondaryColor = Color3.fromRGB(255, 195, 55),
		particleCount = 20,
		ringSize = 11,
		shakeIntensity = 0.45,
		shakeDuration = 0.24,
		castDuration = 0.4,
	},

	Water = {
		animationStyle = "WaveSweep",
		hitStyle = "WaterSplash",
		primaryColor = Color3.fromRGB(60, 170, 255),
		secondaryColor = Color3.fromRGB(185, 235, 255),
		particleCount = 14,
		ringSize = 8,
		shakeIntensity = 0.15,
		shakeDuration = 0.14,
		castDuration = 0.35,
	},

	WaterPlus = {
		animationStyle = "WaveSweep",
		hitStyle = "WaterSplash",
		primaryColor = Color3.fromRGB(25, 120, 255),
		secondaryColor = Color3.fromRGB(160, 225, 255),
		particleCount = 24,
		ringSize = 16,
		shakeIntensity = 0.4,
		shakeDuration = 0.22,
		castDuration = 0.42,
	},

	Lightning = {
		animationStyle = "SnapBolt",
		hitStyle = "LightningStrike",
		primaryColor = Color3.fromRGB(255, 240, 95),
		secondaryColor = Color3.fromRGB(205, 245, 255),
		particleCount = 10,
		ringSize = 6.5,
		shakeIntensity = 0.32,
		shakeDuration = 0.15,
		castDuration = 0.22,
	},

	LightningPlus = {
		animationStyle = "SnapBolt",
		hitStyle = "LightningStrike",
		primaryColor = Color3.fromRGB(190, 245, 255),
		secondaryColor = Color3.fromRGB(255, 250, 140),
		particleCount = 18,
		ringSize = 10,
		shakeIntensity = 0.5,
		shakeDuration = 0.22,
		castDuration = 0.28,
	},

	Vapor = {
		animationStyle = "OpenPush",
		hitStyle = "SteamCloud",
		primaryColor = Color3.fromRGB(220, 228, 236),
		secondaryColor = Color3.fromRGB(255, 235, 215),
		particleCount = 16,
		ringSize = 16,
		shakeIntensity = 0.18,
		shakeDuration = 0.2,
		castDuration = 0.42,
	},

	Plasma = {
		animationStyle = "HeavyCharge",
		hitStyle = "PlasmaNova",
		primaryColor = Color3.fromRGB(175, 55, 255),
		secondaryColor = Color3.fromRGB(235, 195, 255),
		particleCount = 26,
		ringSize = 18,
		shakeIntensity = 0.72,
		shakeDuration = 0.32,
		castDuration = 0.7,
	},

	Storm = {
		animationStyle = "SkyCall",
		hitStyle = "StormTempest",
		primaryColor = Color3.fromRGB(95, 205, 255),
		secondaryColor = Color3.fromRGB(255, 245, 110),
		particleCount = 24,
		ringSize = 20,
		shakeIntensity = 0.58,
		shakeDuration = 0.28,
		castDuration = 0.48,
	},
}

return table.freeze(SpellVfxPresets)
