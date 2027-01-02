class_name BakedMap
extends GameMap
## Mapa pronto de world/maps/baked: veste os materiais e dá vida aos objetos.

@export var baked: PackedScene
@export var weather := "rain_dusk"
## Clareiras de capim: [x0, z0, x1, z1, lâminas por m²]
@export var grass: Array[Rect2] = []

var _probes: Array[ReflectionProbe] = []


func _ready() -> void:
	add_child(Graphics.make_environment(weather))
	var root := baked.instantiate()
	add_child(root)
	for node in root.get_children():
		if node.has_meta("mats") and not (node.get_meta("mats") as PackedStringArray).is_empty():
			WorldMaterials.apply(node)
		if node.has_meta("range"):
			_range(node as GeometryInstance3D, node.get_meta("range"))
	Things.build_all(self, root.get_meta("things"))
	_plant()


## Distâncias seguem o perfil gráfico e mudam com ele.
func _range(node: GeometryInstance3D, far: float) -> void:
	var apply := func() -> void:
		node.visibility_range_end = far * clampf(1.6 / float(Graphics.profile().lod), 0.5, 1.6)
	apply.call()
	Graphics.profile_changed.connect(apply)


func prepare() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if Graphics.stage():
		Graphics.stage().scan_cover(bounds)
	# Os bots só podem pedir caminho depois que o mapa de navegação foi montado, o que acontece em segundo plano.
	var map := get_world_3d().navigation_map
	for i in 600:
		if NavigationServer3D.map_get_iteration_id(map) > 0 and not NavigationServer3D.map_get_regions(map).is_empty() \
				and NavigationServer3D.map_get_closest_point(map, bounds.get_center()) != Vector3.ZERO:
			break
		await get_tree().physics_frame
	Events.loading_progress.emit(0.86, "Acendendo as luzes")
	await get_tree().process_frame


func _plant() -> void:
	if grass.is_empty():
		return
	var blade := _tuft()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for area in grass:
		var side := 14.0
		for x in range(int(ceilf(area.size.x / side))):
			for z in range(int(ceilf(area.size.y / side))):
				var cell := Rect2(area.position + Vector2(x, z) * side, Vector2(side, side)).intersection(area)
				var node := MultiMeshInstance3D.new()
				node.multimesh = MultiMesh.new()
				node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
				node.multimesh.mesh = blade
				node.multimesh.instance_count = int(cell.get_area() * 2.6)
				for i in node.multimesh.instance_count:
					var at := Vector3(rng.randf_range(cell.position.x, cell.end.x), -0.03, rng.randf_range(cell.position.y, cell.end.y))
					var size := rng.randf_range(0.5, 1.25)
					node.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.7, 1.3), size)), at))
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				add_child(node)
				var apply := func() -> void:
					var density: float = Graphics.profile().grass
					node.visible = density > 0.0
					node.multimesh.visible_instance_count = int(node.multimesh.instance_count * density)
					node.visibility_range_end = 26.0 + 26.0 * density
				apply.call()
				Graphics.profile_changed.connect(apply)


## Uma touceira: 16 lâminas curvas; COLOR.a é a altura, que o vento usa.
static func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 16:
		var yaw := rng.randf() * TAU
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := out.cross(Vector3.UP) * rng.randf_range(0.005, 0.011)
		var foot := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
		var tall := rng.randf_range(0.18, 0.46)
		var lean := rng.randf_range(0.05, 0.24)
		var tone := Color(0.20, 0.23, 0.10).lerp(Color(0.46, 0.38, 0.20), rng.randf())
		var line: Array[Vector3] = []
		for k in 4:
			var t := k / 3.0
			line.append(foot + out * lean * t * t + Vector3.UP * tall * t * (1.0 - 0.15 * t))
		for k in 3:
			var w0 := 1.0 - k / 3.0
			var w1 := 1.0 - (k + 1) / 3.0
			for p: Array in [[line[k] - side * w0, k], [line[k + 1] + side * w1, k + 1], [line[k] + side * w0, k], [line[k] - side * w0, k], [line[k + 1] - side * w1, k + 1], [line[k + 1] + side * w1, k + 1]]:
				tool.set_normal(out)
				tool.set_color(Color(tone, p[1] / 3.0))
				tool.add_vertex(p[0])
	tool.index()
	var mesh := tool.commit()
	mesh.surface_set_material(0, WorldMaterials.get_material("grass_blades"))
	return mesh
