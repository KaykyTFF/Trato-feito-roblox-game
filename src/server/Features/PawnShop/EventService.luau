--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Events = require(ReplicatedStorage.Shared.Config.Events)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)

type EventId = PawnShopTypes.EventId

local SCOPE = "EventService"

local EventService = {
	Name = "EventService",
}

-- Sorteia um evento aleatório baseado nas probabilidades de Config/Events.
function EventService.rollItemEvent(): EventId?
	for id, def in pairs(Events) do
		if math.random() <= def.probability then
			return id :: EventId
		end
	end
	return nil
end

function EventService.getEventDefinition(eventId: EventId?)
	if not eventId then
		return nil
	end
	return Events[eventId]
end

function EventService.Init()
end

function EventService.Start()
	Logger.info(SCOPE, "EventService iniciado.")
end

return EventService
