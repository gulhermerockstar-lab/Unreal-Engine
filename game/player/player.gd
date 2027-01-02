class_name Player
extends CharacterBody3D
## O jogador: corpo, passo, postura, vida, fôlego, interação. As mãos e armas ficam em ViewModel.

const WALK := 3.5
const SPRINT := 6.0
const CROUCH_WALK := 1.9
const AIM_WALK := 2.3
const GRAVITY := 12.5
const JUMP := 5.1
const STAND := 1.78
const CROUCH := 1.15
const EYE := 0.14            # dos olhos ao topo da cabeça
const REACH := 2.4

var team := 0
var alive := true
var is_bot := false
var health := 100.0
var max_health := 100.0
var display_name := ""
var stamina := 100.0
var aiming := false
var scoped := false
var sprinting := false
var crouched := false
var armor := 0.0
## Trava os comandos durante falas e transições da campanha.
var frozen := false

var yaw := 0.0
var pitch := 0.0
var camera: Camera3D
var view: ViewModel
var bob := 0.0                 # fase do passo, em metros andados
var lean := 0.0
var _height := STAND
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _lamp: SpotLight3D
var _hit_parts := {}
var _hurt_at := -100.0
var _clock := 0.0
var _step_left := 1.2
var _air := 0.0
var _fall := 0.0
var _dip := 0.0
var _dip_speed := 0.0
var _kick := Vector3.ZERO       # recuo visível: x sobe, y lado, z rola
var _kick_speed := Vector3.ZERO
var _shake := 0.0
var _last_vitals := Vector3.ZERO
var _target: Object
var _prompt := ""
var _exhausted := false
var _lag := Basis.IDENTITY
var _death_spin := 0.0
var _smooth_y := 0.0
var _dust := 0.0


func _ready() -> void:
	add_to_group("combatants")
	add_to_group("player")
	display_name = Profile.data.name
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.PROPS | Layers.BOTS
	floor_snap_length = 0.32
	floor_max_angle = deg_to_rad(48.0)
	floor_constant_speed = true
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.3
	_capsule.height = STAND
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND * 0.5
	add_child(_shape)
	_make_hitbox("head", 0.13, 0.0)
	_make_hitbox("torso", 0.22, 0.68)
	_make_hitbox("limb", 0.19, 0.85)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.top_level = true
	camera.near = 0.03
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	camera.make_current()
	_lamp = SpotLight3D.new()
	_lamp.visible = false
	_lamp.light_color = Color(0.93, 0.97, 1.0)
	_lamp.light_energy = 6.0
	_lamp.spot_range = 32.0
	_lamp.spot_angle = 24.0
	_lamp.spot_angle_attenuation = 1.4
	_lamp.light_volumetric_fog_energy = 0.7
	_lamp.shadow_enabled = int(Graphics.profile().lights) >= 2
	_lamp.position = Vector3(0.1, -0.12, -0.15)
	camera.add_child(_lamp)
	view = ViewModel.new()
	view.name = "View"
	view.player = self
	camera.add_child(view)
	yaw = rotation.y
	_place_camera(0.0)
	Events.explosion.connect(_on_explosion)
	Events.player_spawned.emit.call_deferred(self)


func _make_hitbox(part: String, radius: float, height: float) -> void:
	var area := Area3D.new()
	area.collision_layer = Layers.HITBOX
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("combatant", self)
	area.set_meta("part", part)
	var shape := CollisionShape3D.new()
	if height > 0.0:
		shape.shape = CapsuleShape3D.new()
		shape.shape.height = height
	else:
		shape.shape = SphereShape3D.new()
	shape.shape.radius = radius
	area.add_child(shape)
	add_child(area)
	_hit_parts[part] = area


# --- Contrato de combatente ---

func eye_position() -> Vector3:
	return global_position + Vector3.UP * (_height - EYE) + Basis(Vector3.UP, yaw).x * lean * 0.34


