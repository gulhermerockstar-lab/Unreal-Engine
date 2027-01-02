class_name GlassPane
extends StaticBody3D
## Vidro de janela: racha em cacos ao primeiro tiro.

var data := {}

static var _meshes := {}


func _ready() -> void:
	var size: Vector2 = data.size
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("surface", "glass")
	add_child(Things.box_shape(Vector3(size.x, size.y, 0.02), Vector3.ZERO))
	if not _meshes.has(size):
		_meshes[size] = BoxMesh.new()
		_meshes[size].size = Vector3(size.x, size.y, 0.008)
		_meshes[size].material = Graphics.material("glass")
	var mesh := MeshInstance3D.new()
	mesh.mesh = _meshes[size]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 60.0
	mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mesh)


func take_damage(info: DamageInfo) -> void:
	if is_queued_for_deletion():
		return
	var size: Vector2 = data.size
	var pieces: Array = []
	for i in 12:
		pieces.append([Vector3(randf_range(-0.45, 0.45) * size.x, randf_range(-0.45, 0.45) * size.y, 0), Vector3(randf_range(0.05, 0.22), randf_range(0.06, 0.26), 0.006)])
	Things.shatter(get_parent(), global_transform, pieces, Graphics.material("glass"), info.direction * 2.5, 6.0)
	Sfx.play_at("glass_break", global_position)
	Events.noise_made.emit(global_position, 22.0, info.source, "impact")
	queue_free()
