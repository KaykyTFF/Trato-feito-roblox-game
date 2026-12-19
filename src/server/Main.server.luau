--!strict

local serverRoot = script.Parent
local Loader = require(serverRoot:WaitForChild("Core"):WaitForChild("Loader"))

-- Ordem explícita de inicialização para evitar dependências circulares.
local modules: { ModuleScript } = {
	serverRoot.Core.DataStoreService,
	serverRoot.Features.Mannequin.MannequinService,
	serverRoot.Features.Combat.CombatService,
}

Loader.startAll(modules)
