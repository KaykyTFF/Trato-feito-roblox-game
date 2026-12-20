--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EventService = require(script.Parent.EventService)
local Items = require(ReplicatedStorage.Shared.Config.Items)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)

type ItemCondition = PawnShopTypes.ItemCondition
type ItemDefinition = PawnShopTypes.ItemDefinition
type ServerGeneratedItem = PawnShopTypes.ServerGeneratedItem

local SCOPE = "ItemGeneratorService"
local CONDITIONS: { ItemCondition } = { "Damaged", "Worn", "Good", "Mint" }

local ItemGeneratorService = {
	Name = "ItemGeneratorService",
}

local function getEligibleItems(reputation: number): { ItemDefinition }
	local pool: { ItemDefinition } = {}
	for _, def in pairs(Items) do
		local reqRep = Progression.CATEGORY_REPUTATION[def.category] or 0
		if reputation >= reqRep then
			table.insert(pool, def)
		end
	end
	if #pool == 0 then
		for _, def in pairs(Items) do
			table.insert(pool, def)
		end
	end
	return pool
end

-- Gera um item completo no servidor. realValue e isAuthentic NUNCA saem do servidor.
function ItemGeneratorService.generateForReputation(reputation: number): ServerGeneratedItem
	local pool = getEligibleItems(reputation)
	local def = pool[math.random(1, #pool)]
	local condition = CONDITIONS[math.random(1, #CONDITIONS)]
	local condMult = (NegotiationConfig.CONDITION_MULTIPLIERS :: any)[condition] or 1.0
	local clampedCondMult = math.clamp(condMult, def.conditionRange.min, def.conditionRange.max)

	local eventTag = EventService.rollItemEvent()
	local isAuthentic = math.random() > def.fakeChance
	if eventTag == "PerfectFake" then
		isAuthentic = false
	end

	local realValue = math.floor(def.baseValue * clampedCondMult + 0.5)
	if not isAuthentic then
		realValue = math.max(5, math.floor(realValue * NegotiationConfig.FAKE_VALUE_MULTIPLIER + 0.5))
	end

	return {
		uid = HttpService:GenerateGUID(false),
		itemId = def.id,
		condition = condition,
		conditionMultiplier = clampedCondMult,
		isAuthentic = isAuthentic,
		realValue = realValue,
		eventTag = eventTag,
	}
end

function ItemGeneratorService.Init()
end

function ItemGeneratorService.Start()
	Logger.info(SCOPE, "ItemGeneratorService iniciado.")
end

return ItemGeneratorService
