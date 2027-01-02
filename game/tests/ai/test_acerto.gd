extends "res://tests/lib/caso.gd"
## Uma bala reta no ponto de mira tem de acertar, com o alvo parado ou correndo.

func run() -> void:
	await play({"mode": "team_deathmatch", "bots": 9, "difficulty": 1})
	var hits := 0
	var tries := 0
	var parts := {}
	for round_ in 12:
		await seconds(1.0)
		for bot in bots():
			var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 1.2
			var query := PhysicsRayQueryParameters3D.create(bot.aim_point() + side, bot.aim_point() - side, Layers.HITBOX)
			query.collide_with_areas = true
			var hit: Dictionary = bot.get_world_3d().direct_space_state.intersect_ray(query)
			tries += 1
			if hit and hit.collider.get_meta("combatant") == bot:
				hits += 1
				parts[hit.collider.get_meta("part")] = parts.get(hit.collider.get_meta("part"), 0) + 1
	check(hits > tries * 0.95, "a mira no peito acerta o corpo: %d de %d %s" % [hits, tries, parts])
	# O mesmo atirador acerta o mesmo alvo quantas vezes for preciso.
	var foe: Node3D = bots(1)[0]
	Game.player.global_position = foe.global_position + Vector3(1.5, 0, 0)
	foe.health = 100000.0
	foe.set_physics_process(false)
	var count := 0
	for i in 5:
		await get_tree().physics_frame
		await get_tree().physics_frame
		var aim: Vector3 = foe.aim_point()
		var from := aim + Vector3(1.2, 0, 0)
		if Ballistics.trace(Game.player, from, Vector3.LEFT, WeaponCatalog.get_weapon("ar_m7")).hit:
			count += 1
	check(count == 5, "cinco tiros seguidos no mesmo alvo acertam: %d" % count)
