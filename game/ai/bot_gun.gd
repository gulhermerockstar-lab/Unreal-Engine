class_name BotGun
extends RefCounted
## Mira e gatilho com limites humanos: a mira persegue o alvo com inércia, passa do ponto e corrige,
## parte de um erro grande que vai diminuindo, e o alvo é visto com atraso.

const HISTORY := 0.05          # intervalo entre amostras da posição vista

var bot: Bot
var aim_dir := Vector3.FORWARD
var raised := false
## Comandos da decisão.
var want_fire := false
var aim_at := Vector3.INF       # ponto fixo (supressão, vigiar um canto)
var target: Node3D
var loose := 1.0                # >1 atira com mais folga (supressão)
var ammo := 0
var reloading := 0.0            # segundos que faltam
var reload_total := 0.0
var grenades := 1
var throwing := 0.0
var shots_fired := 0
var hits := 0
var last_shot := -10.0
var _vel := Vector2.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _error := Vector2.ZERO
var _error_size := 0.0
var _wander := 0.0
var _seed := randf() * 100.0
var _next_shot := 0.0
var _burst_left := 0
var _burst_ready := 0.0
var _past: Array[Vector3] = []
var _past_at := 0.0
var _ready_at := 0.0
var _locked: Node3D
var _line_ok := true
var _line_at := 0.0
var _throw_at := Vector3.ZERO
var _thrown := false


func _init(owner_bot: Bot) -> void:
	bot = owner_bot
	reset()


func reset() -> void:
	ammo = bot.weapon.mag_size
	reloading = 0.0
	throwing = 0.0
	grenades = 2 if bot.traits.grenade > 0.45 else 1
	_locked = null
	_past.clear()
	stop()
	_yaw = bot.global_rotation.y
	_pitch = 0.0
	_vel = Vector2.ZERO
	aim_dir = -bot.global_basis.z


func stop() -> void:
	want_fire = false
	target = null
	aim_at = Vector3.INF
	raised = false


func mag_ratio() -> float:
	return float(ammo) / bot.weapon.mag_size


func busy() -> bool:
	return reloading > 0.0 or throwing > 0.0


func reload() -> void:
	if busy() or ammo >= bot.weapon.mag_size:
		return
	reload_total = bot.weapon.reload_time * randf_range(1.05, 1.35) * (1.0 if bot.difficulty > 1 else 1.15)
	if bot.weapon.kind == "shotgun":
		reload_total = bot.weapon.reload_time * (bot.weapon.mag_size - ammo) + 0.4
	reloading = reload_total
	if bot.viewer_distance < 40.0:
		Sfx.play_at("reload_out", bot.aim_point(), -4.0)
	Events.noise_made.emit(bot.aim_point(), 9.0, bot, "reload")
	bot.body.play("reload", reload_total)


func throw_grenade(at: Vector3) -> void:
	if busy() or grenades <= 0:
		return
	grenades -= 1
	throwing = 1.15
	_thrown = false
	_throw_at = at
	bot.body.play("throw", 1.15)


## Um golpe desvia a mira.
func jolt(amount: float) -> void:
	_vel += Vector2(randf_range(-1.0, 1.0), randf_range(0.3, 1.0)) * minf(amount, 50.0) * 0.06
	_error_size = minf(_error_size + amount * 0.06, bot.traits.error * 1.3)


func tick(delta: float) -> void:
	_actions(delta)
	_aim(delta)
	_trigger(delta)


func _actions(delta: float) -> void:
	if reloading > 0.0:
		var before := reloading
		reloading -= delta
		if before > reload_total * 0.3 and reloading <= reload_total * 0.3 and bot.viewer_distance < 40.0:
			Sfx.play_at("reload_in", bot.aim_point(), -4.0)
		if reloading <= 0.0:
			ammo = bot.weapon.mag_size
			_burst_left = 0
	if throwing > 0.0:
		throwing -= delta
		if not _thrown and throwing < 0.5:
			_thrown = true
			BotGrenade.launch(bot, bot.eye_position() + bot.global_basis.x * -0.25 + Vector3.UP * 0.12, _throw_at)


