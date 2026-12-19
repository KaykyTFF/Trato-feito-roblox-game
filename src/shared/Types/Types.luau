--!strict

export type LifecycleModule = {
	Name: string,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

export type DamageInfo = {
	amount: number,
	attacker: Instance?,
	hitPosition: Vector3?,
}

export type LogLevel = "info" | "warn" | "error"

export type CleanupTask = RBXScriptConnection | Instance | (() -> ()) | { Destroy: (self: any) -> () }

return {}
