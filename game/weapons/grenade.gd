class_name Grenade
extends RigidBody3D
## Granada do jogador: quica, rola e explode. Fica no grupo "grenades" para os bots fugirem.

const RADIUS := 8.5
const FUSE := 3.0

var thrower: Node3D
var _left := FUSE
var _bounced := 0.0


func _ready() -> void:
	add_to_group("grenades")
	collision_layer = Layers.DEBRIS
	collision_mask = Layers.WORLD | Layers.PROPS
	mass = 0.4
	continuous_cd = true
	angular_damp = 1.4
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.34
	physics_material_override.friction = 0.9
	contact_monitor = true
	max_contacts_reported = 2
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.04
	add_child(shape)
	add_child(WeaponCatalog.make_model("frag"))
	body_entered.connect(func(_body: Node) -> void:
		if _left < _bounced - 0.12 or _bounced == 0.0:
			_bounced = _left
			Sfx.play_at("grenade_bounce", global_position, -6.0)
			Events.noise_made.emit(global_position, 13.0, self, "impact"))


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	set_physics_process(false)
	Ballistics.explode(thrower if is_instance_valid(thrower) else self, global_position, RADIUS, WeaponCatalog.get_weapon("frag"))
	queue_free()
