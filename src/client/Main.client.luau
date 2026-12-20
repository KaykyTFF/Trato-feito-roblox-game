--!strict

local clientRoot = script.Parent
local Loader = require(clientRoot:WaitForChild("Core"):WaitForChild("Loader"))

-- Ordem explícita de inicialização para evitar dependências circulares.
local modules: { ModuleScript } = {
	clientRoot.Features.Mannequin.HitboxDebugController,
	clientRoot.Features.PawnShop.PawnShopController,
	clientRoot.Features.PawnShop.PawnShopGuiController,
}

Loader.startAll(modules)
