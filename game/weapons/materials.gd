class_name WeaponMaterials
extends RefCounted
## Veste modelos do ModelKit. Os materiais são compartilhados por camuflagem e por ponto de vista.

const CAMOS := [
	{"name": "Original"},
	{"name": "Urbana", "a": "5d6063", "b": "2c2e31", "c": "8a8c8c"},
	{"name": "Floresta", "a": "4a5233", "b": "23261a", "c": "6e5b3c"},
	{"name": "Deserto", "a": "8f7a58", "b": "5f4a30", "c": "b3a07c"},
	{"name": "Noturna", "a": "25313b", "b": "11161b", "c": "3c4c57"},
	{"name": "Ferrugem", "a": "5b3222", "b": "2a1c17", "c": "8a5433"},
]

static var _cache := {}


static func dress(node: Node, camo := 0, fp := false) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i, get_material((mesh.mesh as ArrayMesh).surface_get_name(i), camo, fp))
		if fp:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.extra_cull_margin = 2.0
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC


static func get_material(part: String, camo: int, fp: bool) -> Material:
	var key := "%s|%d|%s" % [part, camo if part == "solid" else 0, fp]
	if _cache.has(key):
		return _cache[key]
	var skin: Material
	match part:
		"holo_lens":
			skin = ShaderMaterial.new()
			skin.shader = preload("res://weapons/lens.gdshader")
			skin.set_shader_parameter("fp", fp)
		"scope_lens", "lamp":
			var plain := ShaderMaterial.new()
			plain.shader = preload("res://weapons/gun.gdshader")
			plain.set_shader_parameter("fp", fp)
			skin = plain
		_:
			skin = ShaderMaterial.new()
			skin.shader = preload("res://weapons/gun.gdshader")
			skin.set_shader_parameter("fp", fp)
			skin.set_shader_parameter("camo", clampi(camo, 0, CAMOS.size() - 1))
			if camo > 0 and camo < CAMOS.size():
				for c: String in ["a", "b", "c"]:
					skin.set_shader_parameter("camo_" + c, Color(CAMOS[camo][c] as String))
	_cache[key] = skin
	return skin


static func set_wet(amount: float) -> void:
	for key: String in _cache:
		if not "lens" in key or "scope" in key:
			(_cache[key] as ShaderMaterial).set_shader_parameter("wet", amount)
