--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local Remotes = require(ReplicatedStorage.Shared.Remotes.Remotes)
local SpellTypes = require(ReplicatedStorage.Shared.Types.SpellTypes)
local SpellVfxPresets = require(ReplicatedStorage.Shared.Features.Spells.SpellVfxPresets)
local Statuses = require(ReplicatedStorage.Shared.Config.Statuses)

local SpellAnimationController = require(script.Parent.SpellAnimationController)

type SpellVfxPreset = SpellVfxPresets.SpellVfxPreset

local SCOPE = "SpellVfxController"

local SpellVfxController = {
	Name = "SpellVfxController",
}

local janitor = Janitor.new()
local statusHighlights: { [Model]: Highlight } = {}
local statusAttachments: { [Model]: { [string]: Instance } } = {}

-- Estado de micro-shake da câmera local
local shakeTimeRemaining = 0
local shakeIntensity = 0
local shakeDurationTotal = 0.2

local function getEffectsFolder(): Folder
	local existing = Workspace:FindFirstChild("Effects")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Effects"
	folder.Parent = Workspace
	return folder
end

local function makeVfxPart(name: string, shape: Enum.PartType, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material, transparency: number?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0.15
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = getEffectsFolder()
	return p
end

local function tweenAndDestroy(inst: Instance, info: TweenInfo, props: { [string]: any })
	local tween = TweenService:Create(inst, info, props)
	tween:Play()
	tween.Completed:Connect(function()
		if inst.Parent then
			inst:Destroy()
		end
	end)
end

local function triggerCameraShake(position: Vector3, intensity: number, duration: number)
	local player = Players.LocalPlayer
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end
	local dist = (hrp.Position - position).Magnitude
	local falloff = math.clamp(1 - (dist / 85), 0, 1)
	local scaled = intensity * falloff
	if scaled <= 0.02 then
		return
	end
	if scaled >= shakeIntensity or shakeTimeRemaining <= 0 then
		shakeIntensity = scaled
		shakeDurationTotal = math.max(0.05, duration)
		shakeTimeRemaining = shakeDurationTotal
	end
end

local function spawnRing(center: Vector3, startDiameter: number, endDiameter: number, color: Color3, duration: number, vertical: boolean?)
	local ring = makeVfxPart(
		"SpellRingVfx",
		Enum.PartType.Cylinder,
		Vector3.new(0.22, startDiameter, startDiameter),
		center,
		color,
		Enum.Material.Neon,
		0.15
	)
	if vertical then
		ring.CFrame = CFrame.new(center)
	else
		ring.CFrame = CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
	end
	tweenAndDestroy(ring, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.06, endDiameter, endDiameter),
		Transparency = 1,
	})
end

local function spawnParticleBurst(center: Vector3, color: Color3, count: number, spread: number, rise: number, size: number, duration: number)
	for _ = 1, count do
		local p = makeVfxPart(
			"SpellSpark",
			Enum.PartType.Ball,
			Vector3.new(size, size, size),
			center,
			color,
			Enum.Material.Neon,
			0.1
		)
		local offset = Vector3.new(
			(math.random() * 2 - 1) * spread,
			math.random() * rise,
			(math.random() * 2 - 1) * spread
		)
		tweenAndDestroy(p, TweenInfo.new(duration + math.random() * 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = center + offset,
			Size = Vector3.new(0.08, 0.08, 0.08),
			Transparency = 1,
		})
	end
end

local function spawnLightningBolt(startPos: Vector3, endPos: Vector3, color: Color3, segments: number, duration: number, thickness: number)
	local lastPos = startPos
	for i = 1, segments do
		local t = i / segments
		local nextPos = startPos:Lerp(endPos, t)
		if i < segments then
			nextPos += Vector3.new(
				(math.random() * 2 - 1) * 1.4,
				(math.random() * 2 - 1) * 0.9,
				(math.random() * 2 - 1) * 1.4
			)
		end
		local dist = (nextPos - lastPos).Magnitude
		if dist > 0.05 then
			local seg = makeVfxPart(
				"LightningSegment",
				Enum.PartType.Block,
				Vector3.new(thickness, thickness, dist),
				(lastPos + nextPos) * 0.5,
				color,
				Enum.Material.Neon,
				0.05
			)
			seg.CFrame = CFrame.lookAt((lastPos + nextPos) * 0.5, nextPos)
			tweenAndDestroy(seg, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
				Transparency = 1,
				Size = Vector3.new(thickness * 0.25, thickness * 0.25, dist),
			})
		end
		lastPos = nextPos
	end
