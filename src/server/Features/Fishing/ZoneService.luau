--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyService = require(script.Parent.EconomyService)
local FishingTypes = require(ReplicatedStorage.Shared.Types.FishingTypes)
local GearService = require(script.Parent.GearService)
local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)

type ZoneId = FishingTypes.ZoneId
type ZoneDefinition = FishingTypes.ZoneDefinition

local SCOPE = "ZoneService"

local ZoneService = {
	Name = "ZoneService",
}

local janitor = Janitor.new()
local feedbackEvent: RemoteEvent? = nil

local function sendFeedback(player: Player, ok: boolean, message: string)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message)
	end
end

-- Retorna a zona mais próxima onde o personagem está (ou nil se fora de todas).
function ZoneService.getPlayerZone(player: Player): ZoneDefinition?
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return nil
	end

	local pos = hrp.Position
	local closest: ZoneDefinition? = nil
	local closestDist = math.huge

	for _, zone in pairs(Zones) do
		local dist = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(zone.center.X, 0, zone.center.Z)).Magnitude
		if dist <= zone.radius and dist < closestDist then
			closest = zone
			closestDist = dist
		end
	end

	return closest
end

function ZoneService.isUnlocked(player: Player, zoneId: string): boolean
	local data = PlayerDataService.getData(player)
	return data ~= nil and data.unlockedZones[zoneId] == true
end

function ZoneService.unlockOrTeleport(player: Player, zoneId: string): (boolean, string)
	local data = PlayerDataService.getData(player)
	local zone = (Zones :: any)[zoneId] :: ZoneDefinition?
	if not data or not zone then
		return false, "Zona inválida."
	end

	if not data.unlockedZones[zoneId] then
		local req = zone.requirement
		if data.level < req.minLevel then
			return false, string.format("Requer Nível %d.", req.minLevel)
		end
		if req.requiredGearId and not GearService.hasGear(player, req.requiredGearId) then
			return false, string.format("Requer equipamento: %s.", req.requiredGearId)
		end
		if not EconomyService.spendMoney(player, req.costMoney, "UnlockZone:" .. zoneId) then
			return false, string.format("Dinheiro insuficiente ($%d).", req.costMoney)
		end
		data.unlockedZones[zoneId] = true
		PlayerDataService.sync(player)
	end

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		-- Coloca o jogador na borda segura da zona, de frente para a água.
		local dockPos = zone.center + Vector3.new(0, 4.5, zone.radius - 6)
		hrp.CFrame = CFrame.lookAt(dockPos, zone.center + Vector3.new(0, 3, 0))
	end

	return true, string.format("Chegou em %s!", zone.name)
end

function ZoneService.Init()
	local zoneEvent = Remotes.getEvent("FishingSelectZone")
	feedbackEvent = Remotes.getEvent("FishingFeedback")

	janitor:add(zoneEvent.OnServerEvent:Connect(function(player: Player, zoneId: unknown)
		if not Validation.checkRateLimit(player, "FishingZone", 4, 1) then
			return
		end
		if not Validation.isValidString(zoneId, 24) then
			return
		end
		local ok, msg = ZoneService.unlockOrTeleport(player, zoneId :: string)
		sendFeedback(player, ok, msg)
	end))
end

function ZoneService.Start()
	Logger.info(SCOPE, "ZoneService iniciado.")
end

return ZoneService
