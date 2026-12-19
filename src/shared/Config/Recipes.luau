--!strict

-- Chaves sempre formadas pelos dois ids base em ORDEM ALFABÉTICA separados por "+".
local Recipes: { [string]: string } = {
	-- Misturas de elementos distintos
	["Fire+Water"] = "Vapor",
	["Fire+Lightning"] = "Plasma",
	["Lightning+Water"] = "Storm",

	-- Versões reforçadas (mesmo elemento duas vezes)
	["Fire+Fire"] = "FirePlus",
	["Water+Water"] = "WaterPlus",
	["Lightning+Lightning"] = "LightningPlus",
}

return table.freeze(Recipes)