end

local function playCastVfx(position: Vector3, preset: SpellVfxPreset)
	-- Esfera de energia no ponto de conjuração
	local orb = makeVfxPart(
		"SpellCastOrb",
		Enum.PartType.Ball,
		Vector3.new(0.8, 0.8, 0.8),
		position,
		preset.primaryColor,
		Enum.Material.Neon,
		0.2
	)
	local endOrbSize = preset.hitStyle == "PlasmaNova" and 4.4 or 2.8
	tweenAndDestroy(orb, TweenInfo.new(preset.castDuration * 0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(endOrbSize, endOrbSize, endOrbSize),
		Transparency = 1,
	})

	-- Anel de conjuração vertical (sigilo)
	spawnRing(position, 0.8, preset.ringSize * 0.65, preset.secondaryColor, preset.castDuration * 0.8, true)

	if preset.hitStyle == "PlasmaNova" then
		spawnRing(position, 4.5, 0.8, preset.primaryColor, preset.castDuration * 0.85, true)
	elseif preset.hitStyle == "StormTempest" then
		spawnParticleBurst(position, preset.secondaryColor, 6, 2.5, 4.0, 0.35, 0.35)
	end
end

local function playHitVfx(position: Vector3, preset: SpellVfxPreset)
	local style = preset.hitStyle

	if style == "FireBurst" then
		local core = makeVfxPart("FireCore", Enum.PartType.Ball, Vector3.new(1.5, 1.5, 1.5), position, preset.secondaryColor, Enum.Material.Neon, 0.1)
		tweenAndDestroy(core, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(preset.ringSize * 0.8, preset.ringSize * 0.8, preset.ringSize * 0.8),
			Color = preset.primaryColor,
			Transparency = 1,
		})
		spawnRing(position, 1.2, preset.ringSize, preset.primaryColor, 0.32, false)
		spawnParticleBurst(position, preset.primaryColor, preset.particleCount, 5.2, 5.8, 0.45, 0.42)

	elseif style == "WaterSplash" then
		spawnRing(position, 1.0, preset.ringSize, preset.primaryColor, 0.38, false)
		spawnRing(position + Vector3.new(0, 0.25, 0), 0.8, preset.ringSize * 0.72, preset.secondaryColor, 0.3, false)
		spawnParticleBurst(position, preset.secondaryColor, preset.particleCount, 6.0, 4.5, 0.38, 0.4)

	elseif style == "LightningStrike" then
		-- Impacto do feixe de Raio (sem raio extra do céu, pois agora é um feixe direto)
		spawnRing(position, 0.8, preset.ringSize, preset.primaryColor, 0.24, false)
		spawnParticleBurst(position, preset.secondaryColor, preset.particleCount, 4.8, 3.0, 0.3, 0.28)

	elseif style == "SteamCloud" then
		for i = 1, 7 do
			local angle = (i / 7) * math.pi * 2
			local puffOffset = Vector3.new(math.cos(angle) * 3.5, math.random() * 1.4, math.sin(angle) * 3.5)
			local puff = makeVfxPart(
				"SteamPuff",
				Enum.PartType.Ball,
				Vector3.new(3.0, 2.2, 3.0),
				position + puffOffset,
				preset.primaryColor,
				Enum.Material.SmoothPlastic,
				0.48
			)
			tweenAndDestroy(puff, TweenInfo.new(0.85, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Position = position + puffOffset + Vector3.new(0, 4.2, 0),
				Size = Vector3.new(7.5, 5.2, 7.5),
				Transparency = 1,
			})
		end
		spawnRing(position, 2.0, preset.ringSize, preset.secondaryColor, 0.6, false)

	elseif style == "PlasmaNova" then
		local nova = makeVfxPart("PlasmaNova", Enum.PartType.Ball, Vector3.new(2.0, 2.0, 2.0), position, preset.secondaryColor, Enum.Material.Neon, 0.05)
		tweenAndDestroy(nova, TweenInfo.new(0.42, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out), {
			Size = Vector3.new(preset.ringSize * 0.9, preset.ringSize * 0.9, preset.ringSize * 0.9),
			Color = preset.primaryColor,
			Transparency = 1,
		})
		spawnRing(position, 1.5, preset.ringSize * 1.15, preset.primaryColor, 0.4, false)
		spawnRing(position, 1.2, preset.ringSize * 0.9, preset.secondaryColor, 0.34, true)
		spawnParticleBurst(position, preset.primaryColor, preset.particleCount, 9.0, 7.5, 0.52, 0.55)

	elseif style == "StormTempest" then
		-- Raio principal já vem do evento "Bolt" da nuvem; aqui fazemos o splash elétrico no chão
		spawnRing(position, 1.5, preset.ringSize * 0.72, preset.primaryColor, 0.35, false)
		spawnParticleBurst(position, preset.primaryColor, 10, 5.5, 4.0, 0.36, 0.35)
	end

	triggerCameraShake(position, preset.shakeIntensity, preset.shakeDuration)
