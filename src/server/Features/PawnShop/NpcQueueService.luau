--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local PawnDataService = require(script.Parent.PawnDataService)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)

type Pedestrian = {
	name: string,
	model: Model,
	humanoid: Humanoid,
	hrp: BasePart,
	sidewalkZ: number,
	direction: number,
	busy: boolean,
}

local SCOPE = "NpcQueueService"
local FIRST_NAMES = { "Carlos", "Marina", "Roberto", "Ana", "Diego", "Camila", "Paulo", "Júlia", "Lucas", "Fernanda" }
local SKIN_COLORS = {
	Color3.fromRGB(240, 200, 170),
	Color3.fromRGB(215, 165, 130),
	Color3.fromRGB(165, 118, 88),
	Color3.fromRGB(120, 82, 58),
}
local SHIRT_COLORS = {
	Color3.fromRGB(65, 105, 175),
	Color3.fromRGB(165, 65, 65),
	Color3.fromRGB(65, 145, 95),
	Color3.fromRGB(130, 85, 170),
	Color3.fromRGB(70, 72, 82),
	Color3.fromRGB(215, 155, 58),
}
local PANTS_COLORS = {
	Color3.fromRGB(48, 52, 66),
	Color3.fromRGB(72, 62, 52),
	Color3.fromRGB(38, 42, 50),
}

local PEDESTRIAN_COUNT = 6
local SIDEWALK_MIN_X = -88
local SIDEWALK_MAX_X = 88
local SIDEWALK_NORTH_Z = -15
local SIDEWALK_SOUTH_Z = 15
local PEDESTRIAN_Y = 3.6
local WALK_SPEED = 10
local DEFAULT_R15_IDLE_ANIM_ID = "rbxassetid://507766666"
local DEFAULT_R15_WALK_ANIM_ID = "rbxassetid://507777826"

local NpcQueueService = {
	Name = "NpcQueueService",
}

local janitor = Janitor.new()
local pedestrians: { Pedestrian } = {}
local queueByUserId: { [number]: { Pedestrian } } = {}
local activeCustomerByUserId: { [number]: Pedestrian } = {}
local npcsFolder: Folder? = nil
local onCustomerReadyCallback: ((player: Player) -> ())? = nil
local isNegotiatingCallback: ((player: Player) -> boolean)? = nil

-- Permite que NegotiationService conecte início automático sem dependência circular.
function NpcQueueService.setNegotiationHooks(
	isNegotiating: (player: Player) -> boolean,
	onReady: (player: Player) -> ()
)
	isNegotiatingCallback = isNegotiating
	onCustomerReadyCallback = onReady
end

local function getNpcsFolder(): Folder
	if npcsFolder and npcsFolder.Parent then
		return npcsFolder
	end
	local map = Workspace:FindFirstChild("Map")
	if not map then
		map = Instance.new("Folder")
		map.Name = "Map"
		map.Parent = Workspace
	end
	local folder = map:FindFirstChild("CityNpcs")
	if not folder or not folder:IsA("Folder") then
		folder = Instance.new("Folder")
		folder.Name = "CityNpcs"
		folder.Parent = map
	end
	npcsFolder = folder
	return folder
end

local function getMainShopCounterPos(): Vector3
	local map = Workspace:FindFirstChild("Map")
	local mainShop = map and map:FindFirstChild("PlayerPawnShop")
	local mainCounter = (mainShop and mainShop:FindFirstChild("Counter")) or (map and map:FindFirstChild("Counter"))
	if mainCounter and mainCounter:IsA("BasePart") then
		return mainCounter.Position
	end
	return Vector3.new(0, 2.5, -33.5)
end

local function getMaxQueueSize(player: Player): number
	local data = PawnDataService.getData(player)
	local size = Progression.BASE_QUEUE_SIZE
	if not data then
		return size
	end
	for upgradeId, owned in pairs(data.unlockedUpgrades) do
		local def = Progression.UPGRADES[upgradeId]
		if owned and def then
			size += def.queueSizeBonus
		end
	end
	return size
end

