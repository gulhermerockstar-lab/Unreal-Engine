class_name Door
extends AnimatableBody3D
## Porta de abrir. A origem é a dobradiça; abre para longe de quem empurra e volta a bater com pancada.

var data := {}
var is_open := false
var _angle := 0.0
var _goal := 0.0
var _rest: Basis
var _health := 140.0


func _ready() -> void:
	var w: float = data.width
	var h: float = data.height
	collision_layer = Layers.WORLD | Layers.INTERACT
	collision_mask = 0
	sync_to_physics = false
	_rest = transform.basis
	var wood: bool = str(data.look).begins_with("wood")
	set_meta("surface", "wood" if wood else "metal")
	add_child(Things.box_shape(Vector3(w, h, 0.06), Vector3(w * 0.5, h * 0.5, 0)))
	var kit := MeshKit.new()
	kit.palette = {"door": str(data.look)}
	kit.box(Vector3(w, h, 0.042), Vector3(w * 0.5, 0.008, 0), "door", {"bevel": 0.004})
	for s: float in [-1.0, 1.0]:
		if wood:
			for y: float in [0.16, 1.15]:
				kit.box(Vector3(w - 0.3, 0.82, 0.012), Vector3(w * 0.5, y, s * 0.021), "door", {"bevel": 0.005})
		else:
			for y: float in [0.2, 1.1, 1.9]:
				kit.box(Vector3(w - 0.12, 0.05, 0.016), Vector3(w * 0.5, y, s * 0.022), "door", {"bevel": 0.004})
		kit.box(Vector3(0.035, 0.17, 0.012), Vector3(w - 0.08, 0.95, s * 0.026), "metal_bare", {"bevel": 0.003})
		kit.cylinder(Vector3(w - 0.08, 1.06, s * 0.02), Vector3(w - 0.08, 1.06, s * 0.07), 0.011, "metal_bare", {"sides": 10})
		kit.cylinder(Vector3(w - 0.08, 1.06, s * 0.065), Vector3(w - 0.2, 1.06, s * 0.065), 0.01, "metal_bare", {"sides": 10})
	var made := kit.to_mesh()
	var mesh := MeshInstance3D.new()
	mesh.mesh = made.mesh
	for i in made.mats.size():
		mesh.set_surface_override_material(i, Graphics.material(made.mats[i], true))
	add_child(mesh)
	set_physics_process(false)


func prompt() -> String:
	return "Fechar porta" if is_open else "Abrir porta"


func interact(who: Node) -> void:
	is_open = not is_open
	add_to_group("doors_opened")
	if is_open:
		var side := (global_transform.affine_inverse() * (who as Node3D).global_position).z if who is Node3D else 1.0
		_goal = deg_to_rad(104.0) * (1.0 if side > 0.0 else -1.0)
	else:
		_goal = 0.0
	Sfx.play_at("door_open" if is_open else "door_close", global_position + global_basis.x * 0.5)
	Events.noise_made.emit(global_position, 14.0, who, "door")
	set_physics_process(true)


func take_damage(info: DamageInfo) -> void:
	_health -= info.amount * (3.0 if info.explosive else 1.0)
	if _health > 0.0 or is_open and not info.explosive:
		return
	var pieces: Array = []
	for i in 10:
		pieces.append([Vector3(randf() * float(data.width), randf() * float(data.height), 0), Vector3(randf_range(0.1, 0.4), randf_range(0.2, 0.6), 0.04)])
	Things.shatter(get_parent(), global_transform, pieces, Graphics.material(data.look, true), info.direction * 4.0)
	Sfx.play_at("wood_break", global_position)
	queue_free()


func _physics_process(delta: float) -> void:
	var before := _angle
	_angle = lerp_angle(_angle, _goal, 1.0 - exp(-delta * 7.0))
	_angle = move_toward(_angle, _goal, delta * 0.25)
	transform.basis = _rest * Basis(Vector3.UP, _angle)
	if is_equal_approx(before, _goal):
		set_physics_process(false)
