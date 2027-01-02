class_name Things
extends RefCounted
## Cria os objetos vivos do mapa a partir da lista gravada no bake.

static func build_all(map: Node3D, list: Array) -> void:
	var panes := {}
	for data: Dictionary in list:
		var node: Node3D
		match data.kind:
			"door": node = Door.new()
			"shutter": node = Shutter.new()
			"glass": node = GlassPane.new()
			"crate": node = Crate.new()
			"barrel": node = Barrel.new()
			"block_wall": node = BlockWall.new()
			"lamp": node = Lamp.new()
			"ammo", "medkit": node = Supply.new()
			"terminal": node = Terminal.new()
			"steam": node = Steam.new()
		node.set("data", data)
		node.transform = data.xf
		map.add_child(node)


## Malha de um adereço já vestida.
static func dressed(id: String) -> MeshInstance3D:
	var made := PropLibrary.mesh(id)
	var node := MeshInstance3D.new()
	node.mesh = made.mesh
	for i in (made.mats as PackedStringArray).size():
		node.set_surface_override_material(i, WorldMaterials.get_material(made.mats[i], true))
	return node


static func box_shape(size: Vector3, at: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	node.shape = BoxShape3D.new()
	(node.shape as BoxShape3D).size = size
	node.position = at
	return node


static func box_mesh(size: Vector3, at: Vector3, material: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	(node.mesh as BoxMesh).size = size
	node.position = at
	node.material_override = Graphics.material(material, true)
	return node


## Estilhaços com física que dormem e somem; no perfil baixo são menos.
static func shatter(parent: Node, xf: Transform3D, pieces: Array, material: Material, push: Vector3, life := 9.0) -> void:
	var limit := int(maxf(3.0, pieces.size() * minf(1.0, float(Graphics.profile().particles) + 0.15)))
	for i in mini(limit, pieces.size()):
		var piece: Array = pieces[i]
		var body := RigidBody3D.new()
		body.collision_layer = Layers.DEBRIS
		body.collision_mask = Layers.WORLD
		body.mass = 0.6
		body.add_child(box_shape(piece[1], Vector3.ZERO))
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		(mesh.mesh as BoxMesh).size = piece[1]
		mesh.material_override = material
		body.add_child(mesh)
		body.transform = xf * Transform3D(Basis(Vector3(randf(), randf(), randf()).normalized(), randf() * 0.5), piece[0])
		parent.add_child(body)
		body.linear_velocity = push * randf_range(0.3, 1.1) + Vector3(randf_range(-1, 1), randf_range(0, 2), randf_range(-1, 1))
		body.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		body.get_tree().create_timer(life * randf_range(0.7, 1.2), false).timeout.connect(body.queue_free)
