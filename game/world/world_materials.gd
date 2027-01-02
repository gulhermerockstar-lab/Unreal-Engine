class_name WorldMaterials
extends RefCounted
## Liga o nome gravado nas malhas ao material. Quase tudo vem de Graphics.material;
## aqui ficam só os que emitem luz, as folhas, a água e os letreiros.

static var _own := {}


static func get_material(id: String, moving := false) -> Material:
	var base := id.get_slice("#", 0)
	if not _own.has(id):
		_own[id] = _make(base, id)
	return _own[id] if _own[id] else Graphics.material(id, moving)


## Aplica os nomes guardados em "mats" a cada superfície do nó.
static func apply(node: Node) -> void:
	var mats: PackedStringArray = node.get_meta("mats")
	var moving: bool = node.get_meta("moving", false)
	if node is MeshInstance3D:
		for i in mats.size():
			(node as MeshInstance3D).set_surface_override_material(i, get_material(mats[i], moving))
	elif node is MultiMeshInstance3D:
		var mesh := (node as MultiMeshInstance3D).multimesh.mesh
		for i in mats.size():
			mesh.surface_set_material(i, get_material(mats[i], true))


static func _make(base: String, id: String) -> Material:
	match base:
		"lamp_on": return _glow(Color(1.0, 0.86, 0.66), 5.0)
		"lamp_cold": return _glow(Color(0.82, 0.93, 1.0), 5.0)
		"lamp_red": return _glow(Color(1.0, 0.12, 0.05), 4.0)
		"lamp_far": return _glow(Color(1.0, 0.72, 0.4), 2.5)
		"ember": return _glow(Color(1.0, 0.32, 0.06), 2.0)
		"lamp_off": return _plain(Color(0.55, 0.55, 0.5), 0.25)
		"screen": return _plain(Color(0.02, 0.025, 0.025), 0.08)
		"paper": return _plain(Color(0.66, 0.64, 0.58), 0.9)
		"paint_line": return _plain(Color(0.6, 0.57, 0.48), 0.75)
		"paint_yellow": return _plain(Color(0.58, 0.42, 0.07), 0.7)
		"paint_black": return _plain(Color(0.035, 0.035, 0.035), 0.7)
		"water": return _water()
		"far": return _plain(Color(0.2, 0.23, 0.25), 1.0)
		"grass_blades": return _foliage("res://world/shaders/grass.gdshader", null)
		"leaves":
			return _foliage("res://world/shaders/leaves.gdshader", "res://world/maps/baked/leaves.res")
		"leaves_pine":
			return _foliage("res://world/shaders/leaves.gdshader", "res://world/maps/baked/needles.res")
		"sign": return _sign(id.get_slice("#", 1))
	return null


static func _plain(color: Color, roughness: float) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = roughness
	made.vertex_color_use_as_albedo = true
	return made


static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var made := _plain(color, 0.4)
	made.emission_enabled = true
	made.emission = color
	made.emission_energy_multiplier = energy
	return made


static func _water() -> StandardMaterial3D:
	var made := _plain(Color(0.025, 0.03, 0.028, 0.86), 0.03)
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.metallic_specular = 0.6
	return made


static func _foliage(shader: String, texture: Variant) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load(shader)
	if texture and ResourceLoader.exists(texture):
		made.set_shader_parameter("leaf_tex", load(texture))
	return made


static func _sign(id: String) -> StandardMaterial3D:
	var made := _plain(Color(0.8, 0.8, 0.8), 0.5)
	var path := "res://world/maps/baked/signs/%s.res" % id
	if ResourceLoader.exists(path):
		made.albedo_texture = load(path)
	return made