-- Calcula a posição física de cada vaga da fila (lendo a HitboxVolume editável de NpcZone).
local function getQueueSlotPosition(slotIndex: number): Vector3
	local map = Workspace:FindFirstChild("Map")
	local shop = map and map:FindFirstChild("PlayerPawnShop")
	local shopZones = (shop and shop:FindFirstChild("ShopZones")) or (map and map:FindFirstChild("ShopZones"))
	local npcZone = shopZones and shopZones:FindFirstChild("NpcZone")
	local npcHitbox = npcZone and npcZone:FindFirstChild("HitboxVolume")

	local basePos: Vector3
	if npcHitbox and npcHitbox:IsA("BasePart") then
		basePos = Vector3.new(npcHitbox.Position.X, PEDESTRIAN_Y, npcHitbox.Position.Z)
	else
		local counterPos = getMainShopCounterPos()
		basePos = Vector3.new(counterPos.X, PEDESTRIAN_Y, counterPos.Z + 3.6)
	end

	if slotIndex == 1 then
		return basePos
	elseif slotIndex == 2 then
		return basePos + Vector3.new(0, 0, 3.8)
	elseif slotIndex == 3 then
		return basePos + Vector3.new(0, 0, 7.6)
	else
		local extra = slotIndex - 3
		return Vector3.new(basePos.X + extra * 3.4, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)
	end
end

local function getQueue(userId: number): { Pedestrian }
	local q = queueByUserId[userId]
	if not q then
		q = {}
		queueByUserId[userId] = q
	end
	return q
end

