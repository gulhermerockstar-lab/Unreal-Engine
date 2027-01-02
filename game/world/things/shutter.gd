class_name Shutter
extends AnimatableBody3D
## Portão de enrolar com botoeira ao lado. "open" é quanto está aberto, de 0 a 1.

var data := {}
var _ratio := 1.0
var _goal := 1.0
var _mesh: MeshInstance3D
var _shape: CollisionShape3D


class Button3 extends StaticBody3D:
	var owner_gate: Shutter

	func interact(who: Node) -> void:
		owner_gate.toggle(who)

	func prompt() -> String:
		return "Descer portão" if owner_gate._goal > 0.5 else "Subir portão"


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	sync_to_physics = false
	set_meta("surface", "metal")
	_ratio = data.open
	_goal = _ratio
	var w: float = data.width
	var h: float = data.height
	var kit := MeshKit.new()
	for i in int(h / 0.1):
		kit.box(Vector3(w, 0.092, 0.03), Vector3(0, i * 0.1, 0), "corrugated#a9a79c", {"bevel": 0.012})
	kit.box(Vector3(w, 0.09, 0.07), Vector3(0, -0.02, 0), "metal_painted#b08a30")
	var made := kit.to_mesh()
	_mesh = MeshInstance3D.new()
	_mesh.mesh = made.mesh
	for i in made.mats.size():
		_mesh.set_surface_override_material(i, Graphics.material(made.mats[i], true))
	add_child(_mesh)
	var drum := Things.box_mesh(Vector3(w + 0.5, 0.55, 0.55), Vector3(0, h + 0.3, 0.35), "metal_painted#5f6b66")
	_shape = Things.box_shape(Vector3(w, h, 0.08), Vector3(0, h * 0.5, 0))
	add_child(_shape)
	var button := Button3.new()
	button.owner_gate = self
	button.collision_layer = Layers.INTERACT
	button.collision_mask = 0
	button.add_child(Things.box_shape(Vector3(0.35, 0.45, 1.0), Vector3.ZERO))
	button.add_child(Things.box_mesh(Vector3(0.14, 0.24, 0.5), Vector3.ZERO, "metal_painted#b08a30"))
	for s: float in [-1.0, 1.0]:
		button.add_child(Things.box_mesh(Vector3(0.05, 0.05, 0.53), Vector3(0, 0.05 * s, 0), "metal_painted#3f8a52" if s > 0 else "metal_painted#a03020"))
	button.transform = transform * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.45, 1.25, 0))
	drum.transform = transform * drum.transform
	get_parent().add_child.call_deferred(button)
	get_parent().add_child.call_deferred(drum)
	_place()
	set_physics_process(false)


func toggle(who: Node) -> void:
	_goal = 0.0 if _goal > 0.5 else 1.0
	Sfx.play_at("metal_clang", global_position + Vector3.UP * 2.0, -4.0, 0.7)
	Events.noise_made.emit(global_position, 30.0, who, "door")
	set_physics_process(true)


func _place() -> void:
	# A folha sobe e some dentro do tambor: encurta por cima, sem atravessar a parede.
	var h: float = data.height
	var left := maxf(0.06, 1.0 - _ratio)
	_mesh.scale.y = left
	_mesh.position.y = h * (1.0 - left)
	_shape.position.y = h * 0.5 + h * (1.0 - left)


func _physics_process(delta: float) -> void:
	if _goal < _ratio:
		# Não esmaga ninguém: para se houver gente embaixo.
		for who in get_tree().get_nodes_in_group("combatants"):
			var local: Vector3 = global_transform.affine_inverse() * (who as Node3D).global_position
			if who.alive and absf(local.z) < 0.7 and absf(local.x) < float(data.width) * 0.5 and _ratio < 0.62 and absf(local.y) < 2.0:
				return
	_ratio = move_toward(_ratio, _goal, delta * 0.35)
	_place()
	if _ratio == _goal:
		Sfx.play_at("metal_clang", global_position, -2.0, 0.85)
		set_physics_process(false)
