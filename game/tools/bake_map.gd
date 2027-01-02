extends SceneTree
## Monta um mapa e grava tudo pronto: godot --headless --path . --script res://tools/bake_map.gd -- industrial [pasta de saída]

const RANGES := {"detail": 48.0, "tiny": 26.0}

var _root: Node3D


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0]
	var out := args[1] if args.size() > 1 else "res://world/maps/baked"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var started := Time.get_ticks_msec()
	var kit: SiteKit = (load("res://world/maps/%s_build.gd" % id) as GDScript).new()
	kit.rng.seed = 20
	kit.build()
	_root = Node3D.new()
	_root.name = "Baked"
	root.add_child(_root)
	_meshes(kit)
	_props(kit)
	_bodies(kit)
	_occluders(kit)
	_navigation()
	# Sem isto o mapa de navegação só fica pronto em segundo plano, depois que já perguntamos.
	var map := root.get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.region_set_use_async_iterations((_root.get_node("Nav") as NavigationRegion3D).get_rid(), false)
	for i in 400:
		await physics_frame
		if NavigationServer3D.map_get_closest_point(map, Vector3(40, 0, 20)).length() > 5.0:
			break
	_marks(kit)
	_root.set_meta("things", kit.things)
	var scene := PackedScene.new()
	scene.pack(_root)
	var path := "%s/%s.scn" % [out, id]
	var error := ResourceSaver.save(scene, path, ResourceSaver.FLAG_COMPRESS)
	print("> %s: %d triângulos no mapa, %d coisas, %d ms, %.1f MB, %s" % [id, kit.triangle_count(), kit.things.size(), Time.get_ticks_msec() - started, FileAccess.get_file_as_bytes(path).size() / 1e6, error_string(error)])
	quit(0 if error == OK else 1)


func _own(node: Node, parent: Node = _root) -> void:
	parent.add_child(node, true)
	node.owner = _root


func _meshes(kit: SiteKit) -> void:
	for key: String in kit.buckets:
		var bits := key.split("|")
		var node := MeshInstance3D.new()
		node.name = "M_" + bits[0].replace("#", "_")
		node.mesh = MeshKit.bucket_mesh(kit.buckets[key])
		node.set_meta("mats", PackedStringArray([bits[0]]))
		node.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if RANGES.has(bits[1]):
			node.set_meta("range", RANGES[bits[1]])
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if bits[1] in ["tiny", "far"] or bits[0] in ["glass", "water", "paint_line", "paper"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if bits[1] == "far":
			node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_own(node)


func _props(kit: SiteKit) -> void:
	for id: String in kit.props:
		var made := PropLibrary.mesh(id)
		var spots: Array = kit.props[id]
		# Um MultiMesh por região, para o que está atrás da câmera não ser desenhado.
		var regions := {}
		for spot: Transform3D in spots:
			var cell := Vector3i((spot.origin / 32.0).floor())
			if not regions.has(cell):
				regions[cell] = []
			regions[cell].append(spot)
		for cell: Vector3i in regions:
			var list: Array = regions[cell]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = made.mesh
			multi.instance_count = list.size()
			var node := MultiMeshInstance3D.new()
			for i in list.size():
				multi.set_instance_transform(i, list[i])
			node.name = "P_" + id.replace("#", "_")
			node.multimesh = multi
			node.set_meta("mats", made.mats)
			node.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if id in ["office_chair", "pallet"]:
				node.set_meta("range", 50.0)
			_own(node)


func _bodies(kit: SiteKit) -> void:
	var bodies := {}
	for c in kit.colliders:
		if not bodies.has(c.surface):
			var body := StaticBody3D.new()
			body.name = "C_" + c.surface
			body.collision_layer = 1
			body.collision_mask = 0
			body.set_meta("surface", c.surface)
			_own(body)
			bodies[c.surface] = body
		var shape := CollisionShape3D.new()
		if c.kind == "box":
			shape.shape = BoxShape3D.new()
			shape.shape.size = c.size
		else:
			shape.shape = CylinderShape3D.new()
			shape.shape.radius = c.size.x
			shape.shape.height = c.size.y
		shape.transform = (c.xf as Transform3D).orthonormalized()
		_own(shape, bodies[c.surface])


func _occluders(kit: SiteKit) -> void:
	for o in kit.occluders:
		var node := OccluderInstance3D.new()
		node.occluder = BoxOccluder3D.new()
		node.occluder.size = (o.size as Vector3) * 0.98
		node.transform = o.xf
		_own(node)


func _navigation() -> void:
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	mesh.cell_size = 0.25
	mesh.cell_height = 0.15
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.45
	mesh.agent_max_slope = 47.0
	mesh.region_min_size = 12.0
	mesh.edge_max_error = 1.0
	mesh.filter_baking_aabb = AABB(Vector3(-79, -6, -61), Vector3(158, 14, 122))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, _root)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	var region := NavigationRegion3D.new()
	region.name = "Nav"
	region.navigation_mesh = mesh
	_own(region)
	print("> navegação: %d polígonos" % mesh.get_polygon_count())


func _marks(kit: SiteKit) -> void:
	for group: String in kit.marks:
		for spot: Transform3D in kit.marks[group]:
			_mark(group, spot)
	# Coberturas: os quatro lados de cada obstáculo de 0,7 a 3,2 m, se dá para ficar de pé ali.
	var map := root.get_world_3d().navigation_map
	var taken: Array[Vector3] = []
	for c in kit.colliders:
		var size: Vector3 = c.size if c.kind == "box" else Vector3(c.size.x * 1.5, c.size.y, c.size.x * 1.5)
		if size.y < 0.68 or size.y > 3.3 or maxf(size.x, size.z) < 0.9 or minf(size.x, size.z) < 0.2 or maxf(size.x, size.z) > 13.0:
			continue
		var place: Transform3D = c.xf
		if place.basis.y.normalized().y < 0.98:
			continue
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var reach := absf(side.dot(size)) * 0.5 + 0.62
			var at := place * (side * reach) - Vector3.UP * size.y * 0.5
			var ground := NavigationServer3D.map_get_closest_point(map, at)
			if Vector2(ground.x - at.x, ground.z - at.z).length() > 0.35 or absf(ground.y - at.y) > 0.5:
				continue
			if taken.any(func(p: Vector3) -> bool: return p.distance_to(ground) < 2.0):
				continue
			taken.append(ground)
			_mark("cover", Transform3D(Basis.looking_at((place.basis * -side).normalized()), ground))
	print("> coberturas: %d; mapa de navegação com %d regiões, iteração %d" % [taken.size(), NavigationServer3D.map_get_regions(map).size(), NavigationServer3D.map_get_iteration_id(map)])


func _mark(group: String, spot: Transform3D) -> void:
	var node := Marker3D.new()
	node.name = group
	node.transform = spot.orthonormalized()
	node.add_to_group(group, true)
	_own(node)
