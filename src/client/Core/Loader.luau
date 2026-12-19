--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Types = require(ReplicatedStorage.Shared.Types.Types)

local SCOPE = "ClientLoader"

local Loader = {}

local function callPhase(mod: Types.LifecycleModule, phaseName: "Init" | "Start")
	local fn = (mod :: any)[phaseName]
	if type(fn) ~= "function" then
		return
	end

	local ok, err = xpcall(fn, function(msg)
		return debug.traceback(tostring(msg), 2)
	end)

	if not ok then
		Logger.error(SCOPE, string.format("Falha em %s.%s(): %s", mod.Name, phaseName, tostring(err)))
	end
end

-- Carrega uma lista ordenada de controllers, executando todos os Init() e depois Start().
function Loader.startAll(moduleScripts: { ModuleScript })
	local loaded: { Types.LifecycleModule } = {}

	for _, modScript in ipairs(moduleScripts) do
		local ok, mod = pcall(require, modScript)
		if ok and type(mod) == "table" then
			local lifecycleMod = mod :: Types.LifecycleModule
			if type(lifecycleMod.Name) ~= "string" then
				lifecycleMod.Name = modScript.Name
			end
			table.insert(loaded, lifecycleMod)
			Logger.info(SCOPE, string.format("Carregado controller: %s", lifecycleMod.Name))
		else
			Logger.error(SCOPE, string.format("Erro ao carregar %s: %s", modScript:GetFullName(), tostring(mod)))
		end
	end

	for _, mod in ipairs(loaded) do
		callPhase(mod, "Init")
	end

	for _, mod in ipairs(loaded) do
		task.spawn(callPhase, mod, "Start")
	end

	Logger.info(SCOPE, string.format("%d controller(s) inicializado(s).", #loaded))
end

return Loader
