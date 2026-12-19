--!strict

export type CleanupTask = RBXScriptConnection | Instance | (() -> ()) | { Destroy: (self: any) -> () }

export type Janitor = {
	add: <T>(self: Janitor, taskItem: T) -> T,
	cleanup: (self: Janitor) -> (),
	destroy: (self: Janitor) -> (),
}

local JanitorClass = {}
JanitorClass.__index = JanitorClass

-- Cria um novo gerenciador de limpeza de conexões, instâncias e callbacks.
function JanitorClass.new(): Janitor
	local self = setmetatable({
		_tasks = {} :: { CleanupTask },
	}, JanitorClass)
	return (self :: any) :: Janitor
end

-- Registra um item para limpeza posterior e o retorna para encadeamento.
function JanitorClass.add<T>(self: any, taskItem: T): T
	table.insert(self._tasks, taskItem :: any)
	return taskItem
end

-- Executa e remove todos os itens registrados.
function JanitorClass.cleanup(self: any)
	local tasks = self._tasks
	for index = #tasks, 1, -1 do
		local item = tasks[index]
		tasks[index] = nil
		local itemType = typeof(item)
		if itemType == "RBXScriptConnection" then
			(item :: RBXScriptConnection):Disconnect()
		elseif itemType == "Instance" then
			(item :: Instance):Destroy()
		elseif itemType == "function" then
			(item :: () -> ())()
		elseif itemType == "table" and type((item :: any).Destroy) == "function" then
			(item :: any):Destroy()
		end
	end
end

-- Alias semântico para cleanup().
function JanitorClass.destroy(self: any)
	self:cleanup()
end

return JanitorClass
