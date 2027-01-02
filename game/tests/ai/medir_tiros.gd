extends "res://tests/lib/caso.gd"
## Medida: a que distância os bots atiram, o que as balas acertam e quantos caem num minuto.

func run() -> void:
	await play({"mode": "team_deathmatch", "bots": 9, "difficulty": 1})
	var seen := {}
	var far := [0.0, 0]
	Events.shot_fired.connect(func(who: Node, _w: WeaponData, origin: Vector3, end: Vector3) -> void:
		far[1] += 1
		var t: Variant = who.gun.target if "gun" in who else null
		if is_instance_valid(t):
			var chest: Vector3 = t.aim_point()
			var gap := chest.distance_to(origin)
			far[0] += gap
			var miss := Geometry3D.get_closest_point_to_segment(chest, origin, origin + (end - origin).normalized() * 200.0).distance_to(chest)
			var short := end.distance_to(origin) < gap - 1.0
			var key := "parou antes do alvo" if short else ("passou a menos de 0,4 m" if miss < 0.4 else ("a menos de 1 m" if miss < 1.0 else "longe"))
			seen[key] = seen.get(key, 0) + 1
		else:
			seen["sem alvo"] = seen.get("sem alvo", 0) + 1)
	var hurt := [0, 0.0, 0]
	Events.combatant_hit.connect(func(_a: Node, info: DamageInfo) -> void:
		hurt[0] += 1
		hurt[1] += info.amount)
	Events.combatant_died.connect(func(_a: Node, _i: DamageInfo) -> void: hurt[2] += 1)
	await seconds(75.0)
	print("  tiros %d, distância média %.1f m, %s" % [far[1], far[0] / maxf(1, far[1]), seen])
	print("  acertos %d, dano médio %.1f, mortes %d" % [hurt[0], hurt[1] / maxf(1, hurt[0]), hurt[2]])
	for bot in bots():
		print("    %s equipe %d em %s vida %d ação %s" % [bot.display_name, bot.team, bot.global_position.round(), bot.health, bot.brain.action])
