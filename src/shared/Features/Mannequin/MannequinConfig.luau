--!strict

local MannequinConfig = {
	TAG = "Mannequin",
	DEFAULT_MAX_HEALTH = 100,
	HIT_FLASH_DURATION_SECONDS = 0.12,
	DEFAULT_HITBOX_COLOR = Color3.fromRGB(255, 55, 55),
	HIT_FLASH_COLOR = Color3.fromRGB(255, 255, 255),
	DEFAULT_HITBOX_TRANSPARENCY = 0.65,
	FLASH_HITBOX_TRANSPARENCY = 0.25,
}

return table.freeze(MannequinConfig)