func aim_point() -> Vector3:
	return global_position + Vector3.UP * _height * 0.7 + Basis(Vector3.UP, yaw).x * lean * 0.2


func aim_basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


func take_damage(info: DamageInfo) -> void:
	if not alive or frozen:
		return
	health -= info.amount
	_hurt_at = _clock
	Events.combatant_hit.emit(self, info)
	Events.player_damaged.emit(info)
	Sfx.play("hurt", -3.0, randf_range(0.94, 1.05))
	Controls.vibrate(0.4, clampf(info.amount / 50.0, 0.2, 1.0), 0.16)
	add_kick(Vector3(randf_range(-0.5, 1.0), randf_range(-1.0, 1.0), randf_range(-2.0, 2.0)) * clampf(info.amount * 0.08, 0.5, 3.0))
	if health > 0.0:
		return
	health = 0.0
	alive = false
	aiming = false
	sprinting = false
	_death_spin = 1.0 if randf() > 0.5 else -1.0
	_lamp.visible = false
	view.put_away()
	collision_layer = 0
	_set_prompt("")
	Profile.add_stat("deaths")
	_emit_vitals()
	Events.combatant_died.emit(self, info)


func respawn(at: Transform3D) -> void:
	var fresh := not alive
	alive = true
	health = max_health
	stamina = 100.0
	collision_layer = Layers.PLAYER
	velocity = Vector3.ZERO
	global_transform = Transform3D(Basis.IDENTITY, at.origin)
	yaw = atan2(at.basis.z.x, at.basis.z.z)
	pitch = 0.0
	crouched = false
	_height = STAND
	_smooth_y = global_position.y
	_kick = Vector3.ZERO
	_kick_speed = Vector3.ZERO
	_lag = aim_basis()
	_hurt_at = -100.0
	reset_physics_interpolation()
	if fresh or view.slots.is_empty():
		view.equip_loadout()
	_emit_vitals()
	Events.player_spawned.emit(self)


## Munição ou cura recolhida. Devolve se serviu para algo.
func resupply(kind: String) -> bool:
	if kind == "medkit":
		if health >= max_health:
			return false
		health = max_health
		_emit_vitals()
		return true
	return view.resupply()


func add_kick(amount: Vector3) -> void:
	_kick_speed += amount


func shake(amount: float) -> void:
	_shake = minf(1.4, maxf(_shake, amount))


func _on_explosion(at: Vector3, radius: float) -> void:
	var near := clampf(1.4 - global_position.distance_to(at) / (radius * 3.0), 0.0, 1.0)
	if near > 0.0:
		shake(near * 1.2)
		Controls.vibrate(near * 0.6, near, 0.35 * near)


# --- Corpo ---

func _physics_process(delta: float) -> void:
	_clock += delta
	if not alive:
		velocity = Vector3(0, velocity.y - GRAVITY * delta, 0)
		if not is_on_floor():
			move_and_slide()
		_height = move_toward(_height, 0.42, delta * 2.6)
		return
	var free := not frozen and Game.state == Game.State.PLAYING or Game.state == Game.State.LOADING and not frozen
	var wish := Controls.move_vector().limit_length(1.0) if free else Vector2.ZERO
	_stance(wish, free, delta)
	var speed := WALK
	if sprinting:
		speed = SPRINT
	elif crouched:
		speed = CROUCH_WALK
	elif aiming:
		speed = AIM_WALK
	speed *= view.weight()
	if wish.y < 0.0:
		speed *= 0.82
	var flat := Basis(Vector3.UP, yaw) * Vector3(wish.x, 0, -wish.y) * speed
	var on_ground := is_on_floor()
	# Inércia: arranca e para aos poucos, e no ar quase não muda de rumo.
	var grip := (11.0 if wish != Vector2.ZERO else 13.0) if on_ground else 1.6
	var level := Vector3(velocity.x, 0, velocity.z).lerp(flat, 1.0 - exp(-grip * delta))
	velocity.x = level.x
	velocity.z = level.z
	if on_ground:
		_air = 0.0
	else:
		_air += delta
		velocity.y -= GRAVITY * delta
	if free and Input.is_action_just_pressed("jump") and _air < 0.12 and stamina > 8.0:
		if crouched and _can_stand():
			crouched = false
		elif not crouched:
			velocity.y = JUMP
			_air = 1.0
			stamina -= 9.0
			Sfx.play("jump", -10.0)
	_fall = minf(velocity.y, 0.0)
	_step_over(flat, delta)
	move_and_slide()
	_push()
	if is_on_floor() and not on_ground and _fall < -2.5:
		_land(-_fall)
	_walk_sounds(delta)
	_fit_shape(delta)
	_recover(delta)
	if global_position.y < -40.0:
		var info := DamageInfo.new()
		info.amount = 9999.0
		take_damage(info)
	_look_for_things()
	_emit_vitals()


