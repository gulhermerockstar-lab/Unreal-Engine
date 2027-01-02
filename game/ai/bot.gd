class_name Bot
extends CharacterBody3D
## Combatente controlado pela IA. Junta os sentidos, a decisão, a mira, o passo e o corpo.

signal noticed_something(kind: String)

const STAND := 1.8
const CROUCH := 1.25

var team := 1
var difficulty := 1
var alive := true
var health := 100.0
var max_health := 100.0
var display_name := ""
var is_bot := true
var traits := {}
var weapon: WeaponData
var leader: Node3D             # quem este bot acompanha
var hunt := false
var auto_free := false
var model_id := ""

var hub: AiHub
var squad: BotSquad
var senses: BotSenses
var brain: BotBrain
var motor: BotMotor
var gun: BotGun
var body: BotBody
var agent: NavigationAgent3D
var capsule: CapsuleShape3D

var crouched := false
var crouch_ratio := 0.0
## Para onde a cabeça está virada; o tronco e as pernas seguem com atraso.
var look_dir := Vector3.FORWARD
var suppression := 0.0
var alarm_until := -100.0
var hurt_at := -100.0
var last_attacker: Node3D
var last_think := 0.0
var next_think := 0.0
var viewer_distance := 10.0
var kills := 0
var _shape: CollisionShape3D
var _opts := {}
var _died_at := 0.0
var _heavy := false


func setup(opts: Dictionary) -> void:
	_opts = opts
	leader = opts.get("follow")
	hunt = opts.get("hunt", false)
	auto_free = opts.get("auto_free", false)
	traits = BotTraits.resolve(opts.get("personality", ""), difficulty)
	model_id = opts.get("model", "")
	if model_id == "":
		model_id = "friendly_operator" if team == 0 else ("hostile_heavy" if traits.id == "suppressor" else "hostile_rifleman")
	_heavy = model_id == "hostile_heavy"
	max_health = traits.health * (1.5 if _heavy else 1.0)
	health = max_health


func _ready() -> void:
	add_to_group("combatants")
	collision_layer = Layers.BOTS
	# Bots não colidem entre si: desviam uns dos outros, e assim não entalam em portas.
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.PLAYER
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(48.0)
	_shape = CollisionShape3D.new()
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = STAND
	_shape.shape = capsule
	_shape.position.y = STAND * 0.5
	add_child(_shape)
	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.45
	agent.path_max_distance = 2.5
	agent.radius = 0.4
	agent.path_search_max_polygons = 0  # o mapa é grande: com o limite de fábrica, caminhos longos falham
	agent.height = STAND
	agent.simplify_path = true
	agent.simplify_epsilon = 0.1
	add_child(agent)
	weapon = BotArms.choose(_opts.get("weapon", ""), traits)
	senses = BotSenses.new(self)
	motor = BotMotor.new(self)
	gun = BotGun.new(self)
	brain = BotBrain.new(self)
	look_dir = -global_basis.z
	_make_body()
	hub.add_bot(self)
	last_think = hub.time


func _exit_tree() -> void:
	if is_instance_valid(hub) and not hub.is_queued_for_deletion():
		hub.remove_bot(self)


func _make_body() -> void:
	body = BotBody.new()
	body.name = "Body"
	body.setup(self, model_id)
	add_child(body)


func _physics_process(delta: float) -> void:
	if not alive:
		if auto_free and hub.time - _died_at > 20.0:
			queue_free()
		return
	suppression = maxf(0.0, suppression - delta * 0.4)
	crouch_ratio = move_toward(crouch_ratio, 1.0 if crouched else 0.0, delta * 3.6)
	var height := lerpf(STAND, CROUCH, crouch_ratio)
	if not is_equal_approx(capsule.height, height):
		capsule.height = height
		_shape.position.y = height * 0.5
	gun.tick(delta)
	motor.tick(delta)
	body.tick(delta)
	# Longe da briga, respira e volta a aguentar um pouco.
	if health < max_health * 0.6 and hub.time - hurt_at > 7.0:
		health = minf(health + delta * 7.0, max_health * 0.6)
	if global_position.y < -60.0:
		var info := DamageInfo.new()
		info.amount = 9999.0
		take_damage(info)


