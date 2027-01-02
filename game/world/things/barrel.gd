class_name Barrel
extends RigidBody3D
## Tambor. O vermelho guarda combustível: com dano demais, explode.

var data := {}
var _health := 70.0
var _source: Node3D


func _ready() -> void:
	collision_layer = Layers.PROPS
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.PLAYER | Layers.BOTS
	mass = 45.0 if data.get("explosive") else 18.0
	set_meta("surface", "metal")
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.29
	shape.shape.height = 0.88
	shape.position.y = 0.44
	add_child(shape)
	add_child(Things.dressed("barrel#9c2f22" if data.get("explosive") else ["barrel#47647c", "barrel#6b6f5a", "barrel"][absi(int(position.x)) % 3]))
	sleeping = true


func take_damage(info: DamageInfo) -> void:
	if not data.get("explosive") or _health <= 0.0:
		return
	_health -= info.amount
	_source = info.source as Node3D if is_instance_valid(info.source) else null
	if _health > 0.0:
		return
	# Um instante de atraso: a reação em cadeia fica legível e não empilha na mesma conta.
	get_tree().create_timer(0.12 if info.explosive else 0.02, false).timeout.connect(_burst)


func _burst() -> void:
	if is_queued_for_deletion():
		return
	var at := global_position + Vector3.UP * 0.5
	collision_layer = 0
	queue_free()
	Ballistics.explode(_source, at, 7.0, WeaponCatalog.get_weapon("frag"))
