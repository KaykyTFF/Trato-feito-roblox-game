--!strict

local serverRoot = script.Parent
local Loader = require(serverRoot:WaitForChild("Core"):WaitForChild("Loader"))

-- Ordem explícita de inicialização para evitar dependências circulares.
local modules: { ModuleScript } = {
	serverRoot.Core.DataStoreService,
	serverRoot.Features.Mannequin.MannequinService,
	serverRoot.Features.Combat.CombatService,
	serverRoot.Features.PawnShop.PawnDataService,
	serverRoot.Features.PawnShop.EventService,
	serverRoot.Features.PawnShop.ItemGeneratorService,
	serverRoot.Features.PawnShop.NpcQueueService,
	serverRoot.Features.PawnShop.ExpertService,
	serverRoot.Features.PawnShop.StockService,
	serverRoot.Features.PawnShop.DayCycleService,
	serverRoot.Features.PawnShop.ProgressionService,
	serverRoot.Features.PawnShop.NegotiationService,
}

Loader.startAll(modules)
