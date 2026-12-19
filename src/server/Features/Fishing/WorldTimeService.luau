--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

type TimeOfDay = FishingTypes.TimeOfDay
type WeatherId = FishingTypes.WeatherId

local SCOPE = "WorldTimeService"
local DAY_NIGHT_HALF_CYCLE_SECONDS = 120
local WEATHER_CYCLE_SECONDS = 90
local WEATHERS: { WeatherId } = { "Sunny", "Rain", "Fog" }

local WorldTimeService = {
	Name = "WorldTimeService",
}

local currentTimeOfDay: TimeOfDay = "Day"
local currentWeather: WeatherId = "Sunny"
local weatherIndex = 1
local worldStateEvent: RemoteEvent? = nil

function WorldTimeService.getTimeOfDay(): TimeOfDay
	return currentTimeOfDay
end

function WorldTimeService.getWeather(): WeatherId
	return currentWeather
end

local function broadcast()
	if worldStateEvent then
		worldStateEvent:FireAllClients(currentTimeOfDay, currentWeather)
	end
end

local function applyLighting()
	if currentTimeOfDay == "Day" then
		Lighting.ClockTime = currentWeather == "Rain" and 14 or 11
		Lighting.FogEnd = currentWeather == "Fog" and 180 or (currentWeather == "Rain" and 320 or 1000)
	else
		Lighting.ClockTime = 22
		Lighting.FogEnd = currentWeather == "Fog" and 140 or 260
	end
end

function WorldTimeService.Init()
	worldStateEvent = Remotes.getEvent("FishingWorldStateUpdated")
end

function WorldTimeService.Start()
	applyLighting()
	broadcast()

	task.spawn(function()
		while true do
			task.wait(DAY_NIGHT_HALF_CYCLE_SECONDS)
			currentTimeOfDay = (currentTimeOfDay == "Day") and "Night" or "Day"
			applyLighting()
			broadcast()
			Logger.info(SCOPE, string.format("Horário mudou para: %s", currentTimeOfDay))
		end
	end)

	task.spawn(function()
		while true do
			task.wait(WEATHER_CYCLE_SECONDS)
			weatherIndex = (weatherIndex % #WEATHERS) + 1
			currentWeather = WEATHERS[weatherIndex]
			applyLighting()
			broadcast()
			Logger.info(SCOPE, string.format("Clima mudou para: %s", currentWeather))
		end
	end)

	Logger.info(SCOPE, "WorldTimeService iniciado.")
end

return WorldTimeService