func think(delta: float) -> void:
	senses.think(delta)
	brain.think(delta)


## Mais pensamentos em combate e de perto; menos quando ninguém vê.
func think_interval() -> float:
	var interval := 0.11 if senses.threat else 0.19
	if viewer_distance > 70.0:
		interval *= 1.9
	elif viewer_distance > 35.0:
		interval *= 1.35
	return interval


func alerted() -> bool:
	return hub.time < alarm_until


func noticed(kind: String, strength: float) -> void:
	if kind in ["shot", "explosion"] or strength > 0.5:
		alarm_until = maxf(alarm_until, hub.time + 12.0)
	# Um som forte encurta a espera até o próximo pensamento, mas não a zera: é tempo de reação.
	next_think = minf(next_think, hub.time + randf_range(0.08, 0.2))
	noticed_something.emit(kind)


func near_miss(shooter: Node3D, origin: Vector3, closeness: float) -> void:
	suppression = minf(1.0, suppression + 0.14 + closeness * 0.2)
	alarm_until = hub.time + 15.0
	senses.shot_at_from(shooter, origin)
	body.flinch(0.25 * closeness)


func comrade_down(victim: Node3D, info: DamageInfo) -> void:
	if victim == null or victim.get("team") != team:
		return
	var distance := victim.global_position.distance_to(global_position)
	if distance > 30.0:
		return
	var eye := eye_position()
	var seen: bool = look_dir.angle_to(victim.global_position - eye) < 1.5 and hub.clear_line(eye, victim.global_position + Vector3.UP)
	if not seen and distance > 8.0:
		return
	suppression = minf(1.0, suppression + 0.25 * traits.caution)
	alarm_until = hub.time + 20.0
	brain.comrade_fell(victim.global_position)
	if seen and info.source is Node3D and senses.threat == null:
		senses.shot_at_from(info.source as Node3D, (info.source as Node3D).global_position)


## --- Contrato de combatente

func eye_position() -> Vector3:
	return global_position + Vector3.UP * lerpf(1.64, 1.1, crouch_ratio) + motor.lean_offset


func aim_point() -> Vector3:
	return global_position + Vector3.UP * lerpf(1.28, 0.82, crouch_ratio) + motor.lean_offset * 0.7


func take_damage(info: DamageInfo) -> void:
	if not alive:
		return
	health -= info.amount
	hurt_at = hub.time
	suppression = minf(1.0, suppression + 0.35)
	alarm_until = hub.time + 20.0
	var attacker := info.source as Node3D
	if attacker and attacker != self and attacker.get("team") != team:
		last_attacker = attacker
		senses.shot_at_from(attacker, attacker.global_position)
	Events.combatant_hit.emit(self, info)
	if health > 0.0:
		gun.jolt(info.amount)
		body.flinch(clampf(info.amount / 35.0, 0.3, 1.2), info.direction)
		next_think = minf(next_think, hub.time + 0.12)
		return
	health = 0.0
	_die(info)


func _die(info: DamageInfo) -> void:
	alive = false
	_died_at = hub.time
	gun.stop()
	velocity = velocity if velocity.length() < 6.0 else velocity.normalized() * 6.0
	collision_layer = 0
	_shape.disabled = true
	squad.fire_done(self)
	body.die(info, velocity)
	velocity = Vector3.ZERO
	senses.clear()
	Events.combatant_died.emit(self, info)


func respawn(at: Transform3D) -> void:
	if not alive:
		# O corpo antigo fica onde caiu.
		hub.keep_corpse(body)
		_make_body()
	alive = true
	health = max_health
	crouched = false
	crouch_ratio = 0.0
	suppression = 0.0
	hurt_at = -100.0
	alarm_until = -100.0
	last_attacker = null
	velocity = Vector3.ZERO
	global_transform = BotSpawner._upright(at)
	reset_physics_interpolation()
	look_dir = -global_basis.z
	collision_layer = Layers.BOTS
	_shape.disabled = false
	senses.clear()
	motor.reset()
	gun.reset()
	brain.reset()
