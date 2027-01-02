extends "res://tests/lib/caso.gd"
## Joga um trecho de cada modo de verdade, sem janela: bots andam, lutam e ninguém trava.
# limite: 170


func run() -> void:
	var root := Node.new()
	add_child(root)
	Game.setup(root)
	for mode: String in ["team_deathmatch", "deathmatch", "survival", "open_world", "training"]:
		await _play(mode, {"mode": mode, "bots": 9, "difficulty": 2}, 25.0 if mode != "team_deathmatch" else 60.0)
	for mission in Missions.all():
		await _play("campanha " + mission.id, {"mode": "campaign", "mission": mission.id}, 8.0)


func _play(label: String, config: Dictionary, seconds: float) -> void:
	Game.start(config)
	var deadline := Time.get_ticks_msec() + 40000
	while Game.state == Game.State.LOADING and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(Game.state == Game.State.PLAYING, label + ": começou")
	if Game.state != Game.State.PLAYING:
		return
	var shots := [0]
	var deaths := [0]
	var on_shot := func(_a: Node, _b: WeaponData, _c: Vector3, _d: Vector3) -> void: shots[0] += 1
	var on_death := func(_a: Node, _b: DamageInfo) -> void: deaths[0] += 1
	Events.shot_fired.connect(on_shot)
	Events.combatant_died.connect(on_death)
	var walked := {}
	var fell := 0
	for i in int(seconds * 60.0):
		await get_tree().physics_frame
		if i % 30 == 0:
			for bot in get_tree().get_nodes_in_group("combatants"):
				if bot is Bot and bot.alive:
					var now: Vector3 = bot.global_position
					if now.y < -8.0:
						fell += 1
					if not walked.has(bot):
						walked[bot] = [now, 0.0]
					var step: float = now.distance_to(walked[bot][0])
					walked[bot] = [now, walked[bot][1] + (step if step < 6.0 else 0.0)]
	Events.shot_fired.disconnect(on_shot)
	Events.combatant_died.disconnect(on_death)
	var moved := 0
	for bot: Variant in walked:
		if walked[bot][1] > 3.0:
			moved += 1
	print("  %s: %d bots, %d andaram, %d tiros, %d mortes, caíram do mapa: %d, placar %s" % [label, walked.size(), moved, shots[0], deaths[0], fell, Game.mode.status() if Game.mode else {}])
	check(fell == 0, label + ": ninguém caiu do mapa")
	if config.mode in ["team_deathmatch", "deathmatch"]:
		check(moved >= walked.size() * 0.7, label + ": a maioria dos bots se move")
		check(shots[0] > 20, label + ": houve combate")
