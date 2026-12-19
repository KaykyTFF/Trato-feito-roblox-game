--!strict

export type ElementId = "Fire" | "Water" | "Lightning"

export type BehaviorType = "Projectile" | "Area" | "DamageOverTime" | "Beam" | "Flamethrower"

export type StatusId = "Burning" | "Wet" | "Stunned" | "Obscured"

export type StatusApplication = {
	statusId: StatusId,
	chance: number,
	duration: number,
	stacks: number?,
}

export type SpellDefinition = {
	id: string,
	name: string,
	elements: { ElementId },
	isMixed: boolean,
	unlockedByDefault: boolean,
	manaCost: number,
	cooldown: number,
	castTime: number,
	damage: number,
	behavior: BehaviorType,
	color: Color3,
	-- Parâmetros opcionais de comportamento (orientados a dados)
	projectileSpeed: number?,
	projectileRadius: number?,
	maxRange: number?,
	areaRadius: number?,
	areaDuration: number?,
	tickInterval: number?,
	knockbackForce: number?,
	bonusDamageIfWet: number?,
	bonusStunIfWetDuration: number?,
	accuracyMultiplier: number?,
	beamWidth: number?,
	cloudHeight: number?,
	liftVelocity: number?,
	channelDuration: number?,
	streamLength: number?,
	streamWidth: number?,
	statuses: { StatusApplication },
}

export type StatusDefinition = {
	id: StatusId,
	name: string,
	defaultDuration: number,
	maxStacks: number,
	tickInterval: number?,
	damagePerTickPerStack: number?,
	preventsCasting: boolean?,
	preventsMovement: boolean?,
	accuracyMultiplier: number?,
	color: Color3,
}

export type CastRequest = {
	spellId: string,
	direction: Vector3,
}

return {}
