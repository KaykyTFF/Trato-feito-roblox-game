--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local SpellMixer = require(ReplicatedStorage.Shared.Features.Spells.SpellMixer)
local Spells = require(ReplicatedStorage.Shared.Config.Spells)
local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)
local Validation = require(script.Parent.Parent.Parent.Core.Validation)

local AreaBehavior = require(script.Parent.Behaviors.AreaBehavior)
local BeamBehavior = require(script.Parent.Behaviors.BeamBehavior)
local CooldownService = require(script.Parent.CooldownService)
local DamageOverTimeBehavior = require(script.Parent.Behaviors.DamageOverTimeBehavior)
local FlamethrowerBehavior = require(script.Parent.Behaviors.FlamethrowerBehavior)
local HealthService = require(script.Parent.HealthService)
local ManaService = require(script.Parent.ManaService)
local ProjectileBehavior = require(script.Parent.Behaviors.ProjectileBehavior)

type SpellDefinition = SpellTypes.SpellDefinition

local SCOPE = "SpellService"
local RATE_LIMIT_MAX_CALLS = 8
local RATE_LIMIT_WINDOW_SECONDS = 1
local ORIGIN_OFFSET_STUDS = 2.5

local SpellService = {
	Name = "SpellService",
}

local janitor = Janitor.new()
local unlockedByPlayer: { [number]: { [string]: boolean } } = {}
local castEvent: RemoteEvent? = nil
local mixEvent: RemoteEvent? = nil
local feedbackEvent: RemoteEvent? = nil
local spellEffectEvent: RemoteEvent? = nil
local statusHook: ((target: Model, spell: SpellDefinition, hitPos: Vector3) -> ())? = nil
local isStunnedHook: ((model: Model) -> boolean)? = nil
local accuracyHook: ((model: Model) -> number)? = nil

local function sendFeedback(player: Player, ok: boolean, message: string, spellId: string?)
	if feedbackEvent then
		feedbackEvent:FireClient(player, ok, message, spellId)
	end
end

local function isFiniteVector3(value: unknown): boolean
	if typeof(value) ~= "Vector3" then
		return false
	end
	local v = value :: Vector3
	if v.X ~= v.X or v.Y ~= v.Y or v.Z ~= v.Z then
		return false
	end
	if math.abs(v.X) == math.huge or math.abs(v.Y) == math.huge or math.abs(v.Z) == math.huge then
		return false
	end
	return v.Magnitude > 0.01
end

local function initPlayerSpells(player: Player)
	local map: { [string]: boolean } = {}
	for id, def in pairs(Spells) do
		if def.unlockedByDefault then
			map[id] = true
		end
	end
	unlockedByPlayer[player.UserId] = map
end

local function canCastSpell(player: Player, spell: SpellDefinition): (boolean, string?)
	local unlocked = unlockedByPlayer[player.UserId]
	if not unlocked then
		return false, "Dados do jogador ainda não carregados."
	end

	-- Para magias misturadas, verifica se os dois elementos base estão desbloqueados.
	if spell.isMixed then
		local resolved, err = SpellMixer.resolve(spell.elements[1], spell.elements[2], unlocked)
		if not resolved or resolved.id ~= spell.id then
			return false, err or "Você não pode lançar esta mistura."
		end
	elseif not unlocked[spell.id] then
		return false, string.format("Magia '%s' não desbloqueada.", spell.name)
	end

	return true, nil
end

local function handleHit(caster: Player, target: Model, spell: SpellDefinition, hitPos: Vector3, dir: Vector3)
	HealthService.applyDamage(target, spell.damage, caster, hitPos)

	if spell.knockbackForce and spell.knockbackForce > 0 then
		HealthService.applyKnockback(target, dir, spell.knockbackForce)
	end

	if spell.liftVelocity and spell.liftVelocity > 0 then
		HealthService.applyLift(target, spell.liftVelocity)
	end

	if statusHook then
		statusHook(target, spell, hitPos)
	end

	if spellEffectEvent then
		spellEffectEvent:FireAllClients("Hit", spell.id, hitPos, spell.color, caster.Character)
	end
end

local function applyAccuracySpread(casterModel: Model, direction: Vector3): Vector3
	if not accuracyHook then
		return direction.Unit
	end
	local accuracy = accuracyHook(casterModel)
	if accuracy >= 1 then
		return direction.Unit
	end
	local maxSpread = (1 - accuracy) * 0.45
	local offset = Vector3.new(
		(math.random() * 2 - 1) * maxSpread,
		(math.random() * 2 - 1) * (maxSpread * 0.5),
		(math.random() * 2 - 1) * maxSpread
	)
	local adjusted = direction.Unit + offset
	if adjusted.Magnitude < 0.01 then
		return direction.Unit
	end
	return adjusted.Unit
end

