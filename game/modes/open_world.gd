extends GameMode
## O complexo aberto: patrulhas, três postos a tomar e malotes a achar, na ordem que se quiser.

const POSTS := [["O pátio de contêineres", "objective_patio"], ["Os vagões", "objective_vagao"], ["O galpão dos fornos", "objective_galpao"], ["A casa de bombas", "objective_bomba"]]

var _posts: Array = []          # {name, at, guards, done}
var _friend: Node3D
var _check := 0.0
var _trouble := 45.0
var _shown := ""


func _begin() -> void:
	put_player("spawn_a")
	join(Game.player)
	_friend = spawn_at(_beside(), 0, {"follow": Game.player, "name": "Íris", "model": "friendly_operator", "personality": "veteran"})
	var each := maxi(1, int(config.get("bots", 9)) / POSTS.size())
	for post: Array in POSTS:
		var spot: Vector3 = Game.world.points(post[1])[0].global_position
		var guards: Array = []
		for i in each:
			guards.append(spawn_at(near(spot, 3.0, 9.0), 1, {"auto_free": true}))
		_posts.append({"name": post[0], "at": spot, "guards": guards, "done": false})


func _beside() -> Transform3D:
	return near(Game.player.global_position, 1.5, 3.0)


## Um ponto andável perto de outro.
func near(spot: Vector3, low: float, high: float) -> Transform3D:
	var map: RID = Game.world.get_world_3d().navigation_map
	for i in 12:
		var try := spot + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(low, high)
		var at := NavigationServer3D.map_get_closest_point(map, try)
		if at.distance_to(try) < 1.5 and absf(at.y - spot.y) < 1.5:
			return Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at + Vector3.UP * 0.05)
	return Transform3D(Basis.IDENTITY, NavigationServer3D.map_get_closest_point(map, spot))


func _tick(delta: float) -> void:
	_check -= delta
	_trouble -= delta
	if _check > 0.0:
		return
	_check = 0.5
	var open: Array = _posts.filter(func(p: Dictionary) -> bool: return not p.done)
	for post: Dictionary in open:
		post.guards = post.guards.filter(func(g: Variant) -> bool: return is_instance_valid(g) and g.alive)
		if post.guards.is_empty():
			post.done = true
			gain(XP.step * 5)
			Events.message.emit("%s sob controle." % post.name, 3.0)
			Game.player.resupply("ammo")
	open = _posts.filter(func(p: Dictionary) -> bool: return not p.done)
	if open.is_empty():
		end(true, "Complexo tomado", "Os quatro postos caíram. A siderúrgica é sua.")
		return
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(Game.player.global_position) < b.at.distance_to(Game.player.global_position))
	if open[0].name != _shown:
		_shown = open[0].name
		Events.objective_changed.emit("Tome os postos: %d de %d. Mais perto: %s." % [POSTS.size() - open.size(), POSTS.size(), _shown.to_lower()], open[0].at)
	# De tempos em tempos uma patrulha sai à procura.
	if _trouble <= 0.0:
		_trouble = 70.0
		var hunting := get_tree().get_nodes_in_group("combatants").filter(func(c: Node) -> bool: return c.alive and c.team == 1)
		if hunting.size() < 14:
			for i in 2:
				spawn("spawn_b", 1, {"hunt": true, "auto_free": true})
			Events.message.emit("Uma patrulha entrou no complexo.", 3.0)


func _died(victim: Node, _info: DamageInfo) -> void:
	if victim == Game.player:
		come_back(victim, 5.0)
	elif victim == _friend:
		come_back(victim, 20.0)
	else:
		board.erase(victim)


func _place_for(who: Node) -> Transform3D:
	return _beside() if who == _friend and Game.player.alive else Game.world.best_spawn("spawn_a", 0)