func _aim(delta: float) -> void:
	var eye := bot.eye_position()
	var now := bot.hub.time
	var goal := eye + bot.look_dir * 20.0
	var skill_error := 0.0
	var wanted := Vector3.INF
	if target and is_instance_valid(target):
		var contact: BotSenses.Contact = bot.senses.contacts.get(target.get_instance_id())
		if target != _locked:
			_locked = target
			_past.clear()
			_new_error(1.0)
		if contact and contact.visible:
			wanted = _seen_point(contact, now)
		elif contact:
			wanted = contact.position + Vector3.UP * 1.1
			_past.clear()
	elif aim_at != Vector3.INF:
		wanted = aim_at
		_locked = null
	else:
		_locked = null
	raised = wanted != Vector3.INF
	if raised:
		goal = wanted
		skill_error = _shrink_error(delta, goal, eye)
	var to := (goal - eye).normalized()
	var yaw := atan2(-to.x, -to.z) + _error.x * skill_error
	var pitch := asin(clampf(to.y, -1.0, 1.0)) + _error.y * skill_error
	# Mola pouco amortecida: a mira passa do ponto e volta, mais nos inexperientes.
	var stiffness := 90.0 if raised else 30.0
	var damping := 2.0 * sqrt(stiffness) * clampf(1.0 - bot.traits.floor * 0.22, 0.55, 0.92)
	var gap := Vector2(wrapf(yaw - _yaw, -PI, PI), pitch - _pitch)
	var step := minf(delta, 0.034)
	_vel += (gap * stiffness - _vel * damping) * step
	_vel = _vel.limit_length(deg_to_rad(bot.traits.turn) * (1.0 - bot.suppression * 0.3))
	_yaw = wrapf(_yaw + _vel.x * step, -PI, PI)
	_pitch = clampf(_pitch + _vel.y * step, -1.3, 1.3)
	aim_dir = Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch))


## Onde o alvo estava há um instante, com a correção que o bot faz pelo movimento.
func _seen_point(contact: BotSenses.Contact, now: float) -> Vector3:
	var head_first: bool = not contact.chest or (bot.difficulty >= 2 and bot.traits.id in ["marksman", "veteran"] and _error_size < bot.traits.floor * 1.6)
	var point: Vector3 = target.eye_position() if head_first and contact.head else target.aim_point()
	if now - _past_at >= HISTORY or _past.is_empty():
		_past_at = now
		_past.append(point)
	var lag: float = clampf(bot.traits.react * 0.55, 0.1, 0.3)
	while _past.size() > maxi(2, int(lag / HISTORY)):
		_past.pop_front()
	var lead := contact.velocity * (lag * lerpf(0.5, 0.95, bot.difficulty / 3.0) + bot.eye_position().distance_to(point) / bot.weapon.muzzle_velocity)
	# Mudanças bruscas de direção enganam: a previsão usa a velocidade da última olhada.
	return _past[0] + lead


func _new_error(amount: float) -> void:
	_error = Vector2.from_angle(randf() * TAU)
	_error.y *= 0.55
	_error_size = maxf(_error_size, bot.traits.error * amount * randf_range(0.7, 1.15) * bot.hub.director.error_scale(target))


func _shrink_error(delta: float, goal: Vector3, eye: Vector3) -> float:
	var distance := maxf(eye.distance_to(goal), 1.0)
	var floor_deg: float = bot.traits.floor * bot.hub.director.error_scale(target)
	floor_deg *= loose
	floor_deg += bot.suppression * 1.3
	floor_deg += Vector2(bot.velocity.x, bot.velocity.z).length() * 0.28
	if target and is_instance_valid(target):
		var across: Vector3 = target.velocity
		var sight := (goal - eye) / distance
		across -= sight * across.dot(sight)
		# Alvo cruzando a frente é mais difícil, e mais ainda de perto.
		floor_deg += rad_to_deg(across.length() / distance) * 0.09 * (1.0 + bot.traits.floor * 0.4)
	_error_size = lerpf(_error_size, floor_deg, 1.0 - exp(-delta / bot.traits.settle))
	_wander += delta
	# O erro passeia: nunca fica parado num ponto.
	_error = _error.rotated(delta * (0.9 + sin(_wander * 1.7 + _seed)))
	_error = _error.normalized() * (0.55 + 0.45 * sin(_wander * 2.3 + _seed * 2.0))
	return deg_to_rad(_error_size)


