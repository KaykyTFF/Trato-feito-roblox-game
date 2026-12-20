--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	dealsAttempted: number,
	spentOnBuying: number,
	earnedFromSales: number,
	finesPaid: number,
}

local SCOPE = "DayCycleService"

local DayCycleService = {
	Name = "DayCycleService",
}

local janitor = Janitor.new()
local trackers: { [number]: DayTracker } = {}
local summaryEvent: RemoteEvent? = nil

local function getTracker(userId: number): DayTracker
	local t = trackers[userId]
	if not t then
		t = {
			dealsClosed = 0,
			dealsLost = 0,
			dealsAttempted = 0,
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
	t.dealsAttempted += 1
	t.spentOnBuying += spent
	if t.dealsAttempted >= NegotiationConfig.DEALS_PER_DAY_BASE then
		DayCycleService.endDay(player)
	end
end

function DayCycleService.recordDealLost(player: Player)
	local t = getTracker(player.UserId)
	t.dealsLost += 1
	t.dealsAttempted += 1
	if t.dealsAttempted >= NegotiationConfig.DEALS_PER_DAY_BASE then
		DayCycleService.endDay(player)
	end
end

function DayCycleService.recordSale(player: Player, earned: number, fine: number)
	local t = getTracker(player.UserId)
	t.earnedFromSales += earned
	t.finesPaid += fine
end

function DayCycleService.endDay(player: Player): DaySummary?
	local data = PawnDataService.getData(player)
	if not data then
		return nil
	end
	local t = getTracker(player.UserId)
	local rent, goal = NegotiationMath.getDayEconomics(data.day)
	local actualRent = math.min(data.money, rent)
	PawnDataService.spendMoney(player, actualRent)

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
	Logger.info(SCOPE, string.format("Dia %d encerrado para %s (lucro líquido: $%d).", summary.day, player.Name, netProfit))
	return summary
end

function DayCycleService.Init()
	summaryEvent = Remotes.getEvent("PawnDaySummary")
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		trackers[player.UserId] = nil
	end))
end

function DayCycleService.Start()
	Logger.info(SCOPE, "DayCycleService iniciado.")
end

return DayCycleService
