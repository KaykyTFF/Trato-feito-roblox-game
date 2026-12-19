--!strict

local serverRoot = script.Parent
local Loader = require(serverRoot:WaitForChild("Core"):WaitForChild("Loader"))

-- Ordem explícita de inicialização para evitar dependências circulares.
local modules: { ModuleScript } = {
	serverRoot.Core.DataStoreService,
	serverRoot.Features.Mannequin.MannequinService,
	serverRoot.Features.Combat.CombatService,
	serverRoot.Features.Spells.ManaService,
	serverRoot.Features.Spells.CooldownService,
	serverRoot.Features.Spells.HealthService,
	serverRoot.Features.Spells.SpellService,
	serverRoot.Features.Spells.StatusService,
}

Loader.startAll(modules)
