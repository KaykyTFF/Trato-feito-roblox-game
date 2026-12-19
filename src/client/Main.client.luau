--!strict

local clientRoot = script.Parent
local Loader = require(clientRoot:WaitForChild("Core"):WaitForChild("Loader"))

-- Ordem explícita de inicialização para evitar dependências circulares.
local modules: { ModuleScript } = {
	clientRoot.Features.Mannequin.HitboxDebugController,
	clientRoot.Features.Spells.SpellAnimationController,
	clientRoot.Features.Spells.SpellVfxController,
	clientRoot.Features.Spells.SpellInputController,
	clientRoot.Features.Spells.SpellGuiController,
	clientRoot.Features.Fishing.FishingController,
	clientRoot.Features.Fishing.FishingMinigameController,
	clientRoot.Features.Fishing.FishingHudController,
}

Loader.startAll(modules)
