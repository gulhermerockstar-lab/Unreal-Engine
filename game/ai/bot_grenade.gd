class_name BotGrenade
extends RigidBody3D
## Granada lançada por um bot. Fica no grupo "grenades" para os outros fugirem dela.

const RADIUS := 8.5
const FUSE := 3.2

var thrower: Node3D
var _left := FUSE
var _rang := false


static func launch(bot: Bot, from: Vector3, to: Vector3) -> BotGrenade:
	var grenade := BotGrenade.new()
	grenade.thrower = bot
	grenade.position = from
	bot.hub.add_child(grenade)
	grenade.linear_velocity = arc(from, to) * randf_range(0.95, 1.05)
	grenade.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-4, 4), randf_range(-9, 9))
	return grenade


## Velocidade para cair perto do destino; rola um pouco depois.
static func arc(from: Vector3, to: Vector3) -> Vector3:
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var distance := maxf(flat.length() * 0.9, 2.0)
	var flight := clampf(distance / 13.0, 0.55, 1.7)
	var velocity := flat.normalized() * (distance / flight)
	velocity.y = (to.y - from.y) / flight + 4.9 * flight
	return velocity


func _ready() -> void:
	add_to_group("grenades")
	collision_layer = Layers.DEBRIS
	collision_mask = Layers.WORLD | Layers.PROPS
	mass = 0.4
	continuous_cd = true
	var material := PhysicsMaterial.new()
	material.bounce = 0.32
	material.friction = 0.9
	physics_material_override = material
	angular_damp = 1.5
	contact_monitor = true
	max_contacts_reported = 1
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = 0.04
	add_child(shape)
	add_child(WeaponCatalog.make_model("frag"))
	body_entered.connect(func(_body: Node) -> void:
		if not _rang:
			_rang = true
			Sfx.play_at("metal_clang", global_position, -8.0, 1.4)
			Events.noise_made.emit(global_position, 12.0, self, "impact"))


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	set_physics_process(false)
	var source: Node3D = thrower if is_instance_valid(thrower) else self
	Ballistics.explode(source, global_position, RADIUS, WeaponCatalog.get_weapon("frag"))
	queue_free()
