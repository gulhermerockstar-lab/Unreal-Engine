extends GameMode
## Duas equipes: 50 pontos ou doze minutos.

const GOAL := 50

var points := [0, 0]


func _begin() -> void:
	limit = 720.0
	put_player("spawn_a")
	join(Game.player)
	var total := int(config.get("bots", 9)) + 1
	for i in range(1, total):
		var team := 0 if i < total / 2 else 1
		spawn("spawn_a" if team == 0 else "spawn_b", team, {"hunt": true})
	Events.objective_changed.emit("Sua equipe precisa de %d eliminações." % GOAL, null)


func _place_for(who: Node) -> Transform3D:
	# Se o inimigo tomou o canto da equipe, ela nasce em outro lugar.
	var home := "spawn_a" if who.team == 0 else "spawn_b"
	var at: Transform3D = Game.world.best_spawn(home, who.team)
	for other in get_tree().get_nodes_in_group("combatants"):
		if other.alive and other.team != who.team and other.global_position.distance_to(at.origin) < 16.0:
			return Game.world.best_spawn("spawn_ffa", who.team)
	return at


func _died(victim: Node, info: DamageInfo) -> void:
	come_back(victim, 4.0 if victim == Game.player else randf_range(3.5, 6.0))
	var killer: Node = info.source if is_instance_valid(info.source) else null
	if killer and killer.get("team") != victim.team and killer.get("team") in [0, 1]:
		points[killer.team] += 1
		if points[killer.team] >= GOAL:
			_close()


func _time_over() -> void:
	_close()


func _close() -> void:
	end(points[0] > points[1], "Empate" if points[0] == points[1] else "", "Placar final: %d a %d." % points)


func status() -> Dictionary:
	var info := super()
	info.left = points[0]
	info.right = points[1]
	return info
