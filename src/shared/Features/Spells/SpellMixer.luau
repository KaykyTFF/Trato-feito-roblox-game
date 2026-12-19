--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Recipes = require(ReplicatedStorage.Shared.Config.Recipes)
local Spells = require(ReplicatedStorage.Shared.Config.Spells)
local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)

type SpellDefinition = SpellTypes.SpellDefinition

local SpellMixer = {}

-- Constrói a chave canônica da receita com os dois ids em ordem alfabética.
function SpellMixer.getRecipeKey(idA: string, idB: string): string
	if idA <= idB then
		return idA .. "+" .. idB
	end
	return idB .. "+" .. idA
end

-- Resolve a mistura de duas magias base, independente da ordem.
-- Retorna (SpellDefinition, nil) em caso de sucesso ou (nil, mensagemDeErro) em falha.
function SpellMixer.resolve(
	idA: string,
	idB: string,
	unlockedSpells: { [string]: boolean }?
): (SpellDefinition?, string?)
	if type(idA) ~= "string" or type(idB) ~= "string" or idA == "" or idB == "" then
		return nil, "IDs de magia inválidos."
	end

	local spellA = Spells[idA]
	local spellB = Spells[idB]
	if not spellA then
		return nil, string.format("Magia desconhecida: '%s'.", idA)
	end
	if not spellB then
		return nil, string.format("Magia desconhecida: '%s'.", idB)
	end

	if spellA.isMixed or spellB.isMixed then
		return nil, "Apenas magias base podem ser misturadas."
	end

	if unlockedSpells then
		if not unlockedSpells[idA] then
			return nil, string.format("Você ainda não desbloqueou '%s'.", spellA.name)
		end
		if not unlockedSpells[idB] then
			return nil, string.format("Você ainda não desbloqueou '%s'.", spellB.name)
		end
	end

	local key = SpellMixer.getRecipeKey(idA, idB)
	local resultId = Recipes[key]
	if not resultId then
		return nil, string.format("Combinação sem receita: '%s'.", key)
	end

	local resultSpell = Spells[resultId]
	if not resultSpell then
		return nil, string.format("Receita '%s' aponta para magia inexistente '%s'.", key, resultId)
	end

	return resultSpell, nil
end

return SpellMixer
