extends Node3D
## Prova visual dos materiais, do clima e dos efeitos.
## Argumentos após "--": preset=rain_dusk cam=dentro|fora|parede|chao quality=ultra body=1 fx=1 mat=brick

var _args := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=")
		if pair.size() == 2:
			_args[pair[0]] = pair[1]
	add_child(Graphics.make_environment(_args.get("preset", "rain_dusk")))
	_build()


func box(size: Vector3, at: Vector3, mat: String, moving := false, turn := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = Graphics.material(mat, moving)
	mesh.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	var collision := CollisionShape3D.new()
	var form := BoxShape3D.new()
	form.size = size
	collision.shape = form
	body.add_child(mesh)
	body.add_child(collision)
	body.position = at
	body.rotation.y = turn
	add_child(body)
	return body


func _build() -> void:
	# chão do pátio e do galpão
	box(Vector3(60, 0.4, 60), Vector3(0, -0.2, 0), "asphalt_wet")
	box(Vector3(14, 0.1, 18), Vector3(0, 0.0, -9), "concrete_floor")
	# paredes: fundo, lados e frente com vão
	box(Vector3(14, 6, 0.3), Vector3(0, 3, -18), "brick")
	box(Vector3(0.3, 6, 18), Vector3(-7, 3, -9), "concrete")
	box(Vector3(0.3, 2.2, 18), Vector3(7, 1.1, -9), "brick")
	box(Vector3(0.3, 2.3, 18), Vector3(7, 4.85, -9), "corrugated")
	for i in 7:
		box(Vector3(0.3, 1.5, 0.7), Vector3(7, 2.95, -0.4 - i * 2.9), "concrete")
	box(Vector3(4.5, 6, 0.3), Vector3(-4.75, 3, 0), "plaster")
	box(Vector3(4.5, 6, 0.3), Vector3(4.75, 3, 0), "corrugated")
	box(Vector3(5, 2, 0.3), Vector3(0, 5, 0), "corrugated")
	box(Vector3(14.6, 0.2, 13), Vector3(0, 6.1, -6.3), "roof")
	box(Vector3(14.6, 0.2, 3.0), Vector3(0, 6.1, -16.7), "roof")
	for i in 5:
		box(Vector3(13.7, 0.3, 0.2), Vector3(0, 5.8, -1.5 - i * 3.6), "metal_rust")
	for i in 3:
		box(Vector3(0.4, 6, 0.4), Vector3(-4, 3, -3 - i * 6.0), "metal_painted#7a6a35")
	# caixas e tralha
	box(Vector3(1.2, 1.2, 1.2), Vector3(2.6, 0.65, -6), "planks", true, 0.3)
	box(Vector3(1.0, 1.0, 1.0), Vector3(3.9, 0.55, -6.6), "planks", true, -0.2)
	box(Vector3(0.9, 0.9, 0.9), Vector3(3.2, 1.7, -6.3), "wood", true, 0.7)
	box(Vector3(0.6, 0.5, 0.45), Vector3(1.5, 0.3, -5.2), "cardboard", true, 0.5)
	box(Vector3(2.4, 2.5, 6.0), Vector3(-9.5, 1.25, 6), "corrugated#7d3a28", true, 0.15)
	box(Vector3(2.0, 0.9, 0.8), Vector3(-2, 0.45, 3), "concrete", true, 0.4)
	box(Vector3(8, 0.3, 4), Vector3(12, 0.1, 5), "gravel")
	box(Vector3(8, 0.3, 6), Vector3(12, 0.1, 11), "grass")
	box(Vector3(6, 0.3, 4), Vector3(4, 0.05, 12), "dirt")
	box(Vector3(2.5, 2.2, 0.05), Vector3(7.0, 1.4, 1.8), "glass")
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(0.5, 5.6, -7)
	lamp.rotation_degrees.x = -90
	lamp.spot_range = 11
	lamp.spot_angle = 62
	lamp.light_energy = 9
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.shadow_enabled = true
	add_child(lamp)
	var cam := Camera3D.new()
	cam.fov = 78
	add_child(cam)
	var views := {
		"dentro": [Vector3(-3.4, 1.65, -1.2), Vector3(2.8, 1.2, -9)],
		"fora": [Vector3(-4.5, 1.65, 11), Vector3(0.5, 1.5, -2)],
		"chao": [Vector3(0, 1.5, 9), Vector3(1, 0, 4)],
		"saida": [Vector3(1.5, 1.6, -15), Vector3(-0.5, 1.3, 0)],
		"ceu": [Vector3(0, 1.6, 12), Vector3(6, 7, -4)],
	}
	var view: Array = views[_args.get("cam", "fora")]
	cam.look_at_from_position(view[0], view[1])
	cam.make_current()
	if _args.has("quality"): Settings._values.quality = _args.quality; Graphics._choose()
	if _args.has("body"): Settings._values.bodycam = true; Graphics.post.refresh()
	await get_tree().physics_frame
	await get_tree().physics_frame
	Graphics.stage().scan_cover(AABB(Vector3(-30, -3, -30), Vector3(60, 15, 60)))
	if _args.has("mat"):
		var at := Vector3(0, 0, 40)
		box(Vector3(6, 4, 0.3), at + Vector3(0, 2, -3), _args.mat)
		box(Vector3(6, 0.3, 6), at + Vector3(0, -0.15, 0), _args.mat)
		cam.look_at_from_position(at + Vector3(0.8, 1.6, 2.2), at + Vector3(0, 1.1, -3))
