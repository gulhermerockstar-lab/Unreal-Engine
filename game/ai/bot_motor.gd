class_name BotMotor
extends RefCounted
## Leva o bot pelo mapa: caminho, aceleração, desvio dos outros, degraus, portas e saída de enroscos.

enum Pace { WALK, JOG, RUN }

const SPEED := [1.55, 3.3, 5.1]
const CROUCH_SPEED := 1.45
const ACCEL := 11.0
const BRAKE := 15.0
const GRAVITY := 18.0
const STEP_UP := 0.42

var bot: Bot
var goal := Vector3.INF
var pace := Pace.WALK
var moving := false
var arrived := true
## Inclinação do corpo para o lado ao espiar, em metros, no mundo.
var lean_offset := Vector3.ZERO
var lean_target := 0.0
## Tempo querendo andar sem sair do lugar. O total serve aos testes.
var stalled := 0.0
var stalled_total := 0.0
var failures := 0
var _mark := Vector3.ZERO
var _mark_at := 0.0
var _mark_due := 0.0
var _sidestep := Vector3.ZERO
var _sidestep_until := 0.0
var _has_nav := false
var _nav_check := 0.0
var _next_door := 0.0
var _skip := false
var _yaw_rate := 0.0
var _phase := 0.0
var _next_push := 0.0
var _push := Vector3.ZERO
var _whisker := 0.0
var _whisker_at := 0.0


func _init(owner_bot: Bot) -> void:
	bot = owner_bot


func reset() -> void:
	goal = Vector3.INF
	moving = false
	arrived = true
	stalled = 0.0
	failures = 0
	lean_target = 0.0
	lean_offset = Vector3.ZERO
	_sidestep_until = 0.0


func go(to: Vector3, new_pace: Pace = Pace.JOG) -> void:
	pace = new_pace
	if moving and goal.distance_squared_to(to) < 0.36:
		return
	goal = to
	moving = true
	arrived = false
	failures = 0
	_mark = bot.global_position
	_mark_due = bot.hub.time + 0.9
	if has_nav():
		bot.agent.target_position = to


func stop() -> void:
	moving = false
	arrived = true
	goal = Vector3.INF


func has_nav() -> bool:
	# O mapa de navegação pode ficar pronto depois do bot.
	if not _has_nav and bot.hub.time >= _nav_check:
		_nav_check = bot.hub.time + 1.0
		var map := bot.agent.get_navigation_map()
		_has_nav = NavigationServer3D.map_get_iteration_id(map) > 0 and not NavigationServer3D.map_get_regions(map).is_empty()
		if _has_nav and moving:
			bot.agent.target_position = goal
	return _has_nav