local function buildRandomDescription(): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN_COLORS[math.random(1, #SKIN_COLORS)]
	local shirt = SHIRT_COLORS[math.random(1, #SHIRT_COLORS)]
	local pants = PANTS_COLORS[math.random(1, #PANTS_COLORS)]
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = shirt
	desc.LeftLegColor = pants
	desc.RightLegColor = pants
	return desc
end

local function setNpcWalkable(model: Model)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
end

local function attachWalkAnimation(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local idleAnim = Instance.new("Animation")
	idleAnim.Name = "DefaultIdle"
	idleAnim.AnimationId = DEFAULT_R15_IDLE_ANIM_ID
	idleAnim.Parent = humanoid

	local walkAnim = Instance.new("Animation")
	walkAnim.Name = "DefaultWalk"
	walkAnim.AnimationId = DEFAULT_R15_WALK_ANIM_ID
	walkAnim.Parent = humanoid

	local okIdle, idleTrack = pcall(function()
		return animator:LoadAnimation(idleAnim)
	end)
	local okWalk, walkTrack = pcall(function()
		return animator:LoadAnimation(walkAnim)
	end)
	if not okIdle or not okWalk or not idleTrack or not walkTrack then
		Logger.warn(SCOPE, "Não foi possível carregar animações padrão R15 para NPC.")
		return
	end

	idleTrack.Looped = true
	walkTrack.Looped = true
	idleTrack:Play()

	humanoid.Running:Connect(function(speed: number)
		if speed > 0.5 then
			if idleTrack.IsPlaying then idleTrack:Stop(0.18) end
			if not walkTrack.IsPlaying then walkTrack:Play(0.18) end
			walkTrack:AdjustSpeed(math.clamp(speed / WALK_SPEED, 0.5, 1.8))
		else
			if walkTrack.IsPlaying then walkTrack:Stop(0.18) end
			if not idleTrack.IsPlaying then idleTrack:Play(0.18) end
		end
	end)
end

local function spawnPedestrian(startX: number?, sidewalkZ: number?): Pedestrian?
	local npcName = FIRST_NAMES[math.random(1, #FIRST_NAMES)]
	local z = sidewalkZ or (math.random() < 0.5 and SIDEWALK_NORTH_Z or SIDEWALK_SOUTH_Z)
	local x = startX or math.random(SIDEWALK_MIN_X + 10, SIDEWALK_MAX_X - 10)
	local dir = math.random() < 0.5 and 1 or -1

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(buildRandomDescription(), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end

	model.Name = "Pedestrian_" .. npcName
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp or not hrp:IsA("BasePart") then
		model:Destroy()
		return nil
	end

	humanoid.WalkSpeed = WALK_SPEED
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	setNpcWalkable(model)
	model:PivotTo(CFrame.new(x, PEDESTRIAN_Y, z))
	model.Parent = getNpcsFolder()
	attachWalkAnimation(humanoid)

	-- Nome do NPC acima da cabeça (v0.7 Seção 4.14)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local nameGui = Instance.new("BillboardGui")
		nameGui.Name = "NpcNameTag"
		nameGui.Adornee = head
		nameGui.Size = UDim2.new(0, 140, 0, 26)
		nameGui.StudsOffset = Vector3.new(0, 2.0, 0)
		nameGui.MaxDistance = 42
		nameGui.AlwaysOnTop = false
		nameGui.Parent = head

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.fromScale(1, 1)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 14
		nameLbl.TextColor3 = Color3.fromRGB(255, 250, 236)
		nameLbl.TextStrokeColor3 = Color3.fromRGB(24, 26, 32)
		nameLbl.TextStrokeTransparency = 0.25
		nameLbl.Text = npcName
		nameLbl.Parent = nameGui
	end

	local ped: Pedestrian = {
		name = npcName,
		model = model,
		humanoid = humanoid,
		hrp = hrp,
		sidewalkZ = z,
		direction = dir,
		busy = false,
	}
	table.insert(pedestrians, ped)
	return ped
end

local function walkToAndWait(ped: Pedestrian, targetPos: Vector3, timeoutSeconds: number)
	if not ped.model.Parent or not ped.humanoid.Parent then
		return
	end
	ped.humanoid:MoveTo(targetPos)
	local deadline = os.clock() + timeoutSeconds
	while os.clock() < deadline and ped.model.Parent and ped.hrp.Parent do
		local dist = (Vector3.new(ped.hrp.Position.X, 0, ped.hrp.Position.Z) - Vector3.new(targetPos.X, 0, targetPos.Z)).Magnitude
		if dist <= 2.2 then
			break
		end
		task.wait(0.15)
	end
end

local function repositionQueue(userId: number)
	local queue = getQueue(userId)
	local counterPos = getMainShopCounterPos()
	for idx, ped in ipairs(queue) do
		if ped.model.Parent and ped.hrp.Parent then
			local slotPos = getQueueSlotPosition(idx + (activeCustomerByUserId[userId] and 1 or 0))
			task.spawn(function()
				walkToAndWait(ped, slotPos, 8)
				if ped.model.Parent and ped.hrp.Parent then
					ped.hrp.CFrame = CFrame.lookAt(ped.hrp.Position, Vector3.new(counterPos.X, ped.hrp.Position.Y, counterPos.Z))
				end
			end)
		end
	end
end

local function pickClosestAvailablePedestrian(doorPos: Vector3): Pedestrian?
	local best: Pedestrian? = nil
	local bestDist = math.huge
	for _, ped in ipairs(pedestrians) do
		if not ped.busy and ped.model.Parent and ped.hrp.Parent then
			local d = (ped.hrp.Position - doorPos).Magnitude
			if d < bestDist then
				best = ped
				bestDist = d
			end
		end
	end
	return best
end

function NpcQueueService.getQueueLength(player: Player): number
	return #getQueue(player.UserId)
end

-- Adiciona um pedestre da calçada no final da fila física da loja.
function NpcQueueService.enqueueCustomer(player: Player): boolean
	local queue = getQueue(player.UserId)
	local maxSize = getMaxQueueSize(player)
	local occupied = #queue + (activeCustomerByUserId[player.UserId] and 1 or 0)
	if occupied >= maxSize then
		return false
	end

	local counterPos = getMainShopCounterPos()
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)
	local ped = pickClosestAvailablePedestrian(doorPos)
	if not ped then
		return false
	end

	ped.busy = true
	ped.model.Name = "Queued_" .. ped.name
	table.insert(queue, ped)
	local targetSlot = #queue + (activeCustomerByUserId[player.UserId] and 1 or 0)
	local targetPos = getQueueSlotPosition(targetSlot)

	task.spawn(function()
		walkToAndWait(ped, doorPos, 8)
		if not ped.busy then return end
		walkToAndWait(ped, targetPos, 6)
		if ped.model.Parent and ped.hrp.Parent then
			ped.hrp.CFrame = CFrame.lookAt(ped.hrp.Position, Vector3.new(counterPos.X, ped.hrp.Position.Y, counterPos.Z))
		end
	end)

	Logger.info(SCOPE, string.format("%s entrou na fila (%d/%d).", ped.name, occupied + 1, maxSize))
	return true
end

-- Promove o primeiro da fila (ou chama o pedestre mais próximo) até o balcão.
-- onArrived é disparado apenas quando o NPC para bem na frente do balcão.
function NpcQueueService.spawnNpcForPlayer(player: Player, onArrived: (() -> ())?): (string, Model?)
	NpcQueueService.dismissNpcForPlayer(player)

	local queue = getQueue(player.UserId)
	local counterPos = getMainShopCounterPos()
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)
	local stopAtCounter = getQueueSlotPosition(1)

	local ped: Pedestrian? = table.remove(queue, 1)
	if not ped then
		ped = pickClosestAvailablePedestrian(doorPos)
		if not ped then
			ped = spawnPedestrian(doorPos.X + (math.random() < 0.5 and -18 or 18), SIDEWALK_NORTH_Z)
		end
	end
	if not ped then
		if onArrived then
			task.spawn(onArrived)
		end
		return FIRST_NAMES[math.random(1, #FIRST_NAMES)], nil
	end

	ped.busy = true
	ped.model.Name = "Customer_" .. ped.name
	activeCustomerByUserId[player.UserId] = ped

	-- Faz os demais da fila avançarem 1 passo
	repositionQueue(player.UserId)

	task.spawn(function()
		walkToAndWait(ped, doorPos, 6)
		if activeCustomerByUserId[player.UserId] ~= ped then return end
		walkToAndWait(ped, stopAtCounter, 6)
		if activeCustomerByUserId[player.UserId] ~= ped then return end
		if ped.model.Parent and ped.hrp.Parent then
			ped.hrp.CFrame = CFrame.lookAt(ped.hrp.Position, Vector3.new(counterPos.X, ped.hrp.Position.Y, counterPos.Z))
		end
		if onArrived then
			onArrived()
		end
	end)

	return ped.name, ped.model
end

-- Exibe um balão de fala acima da cabeça do cliente ativo no balcão.
function NpcQueueService.showSpeechBubble(player: Player, message: string, duration: number?)
	local ped = activeCustomerByUserId[player.UserId]
	if not ped or not ped.model.Parent then
		return
	end
	local head = ped.model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end

	local old = head:FindFirstChild("NpcSpeechBubble")
	if old then
		old:Destroy()
	end

	local bubbleGui = Instance.new("BillboardGui")
	bubbleGui.Name = "NpcSpeechBubble"
	bubbleGui.Adornee = head
	bubbleGui.Size = UDim2.new(0, 250, 0, 74)
	bubbleGui.StudsOffset = Vector3.new(0, 4.1, 0)
	bubbleGui.MaxDistance = 48
	bubbleGui.AlwaysOnTop = true
	bubbleGui.Parent = head

	local bg = Instance.new("Frame")
	bg.Name = "BubbleFrame"
	bg.Size = UDim2.new(1, -6, 1, -14)
	bg.Position = UDim2.new(0, 3, 0, 2)
	bg.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	bg.BorderSizePixel = 0
	bg.Parent = bubbleGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(36, 40, 52)
	stroke.Thickness = 2
	stroke.Parent = bg

	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Position = UDim2.new(0.5, 0, 1, -12)
	tail.Size = UDim2.new(0, 12, 0, 12)
	tail.Rotation = 45
	tail.BackgroundColor3 = Color3.fromRGB(255, 252, 244)
	tail.BorderSizePixel = 0
	tail.ZIndex = 0
	tail.Parent = bubbleGui

	local tailStroke = Instance.new("UIStroke")
	tailStroke.Color = Color3.fromRGB(36, 40, 52)
	tailStroke.Thickness = 2
	tailStroke.Parent = tail

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -18, 1, -10)
	label.Position = UDim2.new(0, 9, 0, 5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(28, 32, 42)
	label.TextWrapped = true
	label.TextScaled = false
	label.Text = message
	label.ZIndex = 2
	label.Parent = bg

	local life = math.clamp(duration or 6.5, 2, 18)
	task.delay(life, function()
		if bubbleGui.Parent then
			bubbleGui:Destroy()
		end
	end)
end

function NpcQueueService.clearSpeechBubble(player: Player)
	local ped = activeCustomerByUserId[player.UserId]
	if not ped or not ped.model.Parent then
		return
	end
	local head = ped.model:FindFirstChild("Head")
	local old = head and head:FindFirstChild("NpcSpeechBubble")
	if old then
		old:Destroy()
	end
end

function NpcQueueService.getQueueCount(player: Player): number
	local q = queueByUserId[player.UserId]
	return q and #q or 0
end

-- Cliente atual sai andando para a calçada e a fila avança.
function NpcQueueService.dismissNpcForPlayer(player: Player)
	local ped = activeCustomerByUserId[player.UserId]
	if not ped then
		return
	end
	NpcQueueService.clearSpeechBubble(player)
	activeCustomerByUserId[player.UserId] = nil

	local counterPos = getMainShopCounterPos()
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)

	task.spawn(function()
		ped.model.Name = "Pedestrian_" .. ped.name
		walkToAndWait(ped, doorPos, 6)
		ped.sidewalkZ = SIDEWALK_NORTH_Z
		ped.direction = math.random() < 0.5 and 1 or -1
		ped.busy = false
	end)

	repositionQueue(player.UserId)
end

local function patrolLoop()
	while true do
		for _, ped in ipairs(pedestrians) do
			if not ped.busy and ped.model.Parent and ped.hrp.Parent then
				local targetX = ped.direction > 0 and SIDEWALK_MAX_X or SIDEWALK_MIN_X
				local currentX = ped.hrp.Position.X
				if (ped.direction > 0 and currentX >= SIDEWALK_MAX_X - 4)
					or (ped.direction < 0 and currentX <= SIDEWALK_MIN_X + 4)
				then
					ped.direction = -ped.direction
					targetX = ped.direction > 0 and SIDEWALK_MAX_X or SIDEWALK_MIN_X
				end
				ped.humanoid:MoveTo(Vector3.new(targetX, PEDESTRIAN_Y, ped.sidewalkZ))
			end
		end
		task.wait(0.9)
	end
end

-- Roteiro natural: de tempos em tempos um pedestre entra na fila e, se NÃO houver negociação ativa, vai direto fazer oferta.
local function naturalArrivalLoop()
	while true do
		local waitSec = NegotiationConfig.CUSTOMER_ARRIVAL_INTERVAL_MIN
			+ math.random() * (NegotiationConfig.CUSTOMER_ARRIVAL_INTERVAL_MAX - NegotiationConfig.CUSTOMER_ARRIVAL_INTERVAL_MIN)
		task.wait(waitSec)

		for _, player in ipairs(Players:GetPlayers()) do
			NpcQueueService.enqueueCustomer(player)
		end
	end
end

local function autoServeLoop()
	while true do
		task.wait(NegotiationConfig.NEXT_CUSTOMER_DELAY_SECONDS)
		if isNegotiatingCallback and onCustomerReadyCallback then
			for _, player in ipairs(Players:GetPlayers()) do
				if not isNegotiatingCallback(player) and #getQueue(player.UserId) > 0 then
					onCustomerReadyCallback(player)
				end
			end
		end
	end
end

function NpcQueueService.Init()
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		NpcQueueService.dismissNpcForPlayer(player)
		for _, ped in ipairs(getQueue(player.UserId)) do
			ped.busy = false
		end
		queueByUserId[player.UserId] = nil
	end))
end

function NpcQueueService.Start()
	for i = 1, PEDESTRIAN_COUNT do
		local z = (i % 2 == 0) and SIDEWALK_NORTH_Z or SIDEWALK_SOUTH_Z
		local startX = -50 + (i - 1) * 20
		spawnPedestrian(startX, z)
	end
	task.spawn(patrolLoop)
	task.spawn(naturalArrivalLoop)
	task.spawn(autoServeLoop)
	Logger.info(SCOPE, string.format("NpcQueueService iniciado com %d pedestres + fila natural ativa.", #pedestrians))
end

return NpcQueueService
