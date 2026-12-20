--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local NegotiationConfig = require(ReplicatedStorage.Shared.Config.Negotiation)
local PawnDataService = require(script.Parent.PawnDataService)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)

type QueuedNpc = {
	name: string,
	model: Model,
	humanoid: Humanoid,
	hrp: BasePart,
	despawning: boolean,
}

local SCOPE = "NpcQueueService"
local GROUP_PLAYERS = "Players"
local GROUP_NPC_GHOST = "ShopNpcGhost"   -- chegando/saindo: atravessa jogadores e outros NPCs
local GROUP_NPC_QUEUED = "ShopNpcQueued" -- na fila/balcão: jogador atravessa, NPCs NÃO empilham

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

local SIDEWALK_NORTH_Z = -15
local PEDESTRIAN_Y = 3.6
local WALK_SPEED = 10
local DEFAULT_R15_IDLE_ANIM_ID = "rbxassetid://507766666"
local DEFAULT_R15_WALK_ANIM_ID = "rbxassetid://507777826"

local NpcQueueService = {
	Name = "NpcQueueService",
}

local janitor = Janitor.new()
local queueByUserId: { [number]: { QueuedNpc } } = {}
local activeCustomerByUserId: { [number]: QueuedNpc } = {}
local npcsFolder: Folder? = nil
local onCustomerReadyCallback: ((player: Player) -> ())? = nil
local isNegotiatingCallback: ((player: Player) -> boolean)? = nil

local function registerGroupSafe(name: string)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
end

-- Configura grupos de colisão:
-- Jogadores atravessam NPCs (modo "fantasma"); NPCs dentro da fila colidem apenas entre si para não stackar.
local function setupCollisionGroups()
	registerGroupSafe(GROUP_PLAYERS)
	registerGroupSafe(GROUP_NPC_GHOST)
	registerGroupSafe(GROUP_NPC_QUEUED)

	pcall(function()
		PhysicsService:CollisionGroupSetCollidable(GROUP_PLAYERS, GROUP_NPC_GHOST, false)
		PhysicsService:CollisionGroupSetCollidable(GROUP_PLAYERS, GROUP_NPC_QUEUED, false)
		PhysicsService:CollisionGroupSetCollidable(GROUP_NPC_GHOST, GROUP_NPC_GHOST, false)
		PhysicsService:CollisionGroupSetCollidable(GROUP_NPC_GHOST, GROUP_NPC_QUEUED, false)
		PhysicsService:CollisionGroupSetCollidable(GROUP_NPC_QUEUED, GROUP_NPC_QUEUED, true)
	end)
end

local function setModelCollisionGroup(model: Model, groupName: string)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.CollisionGroup = groupName
		end
	end
end

local function bindPlayerCollisions(player: Player)
	local function applyToChar(character: Model)
		setModelCollisionGroup(character, GROUP_PLAYERS)
		character.DescendantAdded:Connect(function(inst)
			if inst:IsA("BasePart") then
				inst.CollisionGroup = GROUP_PLAYERS
			end
		end)
	end
	if player.Character then
		applyToChar(player.Character)
	end
	player.CharacterAdded:Connect(applyToChar)
end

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

	local spacing = NegotiationConfig.QUEUE_SLOT_SPACING
	return basePos + Vector3.new(0, 0, (slotIndex - 1) * spacing)
end

local function getQueue(userId: number): { QueuedNpc }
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

local function attachNameTag(model: Model, npcName: string)
	local head = model:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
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