local function handleCastRequest(player: Player, spellId: unknown, direction: unknown)
	if not Validation.checkRateLimit(player, "CastSpell", RATE_LIMIT_MAX_CALLS, RATE_LIMIT_WINDOW_SECONDS) then
		return
	end
	if not Validation.isValidString(spellId, 32) then
		return
	end
	if not isFiniteVector3(direction) then
		return
	end

	local spell = Spells[spellId :: string]
	if not spell then
		sendFeedback(player, false, "Magia inválida.", spellId :: string)
		return
	end

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not hrp or not hrp:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return
	end

	if isStunnedHook and isStunnedHook(character) then
		sendFeedback(player, false, "Você está atordoado!", spell.id)
		return
	end

	local allowed, reason = canCastSpell(player, spell)
	if not allowed then
		sendFeedback(player, false, reason or "Magia bloqueada.", spell.id)
		return
	end

	if not CooldownService.isReady(player, spell.id) then
		local remaining = CooldownService.getRemaining(player, spell.id)
		sendFeedback(player, false, string.format("Em recarga (%.1fs).", remaining), spell.id)
		return
	end

	if not ManaService.consume(player, spell.manaCost) then
		sendFeedback(player, false, "Mana insuficiente.", spell.id)
		return
	end

	CooldownService.start(player, spell.id, spell.cooldown)

	local aimDir = applyAccuracySpread(character, direction :: Vector3)
	local origin = hrp.Position + aimDir * ORIGIN_OFFSET_STUDS

	if spell.castTime > 0 then
		task.wait(spell.castTime)
		if not character.Parent or humanoid.Health <= 0 then
			return
		end
		origin = hrp.Position + aimDir * ORIGIN_OFFSET_STUDS
	end

	if spellEffectEvent then
		spellEffectEvent:FireAllClients("Cast", spell.id, origin, spell.color, character)
	end

	if spell.behavior == "Projectile" then
		ProjectileBehavior.execute(character, origin, aimDir, spell, function(target, hitPos, dir)
			handleHit(player, target, spell, hitPos, dir)
		end)
	elseif spell.behavior == "Flamethrower" then
		if spellEffectEvent then
			spellEffectEvent:FireAllClients("Stream", spell.id, origin, spell.color, character)
		end
		FlamethrowerBehavior.execute(
			character,
			spell,
			function(target, hitPos, dir)
				handleHit(player, target, spell, hitPos, dir)
			end,
			function()
				return isStunnedHook ~= nil and isStunnedHook(character)
			end
		)
	elseif spell.behavior == "Beam" then
		BeamBehavior.execute(
			character,
			origin,
			aimDir,
			spell,
			function(target, hitPos, dir)
				handleHit(player, target, spell, hitPos, dir)
			end,
			function(beamOrigin, beamEnd)
				if spellEffectEvent then
					spellEffectEvent:FireAllClients("Beam", spell.id, beamOrigin, spell.color, character, beamEnd)
				end
			end
		)
	elseif spell.behavior == "Area" or spell.behavior == "DamageOverTime" then
		local range = math.min(spell.maxRange or 35, 50)
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = { character }
		local rayResult = workspace:Raycast(origin, aimDir * range, rayParams)
		local center = rayResult and rayResult.Position or (origin + aimDir * (range * 0.55))

		if spell.behavior == "Area" then
			AreaBehavior.execute(character, center, spell, function(target, hitPos, dir)
				handleHit(player, target, spell, hitPos, dir)
			end)
		else
			DamageOverTimeBehavior.execute(
				character,
				center,
				spell,
				function(target, hitPos, dir)
					handleHit(player, target, spell, hitPos, dir)
				end,
				function(cloudPos, strikePos)
					if spellEffectEvent then
						spellEffectEvent:FireAllClients("Bolt", spell.id, cloudPos, spell.color, character, strikePos)
					end
				end
			)
		end
	else
		Logger.warn(SCOPE, string.format("Behavior desconhecido '%s' na magia '%s'.", tostring(spell.behavior), spell.id))
	end

	sendFeedback(player, true, string.format("%s lançada!", spell.name), spell.id)
end

local function handleMixRequest(player: Player, idA: unknown, idB: unknown)
	if not Validation.checkRateLimit(player, "MixSpell", RATE_LIMIT_MAX_CALLS, RATE_LIMIT_WINDOW_SECONDS) then
		return
	end
	if not Validation.isValidString(idA, 32) or not Validation.isValidString(idB, 32) then
		return
	end

	local unlocked = unlockedByPlayer[player.UserId]
	local mixed, err = SpellMixer.resolve(idA :: string, idB :: string, unlocked)
	if not mixed then
		sendFeedback(player, false, err or "Falha ao misturar.", nil)
		return
	end

	sendFeedback(player, true, string.format("Mistura pronta: %s!", mixed.name), mixed.id)
end

-- Permite que StatusService conecte reações e checagens sem criar dependência circular.
function SpellService.setStatusHooks(
	onApply: (target: Model, spell: SpellDefinition, hitPos: Vector3) -> (),
	onCheckStunned: (model: Model) -> boolean,
	onGetAccuracy: (model: Model) -> number
)
	statusHook = onApply
	isStunnedHook = onCheckStunned
	accuracyHook = onGetAccuracy
end

function SpellService.getUnlockedSpells(player: Player): { [string]: boolean }
	return unlockedByPlayer[player.UserId] or {}
end

function SpellService.Init()
	castEvent = Remotes.getEvent("CastSpell")
	mixEvent = Remotes.getEvent("MixSpell")
	feedbackEvent = Remotes.getEvent("SpellFeedback")
	spellEffectEvent = Remotes.getEvent("SpellEffect")

	janitor:add(Players.PlayerAdded:Connect(initPlayerSpells))
	janitor:add(Players.PlayerRemoving:Connect(function(player)
		unlockedByPlayer[player.UserId] = nil
		Validation.clearPlayer(player.UserId)
	end))

	if castEvent then
		janitor:add(castEvent.OnServerEvent:Connect(handleCastRequest))
	end
	if mixEvent then
		janitor:add(mixEvent.OnServerEvent:Connect(handleMixRequest))
	end
end

function SpellService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		initPlayerSpells(player)
	end
	Logger.info(SCOPE, "SpellService iniciado.")
end

return SpellService