func _stance(wish: Vector2, free: bool, delta: float) -> void:
	if free:
		if Settings.value("toggle_crouch"):
			if Input.is_action_just_pressed("crouch"):
				if not crouched:
					crouched = true
				elif _can_stand():
					crouched = false
		else:
			var want := Input.is_action_pressed("crouch")
			if want or _can_stand():
				crouched = want
	_exhausted = stamina < 2.0 or _exhausted and stamina < 28.0
	var run := free and Input.is_action_pressed("sprint") and wish.y > 0.55 and not _exhausted and not view.blocks_sprint()
	# No toque, empurrar o joystick até o fim já corre.
	if free and Controls.is_touch() and Controls.touch_move.length() > 0.98 and wish.y > 0.8 and not _exhausted and not view.blocks_sprint():
		run = true
	if run and crouched and _can_stand():
		crouched = false
	sprinting = run and not crouched
	if sprinting:
		aiming = false
		stamina = maxf(0.0, stamina - 11.0 * delta)
	else:
		stamina = minf(100.0, stamina + (20.0 if wish == Vector2.ZERO else 13.0) * delta)
	var side := 0.0
	if free and not sprinting:
		side = Input.get_action_strength("lean_right") - Input.get_action_strength("lean_left")
	if side != 0.0:
		var from := global_position + Vector3.UP * (_height - EYE)
		var hit := _ray(from, from + Basis(Vector3.UP, yaw).x * side * 0.6, Layers.WORLD)
		if hit:
			side *= clampf((from.distance_to(hit.position) - 0.22) / 0.34, 0.0, 1.0)
	lean = lerpf(lean, side, 1.0 - exp(-9.0 * delta))


func _can_stand() -> bool:
	var from := global_position + Vector3.UP * (_capsule.height - 0.3)
	var query := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.22     # mais fina que o corpo: encostar numa parede não impede de levantar
	query.shape = ball
	query.collision_mask = Layers.WORLD | Layers.PROPS
	query.transform.origin = from
	query.motion = Vector3.UP * (STAND - _capsule.height)
	return get_world_3d().direct_space_state.cast_motion(query)[0] > 0.98


func _fit_shape(delta: float) -> void:
	_height = move_toward(_height, CROUCH if crouched else STAND, delta * 3.4)
	_capsule.height = _height
	_shape.position.y = _height * 0.5
	_hit_parts.head.position = eye_position() - global_position
	_hit_parts.torso.position.y = _height * 0.64
	_hit_parts.limb.position.y = _height * 0.26
	(_hit_parts.limb.get_child(0).shape as CapsuleShape3D).height = maxf(0.4, _height * 0.48)


## Degraus e soleiras de até 35 cm: testa o caminho um pouco mais alto.
func _step_over(flat: Vector3, delta: float) -> void:
	if flat.length() < 0.5 or not is_on_floor():
		return
	var motion := flat * delta * 2.0
	if not test_move(global_transform, motion):
		return
	var raised := global_transform.translated(Vector3.UP * 0.35)
	if test_move(global_transform, Vector3.UP * 0.35) or test_move(raised, motion):
		return
	var down := KinematicCollision3D.new()
	if test_move(raised.translated(motion), Vector3.DOWN * 0.36, down) and down.get_normal().y > 0.7:
		global_position += Vector3.UP * maxf(0.0, 0.35 - down.get_travel().length() + 0.005)


