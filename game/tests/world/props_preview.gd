extends Node3D
## Vitrine dos adereços: uma fila por quadro. Argumentos: props=a,b,c cam=x,y,z
func _ready() -> void:
	var names := ["forklift", "truck", "car#7b6a58", "generator", "lathe_machine", "electric_panel", "barrel", "pallet", "office_desk", "office_chair", "cable_reel", "workbench"]
	var eye := Vector3(6, 2.6, 7)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("props="): names = Array(arg.substr(6).split(","))
		if arg.begins_with("cam="):
			var p := arg.substr(4).split(",")
			eye = Vector3(float(p[0]), float(p[1]), float(p[2]))
	add_child(Graphics.make_environment("overcast"))
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = BoxMesh.new()
	floor_mesh.mesh.size = Vector3(40, 0.1, 40)
	floor_mesh.position.y = -0.05
	floor_mesh.material_override = Graphics.material("concrete_floor")
	add_child(floor_mesh)
	var x := 0.0
	for id: String in names:
		var made := PropLibrary.mesh(id)
		var node := MeshInstance3D.new()
		node.mesh = made.mesh
		node.set_meta("mats", made.mats)
		WorldMaterials.apply(node)
		add_child(node)
		var size: AABB = made.mesh.get_aabb()
		node.position.x = x - size.position.x
		x += size.size.x + 0.5
		var tris := 0
		for s in made.mesh.get_surface_count():
			tris += made.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
		print("> %s %s tris=%d surf=%d" % [id, size.size.snappedf(0.01), tris, made.mesh.get_surface_count()])
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(x * 0.5, 0, 0) + eye, Vector3(x * 0.5, 0.8, 0))
	camera.fov = 50
	camera.current = true