end

local function spawnEnergyBeam(startPos: Vector3, endPos: Vector3, preset: SpellVfxPreset, width: number, isPurplePlasma: boolean)
	local dist = (endPos - startPos).Magnitude
	if dist < 0.1 then
		return
	end
	local mid = (startPos + endPos) * 0.5
	local lookCF = CFrame.lookAt(mid, endPos) * CFrame.Angles(0, math.rad(90), 0)
	local duration = isPurplePlasma and 0.48 or 0.24

	-- Tubo externo brilhante (feixe principal)
	local outer = makeVfxPart(
		"EnergyBeamOuter",
		Enum.PartType.Cylinder,
		Vector3.new(dist, width, width),
		mid,
		preset.primaryColor,
		Enum.Material.Neon,
		isPurplePlasma and 0.18 or 0.28
	)
	outer.CFrame = lookCF
	tweenAndDestroy(outer, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(dist, width * 1.9, width * 1.9),
		Transparency = 1,
	})

	-- Núcleo branco/secundário intenso
	local coreWidth = width * 0.46
	local core = makeVfxPart(
		"EnergyBeamCore",
		Enum.PartType.Cylinder,
		Vector3.new(dist, coreWidth, coreWidth),
		mid,
		preset.secondaryColor,
		Enum.Material.Neon,
		0.05
	)
	core.CFrame = lookCF
	tweenAndDestroy(core, TweenInfo.new(duration * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(dist, 0.08, 0.08),
		Transparency = 1,
	})

	-- Detalhes extras ao longo do feixe
	if isPurplePlasma then
		-- Anéis cruzando o feixe roxo de Plasma
		local ringCount = math.clamp(math.floor(dist / 14), 2, 7)
		for i = 1, ringCount do
			local t = i / (ringCount + 1)
			local ringPos = startPos:Lerp(endPos, t)
			local ring = makeVfxPart(
				"PlasmaBeamRing",
				Enum.PartType.Cylinder,
				Vector3.new(0.4, width * 1.1, width * 1.1),
				ringPos,
				preset.secondaryColor,
				Enum.Material.Neon,
				0.15
			)
			ring.CFrame = CFrame.lookAt(ringPos, endPos) * CFrame.Angles(0, math.rad(90), 0)
			tweenAndDestroy(ring, TweenInfo.new(duration * 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.15, width * 3.4, width * 3.4),
				Transparency = 1,
			})
		end
	else
		-- Arcos elétricos acompanhando o feixe de Raio
		spawnLightningBolt(startPos, endPos, preset.secondaryColor, 6, 0.18, 0.16)
	end

	triggerCameraShake(endPos, preset.shakeIntensity, preset.shakeDuration)