func _trigger(_delta: float) -> void:
	var now := bot.hub.time
	if not want_fire or busy() or not raised:
		if _ready_at < now:
			_ready_at = now
		return
	if ammo <= 0:
		reload()
		return
	if now < _next_shot or now < _burst_ready:
		return
	var point := _past[0] if target and not _past.is_empty() else (aim_at if target == null else bot.senses.contact_for(target).position + Vector3.UP)
	var eye := bot.eye_position()
	var distance := eye.distance_to(point)
	if target and _burst_left <= 0:
		var contact: BotSenses.Contact = bot.senses.contacts.get(target.get_instance_id())
		if contact == null or (contact.visible and now - contact.seen_since < bot.traits.react * bot.hub.director.react_scale(target)):
			return
	# Só dispara quando a arma já aponta perto de onde ele acredita que o alvo está.
	var tolerance := deg_to_rad(2.2 + _error_size * 0.9) * loose + 0.35 / maxf(distance, 1.0)
	if aim_dir.angle_to(point - eye) > tolerance:
		return
	if now >= _line_at:
		_line_at = now + 0.15
		_line_ok = _friends_clear(eye, distance)
	if not _line_ok or not bot.squad.may_fire(bot, target):
		_burst_left = 0
		return
	_shoot(now, distance, eye)


func _shoot(now: float, distance: float, eye: Vector3) -> void:
	var weapon := bot.weapon
	if _burst_left <= 0:
		_burst_left = maxi(1, roundi(BotArms.rhythm(weapon, distance).shots * bot.traits.burst * randf_range(0.6, 1.4)))
	var still := bot.velocity.length() < 0.6
	var spread := lerpf(weapon.spread_ads, weapon.spread_hip, 0.12 if still else 0.35)
	var frame := Basis.looking_at(aim_dir)
	var result := Ballistics.fire_pellets(bot, eye, frame, spread, weapon)
	shots_fired += 1
	if result.hit:
		hits += 1
	ammo -= 1
	last_shot = now
	_burst_left -= 1
	# O recuo sobe a mira; segurar a rajada é parte da habilidade.
	var control := lerpf(0.55, 0.25, bot.difficulty / 3.0)
	_vel += Vector2(randf_range(-1.0, 1.0) * weapon.recoil.y, weapon.recoil.x) * control * 0.45
	bot.body.kick(weapon.recoil.x)
	if bot.viewer_distance < 140.0:
		var muzzle := bot.body.muzzle()
		if muzzle and bot.viewer_distance < 70.0:
			Fx.muzzle(muzzle, weapon)
		if shots_fired % 3 == 0 or weapon.kind == "sniper":
			Fx.tracer(muzzle.global_position if muzzle else eye, result.end)
	Sfx.shot(weapon, eye, false)
	var gap := 60.0 / weapon.rpm
	if not weapon.automatic:
		gap = maxf(gap, randf_range(0.16, 0.3))
	_next_shot = now + gap
	if _burst_left <= 0:
		_burst_ready = now + BotArms.rhythm(weapon, distance).pause * randf_range(0.7, 1.5) / bot.traits.tempo
		bot.squad.burst_over(bot)


func _friends_clear(eye: Vector3, distance: float) -> bool:
	var end := eye + aim_dir * distance
	for other in bot.hub.combatants:
		if not is_instance_valid(other) or other == bot or other.team != bot.team or not other.alive:
			continue
		var middle: Vector3 = other.aim_point()
		if Geometry3D.get_closest_point_to_segment(middle, eye, end).distance_to(middle) < 0.55:
			return false
	return true
