extends GameMap
## Versão provisória: chão, blocos, navegação e pontos, para os outros módulos rodarem.

func _ready() -> void:
	var region := NavigationRegion3D.new()
	add_child(region)
	_block(region, Vector3(160, 1, 140), Vector3(0, -0.5, 0), "concrete_floor")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 40:
		var at := Vector3(rng.randf_range(-60, 60), 1.2, rng.randf_range(-50, 50))
		_block(region, Vector3(2.4, 2.4, 6), at, "metal_painted")
		_mark("cover", at + Vector3(2, -1.2, 0), PI * 0.5)
	for i in 8:
		_mark("spawn_a", Vector3(-72, 0.1, -28 + i * 8), -PI * 0.5)
		_mark("spawn_b", Vector3(72, 0.1, -28 + i * 8), PI * 0.5)
		_mark("spawn_ffa", Vector3(cos(i * TAU / 8) * 66, 0.1, sin(i * TAU / 8) * 60), 0)
		_mark("patrol", Vector3(cos(i * TAU / 8) * 40, 0.1, sin(i * TAU / 8) * 40), 0)
	add_child(Graphics.make_environment("rain_dusk"))
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.agent_radius = 0.5
	region.navigation_mesh = mesh
	region.bake_navigation_mesh(false)


func _block(parent: Node, size: Vector3, at: Vector3, id: String) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = Graphics.material(id)
	body.add_child(shape)
	body.add_child(mesh)
	body.position = at
	parent.add_child(body)


func _mark(group: String, at: Vector3, yaw: float) -> void:
	var marker := Marker3D.new()
	marker.add_to_group(group)
	marker.position = at
	marker.rotation.y = yaw
	add_child(marker)
