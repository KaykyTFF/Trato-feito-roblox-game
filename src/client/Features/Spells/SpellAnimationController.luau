--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage.Shared.Modules.Janitor)
local Logger = require(ReplicatedStorage.Shared.Modules.Logger)
local SpellVfxPresets = require(ReplicatedStorage.Shared.Features.Spells.SpellVfxPresets)

type CastAnimationStyle = SpellVfxPresets.CastAnimationStyle

type JointRecord = {
	rightShoulder: Instance?,
	leftShoulder: Instance?,
	waist: Instance?,
	animator: Animator?,
}

type ActiveCastAnim = {
	character: Model,
	style: CastAnimationStyle,
	elapsed: number,
	duration: number,
	joints: JointRecord,
}

local SCOPE = "SpellAnimationController"

local SpellAnimationController = {
	Name = "SpellAnimationController",
}

local janitor = Janitor.new()
local activeAnims: { ActiveCastAnim } = {}

local function isRigJoint(inst: Instance): boolean
	return inst:IsA("AnimationConstraint") or inst:IsA("Motor6D")
end

local function findJoints(character: Model): JointRecord
	local record: JointRecord = {
		rightShoulder = nil,
		leftShoulder = nil,
		waist = nil,
		animator = character:FindFirstChildWhichIsA("Animator", true),
	}

	for _, desc in ipairs(character:GetDescendants()) do
		if isRigJoint(desc) then
			if desc.Name == "RightShoulder" then
				record.rightShoulder = desc
			elseif desc.Name == "LeftShoulder" then
				record.leftShoulder = desc
			elseif desc.Name == "Waist" then
				record.waist = desc
			end
		end
	end

	return record
end

local function applyOffset(joint: Instance?, offset: CFrame)
	if not joint then
		return
	end
	if joint:IsA("AnimationConstraint") then
		joint.Transform = offset * joint.Transform
	elseif joint:IsA("Motor6D") then
		joint.Transform = offset * joint.Transform
	end
end

local function computePose(style: CastAnimationStyle, progress: number): (CFrame, CFrame, CFrame)
	-- progress vai de 0 a 1; envelope sobe rápido e volta suavemente
	local bell = math.sin(progress * math.pi)
	local snap = math.sin(math.clamp(progress * 1.4, 0, 1) * math.pi)

	if style == "Thrust" then
		-- Soco/lançamento reto com braço direito e leve inclinação do tronco
		local right = CFrame.Angles(math.rad(95) * snap, math.rad(-10) * snap, 0)
		local left = CFrame.Angles(math.rad(-20) * bell, 0, math.rad(-12) * bell)
		local waist = CFrame.Angles(math.rad(-10) * snap, math.rad(18) * snap, 0)
		return right, left, waist
	elseif style == "WaveSweep" then
		-- Movimento fluido de varredura com os dois braços
		local sweep = math.cos(progress * math.pi * 1.3) * bell
		local right = CFrame.Angles(math.rad(65) * bell, math.rad(45) * sweep, math.rad(25) * bell)
		local left = CFrame.Angles(math.rad(65) * bell, math.rad(-45) * sweep, math.rad(-25) * bell)
		local waist = CFrame.Angles(math.rad(-6) * bell, math.rad(22) * sweep, 0)
		return right, left, waist
	elseif style == "SnapBolt" then
		-- Disparo elétrico seco para cima/frente
		local right = CFrame.Angles(math.rad(115) * snap, math.rad(-15) * snap, math.rad(12) * snap)
		local left = CFrame.Angles(math.rad(25) * bell, 0, math.rad(-25) * bell)
		local waist = CFrame.Angles(math.rad(-14) * snap, math.rad(12) * snap, 0)
		return right, left, waist
	elseif style == "OpenPush" then
		-- Empurrão amplo com as duas mãos (Vapor)
		local right = CFrame.Angles(math.rad(82) * bell, math.rad(-18) * bell, math.rad(30) * bell)
		local left = CFrame.Angles(math.rad(82) * bell, math.rad(18) * bell, math.rad(-30) * bell)
		local waist = CFrame.Angles(math.rad(-8) * bell, 0, 0)
		return right, left, waist
	elseif style == "HeavyCharge" then
		-- Recuo carregando energia e disparo explosivo (Plasma)
		if progress < 0.65 then
			local chargeT = progress / 0.65
			local right = CFrame.Angles(math.rad(55) * chargeT, math.rad(35) * chargeT, math.rad(42) * chargeT)
			local left = CFrame.Angles(math.rad(55) * chargeT, math.rad(-35) * chargeT, math.rad(-42) * chargeT)
			local waist = CFrame.Angles(math.rad(18) * chargeT, 0, 0)
			return right, left, waist
		else
			local releaseT = 1 - ((progress - 0.65) / 0.35)
			local right = CFrame.Angles(math.rad(105) * releaseT, math.rad(-15) * releaseT, 0)
			local left = CFrame.Angles(math.rad(105) * releaseT, math.rad(15) * releaseT, 0)
			local waist = CFrame.Angles(math.rad(-20) * releaseT, 0, 0)
			return right, left, waist
		end
	else
		-- SkyCall: ergue o braço direito para invocar a Tempestade
		local right = CFrame.Angles(math.rad(165) * bell, 0, math.rad(18) * bell)
		local left = CFrame.Angles(math.rad(40) * bell, 0, math.rad(-35) * bell)
		local waist = CFrame.Angles(math.rad(12) * bell, math.rad(-10) * bell, 0)
		return right, left, waist
	end
end

-- Dispara uma animação procedural de conjuração para um personagem específico.
function SpellAnimationController.playCast(character: Model?, spellId: string)
	if not character or not character.Parent then
		return
	end
	local preset = SpellVfxPresets[spellId]
	if not preset then
		return
	end

	-- Remove animação anterior do mesmo personagem para evitar sobreposição brusca.
	for i = #activeAnims, 1, -1 do
		if activeAnims[i].character == character then
			table.remove(activeAnims, i)
		end
	end

	table.insert(activeAnims, {
		character = character,
		style = preset.animationStyle,
		elapsed = 0,
		duration = preset.castDuration,
		joints = findJoints(character),
	})
end

function SpellAnimationController.Init()
	-- Pronto para uso.
end

function SpellAnimationController.Start()
	janitor:add(RunService.PreSimulation:Connect(function(dt)
		for i = #activeAnims, 1, -1 do
			local anim = activeAnims[i]
			if not anim.character.Parent then
				table.remove(activeAnims, i)
			else
				anim.elapsed += dt
				local progress = math.clamp(anim.elapsed / anim.duration, 0, 1)
				local animator = anim.joints.animator
				local throttled = animator ~= nil and animator.EvaluationThrottled

				if not throttled then
					local rightOff, leftOff, waistOff = computePose(anim.style, progress)
					applyOffset(anim.joints.rightShoulder, rightOff)
					applyOffset(anim.joints.leftShoulder, leftOff)
					applyOffset(anim.joints.waist, waistOff)
				end

				if progress >= 1 then
					table.remove(activeAnims, i)
				end
			end
		end
	end))

	Logger.info(SCOPE, "SpellAnimationController iniciado.")
end

return SpellAnimationController