-- Cria um NPC sob demanda próximo à porta da loja (sem patrulha ociosa pelo mapa).
local function spawnCustomerNearDoor(): QueuedNpc?
	local npcName = FIRST_NAMES[math.random(1, #FIRST_NAMES)]
	local counterPos = getMainShopCounterPos()
	local side = math.random() < 0.5 and -1 or 1
	local spawnX = counterPos.X + side * NegotiationConfig.NPC_SPAWN_OFFSET_X

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(buildRandomDescription(), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		return nil
	end

	model.Name = "Customer_" .. npcName
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not hrp or not hrp:IsA("BasePart") then
		model:Destroy()
		return nil
	end

	humanoid.WalkSpeed = WALK_SPEED
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	-- Desliga estados inúteis para economizar CPU no servidor (roblox-npc-ai)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)

	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	setModelCollisionGroup(model, GROUP_NPC_GHOST)
	model:PivotTo(CFrame.new(spawnX, PEDESTRIAN_Y, SIDEWALK_NORTH_Z))
	model.Parent = getNpcsFolder()
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	attachWalkAnimation(humanoid)
	attachNameTag(model, npcName)

	return {
		name = npcName,
		model = model,
		humanoid = humanoid,
		hrp = hrp,
		despawning = false,
	}
end

local function walkToAndWait(npc: QueuedNpc, target: Vector3, timeoutSeconds: number): boolean
	if not npc.model.Parent or not npc.hrp.Parent then
		return false
	end
	npc.humanoid:MoveTo(target)
	local elapsed = 0
	while elapsed < timeoutSeconds and npc.model.Parent and npc.hrp.Parent do
		local dist = (Vector3.new(npc.hrp.Position.X, 0, npc.hrp.Position.Z) - Vector3.new(target.X, 0, target.Z)).Magnitude
		if dist <= 1.8 then
			return true
		end
		task.wait(0.15)
		elapsed += 0.15
	end
	return false
end

local function clearHeadOverlays(model: Model)
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	local bubble = head:FindFirstChild("NpcSpeechBubble")
	if bubble then
		bubble:Destroy()
	end
	local tag = head:FindFirstChild("NpcNameTag")
	if tag then
		tag:Destroy()
	end
end

local function despawnNpcAfterExit(npc: QueuedNpc)
	if npc.despawning then
		return
	end
	npc.despawning = true
	clearHeadOverlays(npc.model)
	setModelCollisionGroup(npc.model, GROUP_NPC_GHOST)

	local counterPos = getMainShopCounterPos()
	local side = math.random() < 0.5 and -1 or 1
	local exitPos = Vector3.new(counterPos.X + side * NegotiationConfig.NPC_SPAWN_OFFSET_X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)

	task.spawn(function()
		walkToAndWait(npc, doorPos, 5)
		walkToAndWait(npc, exitPos, 5)
		task.wait(NegotiationConfig.NPC_DESPAWN_DELAY_SECONDS)
		if npc.model.Parent then
			npc.model:Destroy()
		end
	end)
end

local function repositionQueue(userId: number)
	local queue = getQueue(userId)
	local counterPos = getMainShopCounterPos()
	for i, npc in ipairs(queue) do
		local slotPos = getQueueSlotPosition(i + 1)
		task.spawn(function()
			walkToAndWait(npc, slotPos, 6)
			if npc.model.Parent and npc.hrp.Parent and not npc.despawning then
				setModelCollisionGroup(npc.model, GROUP_NPC_QUEUED)
				npc.hrp.CFrame = CFrame.lookAt(npc.hrp.Position, Vector3.new(counterPos.X, npc.hrp.Position.Y, counterPos.Z))
			end
		end)
	end
end

-- Spawna um novo cliente APENAS se a fila do jogador ainda não estiver cheia.
function NpcQueueService.enqueueCustomer(player: Player): boolean
	local queue = getQueue(player.UserId)
	local maxSize = getMaxQueueSize(player)
	if #queue >= maxSize then
		return false
	end

	local npc = spawnCustomerNearDoor()
	if not npc then
		return false
	end

	table.insert(queue, npc)
	local slotIndex = #queue
	local slotPos = getQueueSlotPosition(slotIndex + (activeCustomerByUserId[player.UserId] and 1 or 0))
	local counterPos = getMainShopCounterPos()
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)

	task.spawn(function()
		walkToAndWait(npc, doorPos, 5)
		if npc.despawning or not npc.model.Parent then return end
		walkToAndWait(npc, slotPos, 5)
		if npc.despawning or not npc.model.Parent then return end
		-- Ativa colisão APENAS entre NPCs da fila (impede empilhamento); jogador continua atravessando!
		setModelCollisionGroup(npc.model, GROUP_NPC_QUEUED)
		npc.hrp.CFrame = CFrame.lookAt(npc.hrp.Position, Vector3.new(counterPos.X, npc.hrp.Position.Y, counterPos.Z))
	end)

	Logger.info(SCOPE, string.format("%s entrou na fila (%d/%d).", npc.name, #queue, maxSize))
	return true
end

-- Promove o primeiro da fila (ou spawna um na hora) até o balcão.
function NpcQueueService.spawnNpcForPlayer(player: Player, onArrived: (() -> ())?): (string, Model?)
	NpcQueueService.dismissNpcForPlayer(player)

	local queue = getQueue(player.UserId)
	local counterPos = getMainShopCounterPos()
	local doorPos = Vector3.new(counterPos.X, PEDESTRIAN_Y, SIDEWALK_NORTH_Z)
	local stopAtCounter = getQueueSlotPosition(1)

	local npc: QueuedNpc? = table.remove(queue, 1)
	if not npc then
		npc = spawnCustomerNearDoor()
	end
	if not npc then
		if onArrived then
			task.spawn(onArrived)
		end
		return FIRST_NAMES[math.random(1, #FIRST_NAMES)], nil
	end

	activeCustomerByUserId[player.UserId] = npc
	repositionQueue(player.UserId)

	task.spawn(function()
		-- Chega em modo fantasma até a vaga 1 para nunca travar na porta
		setModelCollisionGroup(npc.model, GROUP_NPC_GHOST)
		walkToAndWait(npc, doorPos, 5)
		if activeCustomerByUserId[player.UserId] ~= npc then return end
		walkToAndWait(npc, stopAtCounter, 5)
		if activeCustomerByUserId[player.UserId] ~= npc then return end
		if npc.model.Parent and npc.hrp.Parent then
			setModelCollisionGroup(npc.model, GROUP_NPC_QUEUED)
			npc.hrp.CFrame = CFrame.lookAt(npc.hrp.Position, Vector3.new(counterPos.X, npc.hrp.Position.Y, counterPos.Z))
		end
		if onArrived then
			onArrived()
		end
	end)

	return npc.name, npc.model
end

-- Exibe um balão de fala acima da cabeça do cliente ativo no balcão.
function NpcQueueService.showSpeechBubble(player: Player, message: string, duration: number?)
	local npc = activeCustomerByUserId[player.UserId]
	if not npc or not npc.model.Parent then
		return
	end
	local head = npc.model:FindFirstChild("Head")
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
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.fromRGB(36, 40, 52)
	ts.Thickness = 2
	ts.Parent = tail

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -18, 1, -10)
	label.Position = UDim2.new(0, 9, 0, 5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(28, 32, 42)
	label.TextWrapped = true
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
	local npc = activeCustomerByUserId[player.UserId]
	if not npc or not npc.model.Parent then
		return
	end
	local head = npc.model:FindFirstChild("Head")
	local old = head and head:FindFirstChild("NpcSpeechBubble")
	if old then
		old:Destroy()
	end
end

function NpcQueueService.getQueueCount(player: Player): number
	local q = queueByUserId[player.UserId]
	return q and #q or 0
end

-- Cliente atual sai como fantasma e some automaticamente pouco tempo depois.
function NpcQueueService.dismissNpcForPlayer(player: Player)
	local npc = activeCustomerByUserId[player.UserId]
	if not npc then
		return
	end
	activeCustomerByUserId[player.UserId] = nil
	despawnNpcAfterExit(npc)
	repositionQueue(player.UserId)
end

-- Roteiro natural: spawna NPCs apenas até completar a fila do jogador.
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
	setupCollisionGroups()
	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayerCollisions(player)
	end
	janitor:add(Players.PlayerAdded:Connect(bindPlayerCollisions))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		local active = activeCustomerByUserId[player.UserId]
		activeCustomerByUserId[player.UserId] = nil
		if active and active.model.Parent then
			active.model:Destroy()
		end
		for _, npc in ipairs(getQueue(player.UserId)) do
			if npc.model.Parent then
				npc.model:Destroy()
			end
		end
		queueByUserId[player.UserId] = nil
	end))
end

function NpcQueueService.Start()
	task.spawn(naturalArrivalLoop)
	task.spawn(autoServeLoop)
	Logger.info(SCOPE, "NpcQueueService iniciado (spawn sob demanda na fila + colisão fantasma p/ jogadores).")
end

return NpcQueueService
