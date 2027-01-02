extends "res://tests/lib/caso.gd"
## Todo ponto de nascimento e objetivo tem chão, espaço e caminho até os outros.


func run() -> void:
	await play({"mode": "training"})
	var world: GameMap = Game.world
	var map := world.get_world_3d().navigation_map
	await until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > 0, 5.0)
	var space := world.get_world_3d().direct_space_state
	var center: Vector3 = world.points("objective_galpao")[0].global_position
	for group: String in ["spawn_a", "spawn_b", "spawn_ffa", "patrol", "objective_dados", "objective_bomba", "objective_entrada", "objective_galpao", "objective_defesa", "objective_extracao", "objective_patio", "objective_vagao"]:
		var spots := world.points(group)
		var lost: Array = []
		for spot: Node3D in spots:
			var at := spot.global_position
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.0, Layers.WORLD)
			if space.intersect_ray(ray).is_empty():
				lost.append("sem chão %s" % at)
			var path := NavigationServer3D.map_get_path(map, at, center, true)
			if path.is_empty() or path[path.size() - 1].distance_to(center) > 2.5 or path[0].distance_to(at) > 2.0:
				lost.append("sem caminho %s" % at)
			if group.begins_with("spawn"):
				var shape := PhysicsShapeQueryParameters3D.new()
				shape.shape = CapsuleShape3D.new()
				shape.shape.radius = 0.3
				shape.shape.height = 1.7
				shape.transform.origin = at + Vector3.UP * 1.0
				shape.collision_mask = Layers.WORLD | Layers.PROPS
				if not space.intersect_shape(shape, 1).is_empty():
					lost.append("dentro de algo %s" % at)
		check(spots.size() > 0 and lost.is_empty(), "%s: %d pontos %s" % [group, spots.size(), lost])
	check(world.points("cover").size() > 200, "coberturas: %d" % world.points("cover").size())
