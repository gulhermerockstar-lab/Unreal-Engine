class_name SteelTarget
extends StaticBody3D
## Silhueta de aço que tomba com o tiro e levanta de novo.

signal fell

var _plate := Node3D.new()
var _down := 0.0
var _goal := 0.0
var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("surface", "metal")
	var kit := MeshKit.new()
	kit.prism([Vector2(-0.24, 0.35), Vector2(0.24, 0.35), Vector2(0.24, 1.25), Vector2(0.16, 1.42), Vector2(0.09, 1.46), Vector2(0.09, 1.52), Vector2(0.12, 1.60), Vector2(0.10, 1.71), Vector2(0, 1.76), Vector2(-0.10, 1.71), Vector2(-0.12, 1.60), Vector2(-0.09, 1.52), Vector2(-0.09, 1.46), Vector2(-0.16, 1.42), Vector2(-0.24, 1.25)], 0.014, Vector3.ZERO, "metal_painted#c9c4b6", {"bevel": 0.003})
	kit.cylinder(Vector3(0, 1.08, 0.006), Vector3(0, 1.08, 0.011), 0.085, "metal_painted#b0402c", {"sides": 24})
	kit.cylinder(Vector3(0, 1.08, -0.011), Vector3(0, 1.08, -0.006), 0.085, "metal_painted#b0402c", {"sides": 24})
	kit.box(Vector3(0.06, 0.38, 0.03), Vector3.ZERO, "metal_rust")
	var made := kit.to_mesh()
	var mesh := MeshInstance3D.new()
	mesh.mesh = made.mesh
	for i in made.mats.size():
		mesh.set_surface_override_material(i, Graphics.material(made.mats[i], true))
	_plate.add_child(mesh)
	add_child(_plate)
	add_child(Things.box_mesh(Vector3(0.6, 0.06, 0.5), Vector3(0, 0.03, 0), "metal_rust"))
	_shape = Things.box_shape(Vector3(0.46, 1.35, 0.05), Vector3(0, 1.05, 0))
	add_child(_shape)


func take_damage(info: DamageInfo) -> void:
	if _goal > 0.0:
		return
	_goal = 1.0
	Sfx.play_at("metal_clang", global_position + Vector3.UP, 0.0, 1.5)
	fell.emit()
	if info.source == Game.player:
		Events.hit_marker.emit(false, true)
	_shape.set_deferred("disabled", true)
	await get_tree().create_timer(4.0, false).timeout
	_goal = 0.0
	_shape.disabled = false


func _process(delta: float) -> void:
	_down = move_toward(_down, _goal, delta * (4.5 if _goal > 0.0 else 1.2))
	_plate.rotation.x = -_down * _down * 1.45
