class_name Crate
extends RigidBody3D
## Caixote que se empurra, leva tiro e se desfaz em tábuas.

var data := {}
var _health := 90.0
var _last_hit := 0.0


func _ready() -> void:
	collision_layer = Layers.PROPS
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.PLAYER | Layers.BOTS
	mass = 28.0
	set_meta("surface", "wood")
	add_child(Things.box_shape(Vector3(1.0, 0.97, 1.0), Vector3(0, 0.485, 0)))
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.45, 0)
	add_child(Things.dressed("crate"))
	contact_monitor = true
	max_contacts_reported = 2
	sleeping = true
	body_entered.connect(_on_touch)


func _on_touch(_body: Node) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if linear_velocity.length() > 2.2 and now > _last_hit + 0.4:
		_last_hit = now
		Sfx.play_at("impact_wood", global_position, -4.0, 0.7)
		Events.noise_made.emit(global_position, 12.0, null, "impact")


func take_damage(info: DamageInfo) -> void:
	if is_queued_for_deletion():
		return
	_health -= info.amount
	if _health > 0.0:
		return
	var pieces: Array = []
	for i in 14:
		pieces.append([Vector3(randf_range(-0.45, 0.45), randf_range(0.05, 0.9), randf_range(-0.45, 0.45)), Vector3(randf_range(0.3, 0.9), 0.022, randf_range(0.08, 0.17))])
	Things.shatter(get_parent(), global_transform, pieces, Graphics.material("planks", true), info.direction * 3.0 + linear_velocity)
	Fx.debris(global_position + Vector3.UP * 0.5, "wood", 12)
	Sfx.play_at("wood_break", global_position)
	queue_free()