end

local function spawnFlamethrowerStream(casterModel: Model?, spellId: string, preset: SpellVfxPreset)
	if not casterModel or not casterModel.Parent then
		return
	end
	local isPlus = spellId == "FirePlus"
	local duration = preset.castDuration
	local length = isPlus and 28 or 22
	local elapsed = 0
	local spawnAccumulator = 0
	local spawnInterval = 0.04

	local conn: RBXScriptConnection? = nil
	local function stop()
		if conn then
			conn:Disconnect()
			conn = nil
		end
	end

	conn = RunService.Heartbeat:Connect(function(dt)
		if not casterModel.Parent then
			stop()
			return
		end
		local humanoid = casterModel:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			stop()
			return
		end

		elapsed += dt
		spawnAccumulator += dt

		if spawnAccumulator >= spawnInterval then
			spawnAccumulator -= spawnInterval
			local hand = casterModel:FindFirstChild("RightHand") or casterModel:FindFirstChild("Right Arm")
			local hrp = casterModel:FindFirstChild("HumanoidRootPart")
			local lookDir = (hrp and hrp:IsA("BasePart")) and hrp.CFrame.LookVector or Vector3.new(0, 0, -1)
			local startPos = (hand and hand:IsA("BasePart"))
				and (hand.Position + lookDir * 0.65)
				or ((hrp and hrp:IsA("BasePart")) and (hrp.Position + lookDir * 2.0) or casterModel:GetPivot().Position)

			local spread = isPlus and 2.8 or 2.0
			local endPos = startPos
				+ lookDir * (length * (0.78 + math.random() * 0.28))
				+ Vector3.new(
					(math.random() * 2 - 1) * spread,
					(math.random() * 2 - 0.6) * (spread * 0.6),
					(math.random() * 2 - 1) * spread
				)

			local puff = makeVfxPart(
				"FlameStreamPuff",
				Enum.PartType.Ball,
				Vector3.new(0.75, 0.75, 0.75),
				startPos,
				preset.secondaryColor,
				Enum.Material.Neon,
				0.15
			)
			local endSize = isPlus and 3.8 or 2.8
			tweenAndDestroy(puff, TweenInfo.new(0.36 + math.random() * 0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = endPos,
				Size = Vector3.new(endSize, endSize, endSize),
				Color = preset.primaryColor,
				Transparency = 1,
			})
		end

		if elapsed >= duration then
			stop()
		end
	end)
end

local function handleSpellEffect(
	kind: string,
	spellId: string,
	position: Vector3,
	_color: Color3,
	casterModel: Model?,
	endPos: Vector3?
)
	local preset = SpellVfxPresets[spellId]
	if not preset then
		return
	end
	if kind == "Cast" then
		if casterModel then
			SpellAnimationController.playCast(casterModel, spellId)
		end
		playCastVfx(position, preset)
	elseif kind == "Stream" then
		spawnFlamethrowerStream(casterModel, spellId, preset)
	elseif kind == "Beam" and endPos then
		local isPlasma = spellId == "Plasma"
		local width = isPlasma and 2.5 or (spellId == "LightningPlus" and 1.35 or 0.85)
		spawnEnergyBeam(position, endPos, preset, width, isPlasma)
	elseif kind == "Bolt" and endPos then
		spawnLightningBolt(position, endPos, preset.secondaryColor, 7, 0.24, 0.34)
		spawnRing(endPos, 1.0, 9.0, preset.primaryColor, 0.28, false)
		spawnParticleBurst(endPos, preset.secondaryColor, 8, 3.8, 2.5, 0.32, 0.28)
		triggerCameraShake(endPos, preset.shakeIntensity * 0.65, 0.16)
	elseif kind == "Hit" then
		playHitVfx(position, preset)
	end
end