## O ponto andável mais próximo.
func snap(at: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(bot.agent.get_navigation_map(), at) if has_nav() else at


func tick(delta: float) -> void:
	_turn(delta)
	# De longe, um passo a cada dois quadros, com o dobro do tamanho.
	var far := bot.viewer_distance > 60.0
	_skip = far and not _skip
	if _skip:
		return
	var scale := 2.0 if far else 1.0
	var wish := _wish_direction()
	var speed: float = CROUCH_SPEED if bot.crouched else SPEED[pace] * bot.traits.tempo
	if pace == Pace.RUN and not bot.crouched:
		speed *= 1.0 if bot.health > 35.0 else 0.8
	# Ninguém corre a toda de lado ou de costas.
	if wish != Vector3.ZERO:
		var facing := wish.dot(-bot.global_basis.z)
		speed *= lerpf(0.62, 1.0, clampf(facing * 1.2 + 0.3, 0.0, 1.0))
	var flat := Vector3(bot.velocity.x, 0.0, bot.velocity.z)
	var target := wish * speed + _separation()
	flat = flat.move_toward(target, (ACCEL if wish != Vector3.ZERO else BRAKE) * delta * scale)
	var fall := bot.velocity.y - GRAVITY * delta * scale if not bot.is_on_floor() else -0.5
	bot.velocity = Vector3(flat.x, maxf(fall, -40.0), flat.z)
	if flat.length_squared() < 0.0004 and bot.is_on_floor():
		bot.velocity = Vector3.ZERO
	else:
		if scale > 1.0:
			bot.velocity *= scale
		_climb(wish, delta)
		bot.move_and_slide()
		if scale > 1.0:
			bot.velocity /= scale
	_footsteps(flat.length(), delta * scale)
	if wish != Vector3.ZERO:
		_watch_progress(delta * scale)
		_doors(wish)
	else:
		stalled = 0.0


func _wish_direction() -> Vector3:
	if not moving:
		return Vector3.ZERO
	var here := bot.global_position
	var flat_gap := Vector2(goal.x - here.x, goal.z - here.z).length()
	if flat_gap < 0.4 and absf(goal.y - here.y) < 1.5:
		_arrive()
		return Vector3.ZERO
	var direction: Vector3
	if has_nav():
		if bot.agent.is_navigation_finished():
			_arrive()
			return Vector3.ZERO
		direction = bot.agent.get_next_path_position() - here
	else:
		direction = _feel_way(goal - here)
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		return Vector3.ZERO
	direction = direction.normalized()
	if bot.hub.time < _sidestep_until:
		direction = (direction * 0.25 + _sidestep).normalized()
	# Chega freando, não batendo.
	return direction * clampf(flat_gap / 0.9, 0.35, 1.0)


func _arrive() -> void:
	moving = false
	arrived = true


## Sem malha de navegação: tateia a frente e gira para o lado livre.
func _feel_way(to_goal: Vector3) -> Vector3:
	to_goal.y = 0.0
	var ahead := to_goal.normalized()
	if bot.hub.time >= _whisker_at:
		_whisker_at = bot.hub.time + 0.15
		var knee := bot.global_position + Vector3.UP * 0.55
		var reach := minf(1.8, to_goal.length())
		if bot.hub.ray(knee, knee + ahead.rotated(Vector3.UP, _whisker) * reach).is_empty():
			_whisker = move_toward(_whisker, 0.0, 0.25)
			if not bot.hub.ray(knee, knee + ahead.rotated(Vector3.UP, _whisker) * reach).is_empty():
				_whisker += 0.25 * signf(_whisker)
		else:
			for turn: float in [0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.1, -2.1]:
				# Mantém o lado já escolhido para não oscilar.
				var angle: float = turn * (signf(_whisker) if _whisker != 0.0 else 1.0)
				if bot.hub.ray(knee, knee + ahead.rotated(Vector3.UP, angle) * 1.8).is_empty():
					_whisker = angle
					break
	return ahead.rotated(Vector3.UP, _whisker)


func _separation() -> Vector3:
	if bot.hub.time < _next_push:
		return _push
	_next_push = bot.hub.time + 0.07
	_push = Vector3.ZERO
	var here := bot.global_position
	for other in bot.hub.combatants:
		if not is_instance_valid(other) or other == bot or not other.alive:
			continue
		var gap := here - other.global_position
		if absf(gap.y) > 1.5:
			continue
		gap.y = 0.0
		var distance := gap.length()
		if distance > 1.3:
			continue
		if distance < 0.02:
			gap = Vector3(randf() - 0.5, 0.0, randf() - 0.5)
			distance = 0.02
		var away := gap / maxf(distance, 0.02)
		_push += away * (1.3 - distance) * 2.6
		# De frente um para o outro, cada um passa pela sua direita.
		if moving and other.velocity.dot(away) > 0.3:
			_push += away.cross(Vector3.UP) * 0.9
	return _push.limit_length(2.4)


## Sobe degraus que a cápsula não vence sozinha.
func _climb(wish: Vector3, delta: float) -> void:
	if wish == Vector3.ZERO or not bot.is_on_wall() or not bot.is_on_floor():
		return
	var ahead := wish.normalized() * maxf(0.12, bot.velocity.length() * delta)
	var from := bot.global_transform
	if bot.test_move(from, Vector3.UP * STEP_UP):
		return
	var raised := from.translated(Vector3.UP * STEP_UP)
	if bot.test_move(raised, ahead):
		return
	var drop := KinematicCollision3D.new()
	if bot.test_move(raised.translated(ahead), Vector3.DOWN * STEP_UP, drop) and drop.get_normal().y > 0.7:
		var rise := STEP_UP - drop.get_travel().length()
		if rise > 0.02:
			bot.global_position.y += rise + 0.01


func _watch_progress(delta: float) -> void:
	var now := bot.hub.time
	var moved := Vector2(bot.global_position.x - _mark.x, bot.global_position.z - _mark.z).length()
	if moved > 0.35:
		_mark = bot.global_position
		_mark_due = now + 0.9
		stalled = 0.0
		return
	stalled += delta
	if stalled > 0.9:
		stalled_total += delta
	if now < _mark_due:
		return
	_mark_due = now + 0.7
	failures += 1
	var side := bot.global_basis.x * (1.0 if randf() < 0.5 else -1.0)
	_sidestep = (side + bot.global_basis.z * randf_range(0.0, 0.8)).normalized()
	_sidestep_until = now + randf_range(0.3, 0.6)
	if failures >= 2 and has_nav():
		bot.agent.target_position = goal
	if failures == 3 and bot.is_on_floor():
		bot.velocity.y = 4.6     # caixote baixo no caminho: pula
	if failures >= 5:
		# Desiste deste destino; quem decide escolhe outro.
		bot.brain.path_failed(goal)
		if has_nav():
			var free := snap(bot.global_position)
			if free.distance_to(bot.global_position) < 2.5 and bot.viewer_distance > 15.0:
				bot.global_position = free + Vector3.UP * 0.05
		stop()


func _doors(wish: Vector3) -> void:
	if bot.hub.time < _next_door:
		return
	_next_door = bot.hub.time + 0.22
	var chest := bot.global_position + Vector3.UP * 1.1
	var hit := bot.hub.ray(chest, chest + wish.normalized() * 1.25, Layers.WORLD | Layers.INTERACT | Layers.PROPS)
	if hit.is_empty():
		return
	var door: Object = hit.collider
	while door is Node and not door.has_method("interact"):
		door = (door as Node).get_parent()
	if not door is Node or (door.has_method("prompt") and not _opens(door)):
		return
	door.interact(bot)
	_next_door = bot.hub.time + 1.6


## Só interage com o que abre passagem; munição e painéis não interessam ao caminho.
static func _opens(thing: Object) -> bool:
	for key in ["is_open", "open", "opened"]:
		var value: Variant = thing.get(key)
		if value is bool:
			return not value
	var text: String = str(thing.prompt()).to_lower()
	return "abrir" in text or "porta" in text


## Cabeça primeiro, corpo depois: o tronco segue o olhar com inércia, e andando sem mirar segue o passo.
func _turn(delta: float) -> void:
	var wanted := bot.gun.aim_dir if bot.gun.raised else bot.look_dir
	var flat := Vector3(bot.velocity.x, 0.0, bot.velocity.z)
	if not bot.gun.raised and flat.length() > 0.7:
		wanted = flat
	wanted.y = 0.0
	if wanted.length_squared() > 0.001:
		var forward := -bot.global_basis.z
		var gap := forward.signed_angle_to(wanted, Vector3.UP)
		# Parado, tolera uma torção do tronco antes de mexer os pés.
		var slack := 0.0 if flat.length() > 0.4 or absf(_yaw_rate) > 0.2 else 0.5
		var target := 0.0 if absf(gap) < slack else clampf(gap * 5.5, -5.5, 5.5)
		_yaw_rate = move_toward(_yaw_rate, target, delta * 26.0)
		bot.rotate_y(_yaw_rate * delta)
	lean_offset = lean_offset.lerp(bot.global_basis.x * lean_target, 1.0 - exp(-delta * 9.0))


func yaw_rate() -> float:
	return _yaw_rate


func _footsteps(speed: float, delta: float) -> void:
	if speed < 0.6 or not bot.is_on_floor():
		return
	_phase += speed * delta
	var stride := 0.78 if speed < 2.2 else (1.05 if speed < 4.2 else 1.35)
	if _phase < stride:
		return
	_phase = 0.0
	var loud := speed > 3.8
	var quiet := bot.crouched or speed < 1.2
	if bot.viewer_distance < 45.0:
		var floor_body: Object = null
		if bot.get_slide_collision_count() > 0:
			for i in bot.get_slide_collision_count():
				var hit := bot.get_slide_collision(i)
				if hit.get_normal().y > 0.6:
					floor_body = hit.get_collider()
		Sfx.footstep(bot.global_position, Surfaces.of(floor_body), loud)
	Events.noise_made.emit(bot.global_position, 4.0 if quiet else (20.0 if loud else 11.0), bot, "step")
