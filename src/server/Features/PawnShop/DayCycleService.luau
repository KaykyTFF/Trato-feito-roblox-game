--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local NegotiationMath = require(ReplicatedStorage.Shared.Features.PawnShop.NegotiationMath)
local PawnDataService = require(script.Parent.PawnDataService)
local PawnShopTypes = require(ReplicatedStorage.Shared.Types.PawnShopTypes)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)

type DaySummary = PawnShopTypes.DaySummary

type DayTracker = {
	dealsClosed: number,
	dealsLost: number,
	spentOnBuying: number,
	earnedFromSales: number,
	finesPaid: number,
}

local SCOPE = "DayCycleService"
local HOURS_PER_DAY = 24
local CLOCK_SYNC_INTERVAL_SECONDS = 1.0

local DayCycleService = {
	Name = "DayCycleService",
}

local janitor = Janitor.new()
local trackers: { [number]: DayTracker } = {}
local summaryEvent: RemoteEvent? = nil
local clockEvent: RemoteEvent? = nil
local lastClockTime = Lighting.ClockTime
local syncAccumulator = 0

local function getTracker(userId: number): DayTracker
	local t = trackers[userId]
	if not t then
		t = {
			dealsClosed = 0,
			dealsLost = 0,
			spentOnBuying = 0,
			earnedFromSales = 0,
			finesPaid = 0,
		}
		trackers[userId] = t
	end
	return t
end

function DayCycleService.recordDealClosed(player: Player, spent: number)
	local t = getTracker(player.UserId)
	t.dealsClosed += 1
	t.spentOnBuying += spent
end

function DayCycleService.recordDealLost(player: Player)
	local t = getTracker(player.UserId)
	t.dealsLost += 1
end

function DayCycleService.recordSale(player: Player, earned: number, fine: number)
	local t = getTracker(player.UserId)
	t.earnedFromSales += earned
	t.finesPaid += fine
end

-- Chamado exclusivamente na virada de meia-noite (23:59 -> 00:00) para cada jogador ONLINE.
-- Tempo offline nunca avança activeDays nem rentCycleDay.
function DayCycleService.onMidnightForPlayer(player: Player): DaySummary?
	local data = PawnDataService.getData(player)
	if not data then
		return nil
	end

	data.activeDays = (data.activeDays or 0) + 1
	data.rentCycleDay = (data.rentCycleDay or 0) + 1

	local t = getTracker(player.UserId)
	local baseRent, goal = NegotiationMath.getDayEconomics(data.day)
	local rentDue = 0

	-- Primeira zona (Suburb) é gratuita; aluguel só cobra a partir da segunda zona a cada 7 dias ativos.
	local isFreeZone = NegotiationConfig.FIRST_ZONE_RENT_FREE and (data.currentZoneId == "Suburb" or data.currentZoneId == nil)
	if data.rentCycleDay >= NegotiationConfig.RENT_CYCLE_ACTIVE_DAYS then
		data.rentCycleDay = 0
		if not isFreeZone then
			rentDue = baseRent
		end
	end

	local actualRent = math.min(data.money, rentDue)
	if actualRent > 0 then
		PawnDataService.spendMoney(player, actualRent)
	end

	local netProfit = t.earnedFromSales - t.spentOnBuying - t.finesPaid - actualRent
	local summary: DaySummary = {
		day = data.day,
		dealsClosed = t.dealsClosed,
		dealsLost = t.dealsLost,
		spentOnBuying = t.spentOnBuying,
		earnedFromSales = t.earnedFromSales,
		finesPaid = t.finesPaid,
		rentPaid = actualRent,
		netProfit = netProfit,
		goalAmount = goal,
		goalMet = t.earnedFromSales >= goal,
	}

	data.day += 1
	trackers[player.UserId] = nil
	PawnDataService.sync(player)

	if summaryEvent then
		summaryEvent:FireClient(player, summary)
	end
	Logger.info(
		SCOPE,
		string.format("Meia-noite para %s: activeDays=%d, cicloAluguel=%d/%d, aluguel=$%d.", player.Name, data.activeDays, data.rentCycleDay, NegotiationConfig.RENT_CYCLE_ACTIVE_DAYS, actualRent)
	)
	return summary
end

function DayCycleService.Init()
	summaryEvent = Remotes.getEvent("PawnDaySummary")
	clockEvent = Remotes.getEvent("PawnClockUpdated")
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		trackers[player.UserId] = nil
	end))
end

function DayCycleService.Start()
	local hoursPerSecond = HOURS_PER_DAY / math.max(30, NegotiationConfig.WORLD_DAY_DURATION_SECONDS)
	lastClockTime = Lighting.ClockTime

	janitor:add(RunService.Heartbeat:Connect(function(dt)
		local nextClock = Lighting.ClockTime + hoursPerSecond * dt
		local crossedMidnight = false
		if nextClock >= HOURS_PER_DAY then
			nextClock -= HOURS_PER_DAY
			crossedMidnight = true
		elseif nextClock < lastClockTime then
			-- Detecta virada mesmo se um script externo de relógio estiver rodando no Studio
			crossedMidnight = true
		end

		Lighting.ClockTime = nextClock
		lastClockTime = nextClock

		if crossedMidnight then
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(DayCycleService.onMidnightForPlayer, player)
			end
		end

		syncAccumulator += dt
		if syncAccumulator >= CLOCK_SYNC_INTERVAL_SECONDS then
			syncAccumulator = 0
			if clockEvent then
				clockEvent:FireAllClients(nextClock)
			end
		end
	end))

	Logger.info(SCOPE, "DayCycleService iniciado (ciclo global contínuo + dias ativos na virada 23:59 -> 00:00).")
end

return DayCycleService