func _push() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as RigidBody3D
		if body and hit.get_normal().y < 0.6:
			var push := -hit.get_normal()
			push.y = 0.0
			var gap := maxf(0.0, Vector3(velocity.x, 0, velocity.z).dot(push) + 1.0 - body.linear_velocity.dot(push))
			body.apply_impulse(push * minf(gap, 2.5) * 5.5, hit.get_position() - body.global_position)


func _land(speed: float) -> void:
	_dip_speed -= speed * 0.17
	Sfx.footstep(global_position, _surface(), true)
	Sfx.play("land", -8.0 + speed * 0.6)
	Events.noise_made.emit(global_position, 6.0 + speed * 2.0, self, "step")
	if speed > 9.5:
		var info := DamageInfo.new()
		info.amount = (speed - 9.5) * 13.0
		info.position = global_position
		info.direction = Vector3.DOWN
		take_damage(info)


func _surface() -> String:
	var from := global_position + Vector3.UP * 0.3
	var hit := _ray(from, from + Vector3.DOWN * 0.8, Layers.WORLD | Layers.PROPS)
	return Surfaces.of(hit.collider) if hit else "concrete"


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _walk_sounds(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.5:
		_step_left = minf(_step_left, 0.4)
		return
	bob += speed * delta
	_step_left -= speed * delta
	if _step_left > 0.0:
		return
	_step_left = 1.38 if sprinting else (0.82 if crouched else 1.05)
	var place := _surface()
	Sfx.footstep(global_position, place, sprinting)
	Events.noise_made.emit(global_position, 17.0 if sprinting else (2.5 if crouched else 7.5), self, "step")


func _recover(delta: float) -> void:
	# Fora de combate o fôlego volta até 60%; o resto pede um kit.
	if _clock - _hurt_at > 6.0 and health < max_health * 0.6:
		health = minf(max_health * 0.6, health + 11.0 * delta)


func _emit_vitals() -> void:
	var now := Vector3(ceilf(health), max_health, ceilf(stamina))
	if now != _last_vitals:
		_last_vitals = now
		Events.player_vitals.emit(health, max_health, stamina)


func _look_for_things() -> void:
	var from := eye_position()
	var query := PhysicsRayQueryParameters3D.create(from, from - aim_basis().z * REACH, Layers.INTERACT | Layers.WORLD, [get_rid()])
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_target = hit.collider if hit and hit.collider.has_method("interact") else null
	var text: String = _target.prompt() if _target and _target.has_method("prompt") else ""
	_set_prompt(text)
	if text != "" and not frozen and Input.is_action_just_pressed("interact"):
		_target.interact(self)
		view.reach_out()


func _set_prompt(text: String) -> void:
	if text != _prompt:
		_prompt = text
		Events.interact_prompt.emit(text)


# --- Câmera, a cada quadro ---

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	var look := Controls.look_delta()
	if alive and not frozen:
		look = _assist(look, delta)
		yaw = wrapf(yaw - look.x, -PI, PI)
		pitch = clampf(pitch - look.y, -1.48, 1.48)
		if Input.is_action_just_pressed("flashlight"):
			_lamp.visible = not _lamp.visible
			Sfx.play("dry", -12.0, 1.5)
	_place_camera(delta)
	view.tick(delta, look)


func flashlight_on() -> bool:
	return _lamp.visible


## Com o dedo ou a alavanca, a mira freia perto do alvo e o acompanha de leve.
func _assist(look: Vector2, delta: float) -> Vector2:
	var strength := Controls.aim_assist_strength()
	if strength <= 0.0:
		return look
	var eye := eye_position()
	var forward := -aim_basis().z
	var best: Node3D
	var best_angle := 0.11 if not aiming else 0.075
	for other in get_tree().get_nodes_in_group("combatants"):
		if other == self or not other.alive or other.team == team:
			continue
		var offset: Vector3 = other.aim_point() - eye
		var angle := forward.angle_to(offset)
		if offset.length() < 55.0 and angle < best_angle and _ray(eye, other.aim_point(), Layers.SIGHT).is_empty():
			best_angle = angle
			best = other
	if best == null:
		return look
	var offset: Vector3 = best.aim_point() - eye
	var across: Vector3 = best.velocity - velocity
	var local := aim_basis().inverse() * across
	var pull := Vector2(local.x, -local.y) / maxf(offset.length(), 2.0) * delta * strength * 0.65
	var active := look.length() > 0.0001 or Controls.move_vector() != Vector2.ZERO
	return look * (1.0 - 0.45 * strength) + (pull if active else Vector2.ZERO)


func _place_camera(delta: float) -> void:
	var step := minf(delta, 0.05)
	var body := get_global_transform_interpolated().origin if is_inside_tree() else position
	# Escadas e agachar sem degraus na imagem
	_smooth_y = lerpf(_smooth_y, body.y, 1.0 - exp(-18.0 * step)) if absf(_smooth_y - body.y) < 0.6 and is_on_floor() else body.y
	_dip_speed += (-_dip * 130.0 - _dip_speed * 15.0) * step
	_dip += _dip_speed * step
	_kick_speed += (-_kick * 160.0 - _kick_speed * 19.0) * step
	_kick += _kick_speed * step
	_shake = maxf(0.0, _shake - step * 1.5)
	var amount := float(Settings.value("head_bob")) * (0.25 if aiming else 1.0)
	var speed := Vector2(velocity.x, velocity.z).length() if is_on_floor() and alive else 0.0
	var pace := clampf(speed / WALK, 0.0, 1.7) * amount
	var phase := bob * PI / (1.38 if sprinting else 1.05)
	var sway := Vector3(cos(phase) * 0.016, -absf(sin(phase)) * 0.034 + 0.017, 0) * pace
	var frame := aim_basis()
	var bodycam: bool = Settings.value("bodycam")
	if bodycam:
		# Câmera presa ao peito: chega atrasada, mais baixa e balança com o tronco.
		_lag = _lag.orthonormalized().slerp(frame.orthonormalized(), 1.0 - exp(-11.0 * step)) if delta > 0.0 else frame
		frame = _lag
		sway = sway * 1.9 + Vector3(0, -0.13, -0.06)
	var eye := Vector3(body.x, _smooth_y, body.z) + Vector3.UP * (_height - EYE + _dip) + Basis(Vector3.UP, yaw).x * lean * 0.34
	var jitter := Vector3.ZERO
	if _shake > 0.0:
		var t := _clock * 38.0 + Time.get_ticks_msec() * 0.001
		jitter = Vector3(sin(t * 1.3) + sin(t * 2.9), sin(t * 1.7 + 2.0) + sin(t * 3.3), sin(t * 2.1 + 4.0)) * 0.011 * _shake * _shake
	var roll := -lean * 0.15 - sin(phase) * 0.0045 * pace + _kick.z * 0.01
	if bodycam:
		roll -= sin(phase) * 0.011 * pace
	if not alive:
		roll += _death_spin * clampf((STAND - _height) / 1.3, 0.0, 1.0) * 1.15
	camera.global_transform = Transform3D(frame * Basis.from_euler(Vector3(_kick.x * 0.014 + jitter.x - _dip * 0.35, _kick.y * 0.012 + jitter.y, roll + jitter.z)), eye + frame * sway)
	var wanted := float(Settings.value("fov")) + (14.0 if bodycam else 0.0)
	if sprinting:
		wanted += 5.0
	camera.fov = view.camera_fov(wanted, step)