local function clearStatusVisual(model: Model, statusId: string)
	local map = statusAttachments[model]
	if map and map[statusId] then
		map[statusId]:Destroy()
		map[statusId] = nil
	end
end

local function ensureStatusEmitter(model: Model, statusId: SpellTypes.StatusId, color: Color3)
	clearStatusVisual(model, statusId)
	local anchor = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso") or model.PrimaryPart
	if not anchor or not anchor:IsA("BasePart") then
		return
	end

	local att = Instance.new("Attachment")
	att.Name = "StatusVfx_" .. statusId
	if statusId == "Stunned" then
		att.Position = Vector3.new(0, 3.2, 0)
	end
	att.Parent = anchor

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = statusId == "Burning" and 0.9 or (statusId == "Stunned" and 1.0 or 0.35)
	emitter.Parent = att

	if statusId == "Burning" then
		emitter.Rate = 18
		emitter.Lifetime = NumberRange.new(0.4, 0.75)
		emitter.Speed = NumberRange.new(2.5, 5.0)
		emitter.SpreadAngle = Vector2.new(35, 35)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.05) })
	elseif statusId == "Wet" then
		emitter.Rate = 14
		emitter.Lifetime = NumberRange.new(0.45, 0.8)
		emitter.Speed = NumberRange.new(0.5, 1.8)
		emitter.Acceleration = Vector3.new(0, -18, 0)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.Size = NumberSequence.new(0.28)
	elseif statusId == "Stunned" then
		emitter.Rate = 16
		emitter.Lifetime = NumberRange.new(0.3, 0.5)
		emitter.Speed = NumberRange.new(2.0, 3.5)
		emitter.SpreadAngle = Vector2.new(180, 20)
		emitter.Size = NumberSequence.new(0.32)
	else
		-- Obscured (Vapor)
		emitter.Rate = 12
		emitter.Lifetime = NumberRange.new(0.7, 1.1)
		emitter.Speed = NumberRange.new(1.0, 2.2)
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.6) })
	end

	local map = statusAttachments[model]
	if not map then
		map = {}
		statusAttachments[model] = map
	end
	map[statusId] = att
end

local function handleStatusChanged(model: Model, statusId: SpellTypes.StatusId, stacks: number, _duration: number)
	if not model or not model.Parent then
		return
	end
	if stacks <= 0 then
		clearStatusVisual(model, statusId)
		local map = statusAttachments[model]
		if not map or next(map) == nil then
			local existing = statusHighlights[model]
			if existing then
				existing:Destroy()
				statusHighlights[model] = nil
			end
		end
		return
	end

	local def = Statuses[statusId]
	if not def then
		return
	end

	local hl = statusHighlights[model]
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = "StatusHighlight"
		hl.FillTransparency = 0.72
		hl.OutlineTransparency = 0.2
		hl.Parent = model
		statusHighlights[model] = hl
	end
	hl.FillColor = def.color
	hl.OutlineColor = def.color

	ensureStatusEmitter(model, statusId, def.color)
end

function SpellVfxController.Init()
	local effectEvent = Remotes.getEvent("SpellEffect")
	local statusEvent = Remotes.getEvent("StatusChanged")

	janitor:add(effectEvent.OnClientEvent:Connect(handleSpellEffect))
	janitor:add(statusEvent.OnClientEvent:Connect(handleStatusChanged))
end

function SpellVfxController.Start()
	janitor:add(RunService.RenderStepped:Connect(function(dt)
		if shakeTimeRemaining <= 0 then
			return
		end
		shakeTimeRemaining = math.max(0, shakeTimeRemaining - dt)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local ratio = shakeTimeRemaining / shakeDurationTotal
		local mag = shakeIntensity * ratio
		local offset = Vector3.new(
			(math.random() * 2 - 1) * mag,
			(math.random() * 2 - 1) * mag,
			0
		)
		camera.CFrame = camera.CFrame * CFrame.new(offset)
	end))

	Logger.info(SCOPE, "SpellVfxController iniciado com VFX e status únicos por magia.")
end

return SpellVfxController
