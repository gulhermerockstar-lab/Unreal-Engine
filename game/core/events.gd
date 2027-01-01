extends Node
## Barramento de sinais: os módulos conversam por aqui, sem se referenciar.

@warning_ignore_start("unused_signal")
## kind: "shot", "step", "impact", "explosion", "door", "reload"
signal noise_made(position: Vector3, radius: float, source: Node, kind: String)
signal shot_fired(shooter: Node, weapon: WeaponData, origin: Vector3, end: Vector3)
signal explosion(position: Vector3, radius: float)
signal combatant_hit(victim: Node, info: DamageInfo)
signal combatant_died(victim: Node, info: DamageInfo)
signal player_spawned(player: Node)
signal player_damaged(info: DamageInfo)
signal player_vitals(health: float, max_health: float, stamina: float)
signal weapon_changed(weapon: WeaponData)
signal ammo_changed(in_mag: int, reserve: int)
signal hit_marker(headshot: bool, killed: bool)
signal interact_prompt(text: String)
signal objective_changed(text: String, world_position: Variant)
signal score_changed(rows: Array)
signal message(text: String, seconds: float)
signal match_started(config: Dictionary)
signal match_ended(result: Dictionary)
signal settings_changed(key: String)
signal loading_progress(ratio: float, text: String)
