class_name BotActions
extends RefCounted
## Como cada ação é executada. O pensamento roda de 4 a 10 vezes por segundo; passo e mira são contínuos.

const Pace := BotMotor.Pace

var bot: Bot
var brain: BotBrain
var _until := 0.0
var _phase := ""
var _goal := Vector3.INF
var _look_at := Vector3.INF
var _look_until := 0.0
var _peeks := 0
var _legs: Array[Vector3] = []
var _search_left := 0
var _search_center := Vector3.INF
var _search_until := -1.0
var _visited: Array[Vector3] = []
var _slot := -1
var _exposed := 0.0
var _last_peek_hit := 0.0


func _init(owner_bot: Bot, owner_brain: BotBrain) -> void:
	bot = owner_bot
	brain = owner_brain


func reset() -> void:
	_phase = ""
	_until = 0.0
	_goal = Vector3.INF
	_legs.clear()
	_search_until = -1.0
	_look_at = Vector3.INF


func searching() -> bool:
	return bot.hub.time < _search_until and _search_left > 0


func path_failed(goal: Vector3) -> void:
	_visited.append(goal)
	if _visited.size() > 6:
		_visited.pop_front()
	_goal = Vector3.INF
	_until = 0.0


func leave(action: String) -> void:
	bot.gun.stop()
	bot.gun.loose = 1.0
	bot.motor.lean_target = 0.0
	if action in ["cover", "suppress", "retreat"]:
		bot.crouched = false
	if action == "cover" or action == "retreat":
		bot.hub.release_cover(bot)


func enter(action: String, s: Dictionary) -> void:
	_phase = ""
	_until = 0.0
	_goal = Vector3.INF
	_exposed = 0.0
	match action:
		"cover", "retreat":
			_peeks = 0
			brain.spot = null
			var eye: Vector3 = _threat_eye(s)
			var away := (bot.global_position - eye).normalized() if action == "retreat" else Vector3.ZERO
			brain.cover.begin(eye, 40.0 if action == "retreat" else bot.traits.range, away)
		"flank":
			brain.flank_dir = bot.squad.flank_side(bot, s.target)
			_plan_flank(s)
		"search":
			if s.threat:
				_search_center = s.threat.position + s.threat.velocity * 1.5
			_search_left = int(4 * bot.traits.patience) + 1
			_search_until = bot.hub.time + 30.0 * bot.traits.patience
		"grenade":
			bot.gun.throw_grenade(s.threat.position + s.threat.velocity * 0.4)
			bot.squad.next_grenade = bot.hub.time + randf_range(9.0, 18.0)
			bot.motor.stop()
		"patrol":
			bot.crouched = false


func run(action: String, s: Dictionary, delta: float) -> void:
	match action:
		"patrol": _patrol()
		"follow": _follow()
		"investigate": _investigate(s)
		"search": _search()
		"inspect": _inspect()
		"engage": _engage(s)
		"cover": _cover(s, delta)
		"retreat": _retreat(s)
		"suppress": _suppress(s)
		"flank": _flank(s)
		"push": _push(s)
		"reload": _reload(s)
		"flee": _flee(s)
		"grenade": _face(s.threat.position + Vector3.UP * 2.0 if s.threat else bot.eye_position() + bot.look_dir)
	_aim_if_seen(action, s)


## --- Apoio

func _threat_eye(s: Dictionary) -> Vector3:
	return s.threat.position + Vector3.UP * 1.5 if s.threat else bot.eye_position() + bot.look_dir * 15.0


## Vira a cabeça aos poucos para o ponto.
func _face(at: Vector3) -> void:
	var wanted := (at - bot.eye_position())
	if wanted.length_squared() < 0.01:
		return
	bot.look_dir = bot.look_dir.slerp(wanted.normalized(), 0.5) if bot.look_dir.dot(wanted.normalized()) > -0.98 else bot.look_dir.rotated(Vector3.UP, 0.8)


## Andando: olha para a frente do caminho e espia os lados de vez em quando.
func _scan_ahead(width: float) -> void:
	var now := bot.hub.time
	if now > _look_until:
		_look_until = now + randf_range(0.7, 2.0)
		var forward := Vector3(bot.velocity.x, 0.0, bot.velocity.z)
		if forward.length() < 0.5:
			forward = -bot.global_basis.z
		var turn := randf_range(-width, width) if randf() < 0.6 else 0.0
		_look_at = forward.normalized().rotated(Vector3.UP, turn) + Vector3.UP * randf_range(-0.08, 0.05)
	_face(bot.eye_position() + _look_at * 10.0)


## Viu o inimigo no meio de outra coisa: atira andando, se a ação deixa.
func _aim_if_seen(action: String, s: Dictionary) -> void:
	if action in ["engage", "cover", "suppress", "grenade", "flee"]:
		return
	if s.visible:
		bot.gun.target = s.target
		bot.gun.want_fire = action != "retreat" or s.distance < 25.0
		_face(s.threat.position + Vector3.UP * 1.4)
	else:
		bot.gun.target = null
		bot.gun.want_fire = false


func _wander_point(center: Vector3, near: float, far: float) -> Vector3:
	var angle := randf() * TAU
	return bot.motor.snap(center + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(near, far))


## --- Sem inimigo

func _patrol() -> void:
	var motor := bot.motor
	var now := bot.hub.time
	bot.crouched = false
	if _goal == Vector3.INF:
		if now < _until:
			_scan_ahead(1.6)
			return
		_goal = _next_patrol()
		motor.go(_goal, Pace.JOG if bot.hunt or bot.alerted() else Pace.WALK)
	elif motor.arrived:
		if _goal.distance_to(bot.global_position) < 3.0:
			_visited.append(_goal)
			if _visited.size() > 4:
				_visited.pop_front()
		_goal = Vector3.INF
		_until = now + (randf_range(0.3, 1.0) if bot.hunt else randf_range(0.8, 3.5) / bot.traits.tempo)
	_scan_ahead(0.7)


func _next_patrol() -> Vector3:
	var here := bot.global_position
	# Quem está há muito sem contato vai para onde a briga costuma estar, sem saber o ponto exato.
	if bot.hunt or (bot.hub.time - maxf(bot.senses.curious_time, brain.action_since) > 20.0) or randf() < 0.35:
		var rival := _some_rival()
		if rival:
			return _wander_point(rival.global_position, 6.0, 20.0 if bot.hunt else 32.0)
	var best := Vector3.INF
	var best_score := -INF
	for marker: Node3D in bot.hub.markers("patrol"):
		var at := marker.global_position
		var distance := at.distance_to(here)
		if distance < 4.0 or distance > 70.0:
			continue
		var score := -absf(distance - 22.0) * 0.04 + randf() * 1.2
		for old in _visited:
			if old.distance_to(at) < 3.0:
				score -= 2.0
		for mate in bot.squad.members:
			if mate != bot and mate.motor.moving and mate.motor.goal.distance_to(at) < 6.0:
				score -= 0.8
		if score > best_score:
			best_score = score
			best = at
	return best if best != Vector3.INF else _wander_point(here, 10.0, 30.0)


func _some_rival() -> Node3D:
	var found: Node3D = null
	var best := INF
	for other in bot.hub.combatants:
		if is_instance_valid(other) and other.alive and other.team != bot.team:
			var distance: float = other.global_position.distance_to(bot.global_position) * randf_range(0.7, 1.4)
			if distance < best:
				best = distance
				found = other
	return found


func _follow() -> void:
	var lead := bot.leader
	if _slot < 0:
		_slot = 0
		for mate in bot.squad.members:
			if mate == bot:
				break
			if mate.leader == lead:
				_slot += 1
	# Cunha atrás do líder, alternando os lados; cada um cobre um setor.
	var side := 1.0 if _slot % 2 == 0 else -1.0
	var row := 1.0 + floorf(_slot / 2.0)
	var heading := Vector3(lead.velocity.x, 0.0, lead.velocity.z)
	var moving := heading.length() > 0.8
	var frame: Basis = Basis.looking_at(heading.normalized()) if moving else (lead as Node3D).global_basis.orthonormalized()
	var place := bot.motor.snap(lead.global_position + frame * Vector3(side * 2.2 * row, 0.0, 1.8 * row))
	var gap := bot.global_position.distance_to(place)
	var far := bot.global_position.distance_to(lead.global_position)
	if gap > (1.2 if moving else 3.2):
		bot.motor.go(place, Pace.RUN if far > 9.0 else (Pace.JOG if far > 4.5 or heading.length() > 2.2 else Pace.WALK))
	elif not moving and far < 5.0:
		bot.motor.stop()
	bot.crouched = not moving and lead.eye_position().y - lead.global_position.y < 1.3
	if bot.motor.moving:
		_scan_ahead(0.9)
	else:
		var sector: float = side * (0.9 + 0.5 * row) + sin(bot.hub.time * 0.5 + _slot) * 0.5
		_face(bot.eye_position() + (-frame.z).rotated(Vector3.UP, -sector) * 10.0)


func _investigate(s: Dictionary) -> void:
	var at: Vector3 = s.threat.position if s.threat else bot.senses.curious_at
	if at == Vector3.INF:
		return
	var now := bot.hub.time
	var gap := at.distance_to(bot.global_position)
	if _phase == "":
		# Primeiro para e olha; só depois vai ver.
		_phase = "listen"
		_until = now + randf_range(0.5, 1.4) * bot.traits.patience
		bot.motor.stop()
	if _phase == "listen":
		_face(at + Vector3.UP * 1.3)
		bot.gun.aim_at = at + Vector3.UP * 1.3 if bot.alerted() else Vector3.INF
		if now > _until:
			_phase = "go"
		return
	if _phase == "go":
		bot.gun.aim_at = Vector3.INF
		bot.motor.go(bot.motor.snap(at), Pace.WALK if gap < 12.0 else Pace.JOG)
		_face(at + Vector3.UP * 1.3) if gap < 14.0 else _scan_ahead(0.6)
		if gap < 2.5 or bot.motor.arrived:
			_phase = "sweep"
			_until = now + randf_range(1.5, 3.0)
			bot.motor.stop()
		return
	_scan_ahead(2.4)
	if now > _until:
		bot.senses.curious_time = -100.0
		if s.threat and not s.visible:
			s.threat.level = 0.2
		_search_center = at
		_search_left = 2
		_search_until = now + 10.0


func _search() -> void:
	var now := bot.hub.time
	if _goal == Vector3.INF:
		if now < _until:
			_scan_ahead(2.2)
			return
		if _search_left <= 0 or _search_center == Vector3.INF:
			bot.senses.threat = null
			bot.senses.contacts.clear()
			_search_until = -1.0
			return
		_search_left -= 1
		# Começa no último ponto conhecido e vai abrindo o círculo.
		var reach := 3.0 + 4.0 * (4 - mini(_search_left, 4))
		_goal = bot.motor.snap(_search_center) if _search_left >= int(4 * bot.traits.patience) else _wander_point(_search_center, reach * 0.5, reach)
		bot.motor.go(_goal, Pace.JOG if bot.traits.aggression > 0.7 else Pace.WALK)
	elif bot.motor.arrived:
		_goal = Vector3.INF
		_until = now + randf_range(0.8, 2.0)
	if bot.motor.moving:
		_scan_ahead(1.0)


func _inspect() -> void:
	var fallen := bot.squad.fallen
	if fallen.is_empty():
		return
	var at: Vector3 = fallen[0].position
	var now := bot.hub.time
	if at.distance_to(bot.global_position) > 1.6 and not (bot.motor.arrived and _phase == "go"):
		_phase = "go"
		bot.motor.go(bot.motor.snap(at), Pace.JOG)
		_scan_ahead(1.0)
		return
	if _phase != "look":
		_phase = "look"
		_until = now + randf_range(1.6, 2.8)
		bot.motor.stop()
		bot.crouched = true
	_face(at + Vector3.UP * 0.2)
	if now > _until:
		fallen.pop_front()
		bot.crouched = false
		# Aproveita a munição que achou.
		bot.gun.grenades = maxi(bot.gun.grenades, 1)


## --- Em combate

func _engage(s: Dictionary) -> void:
	var now := bot.hub.time
	bot.gun.target = s.target
	bot.gun.want_fire = true
	_face(s.threat.position + Vector3.UP * 1.4)
	if now < _until:
		return
	_until = now + randf_range(0.6, 1.7) / bot.traits.tempo
	var to: Vector3 = s.threat.position - bot.global_position
	to.y = 0.0
	var ahead := to.normalized()
	var side := ahead.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
	var range_gap: float = s.distance - bot.traits.range
	bot.crouched = s.distance > 14.0 and randf() < 0.25 + bot.traits.caution * 0.2
	if randf() < 0.28 and s.distance > 7.0:
		bot.motor.stop()      # planta os pés para acertar
		return
	var step := side * randf_range(1.5, 3.5) + ahead * clampf(range_gap * 0.35, -3.0, 4.0)
	bot.motor.go(bot.motor.snap(bot.global_position + step), Pace.JOG if absf(range_gap) > 6.0 else Pace.WALK)


func _cover(s: Dictionary, delta: float) -> void:
	var now := bot.hub.time
	var gun := bot.gun
	var eye := _threat_eye(s)
	if brain.spot == null:
		_shoot_if_visible(s)
		if not brain.cover.done and not brain.cover.step():
			return
		if brain.cover.best == null:
			brain.avoid("cover", 7.0)
			return
		brain.spot = brain.cover.best
		bot.hub.reserve_cover(brain.spot.position, bot)
		_phase = "move"
	var spot := brain.spot
	match _phase:
		"move":
			bot.crouched = false
			_shoot_if_visible(s)
			bot.motor.go(spot.position, Pace.RUN if spot.position.distance_to(bot.global_position) > 3.0 else Pace.JOG)
			if spot.position.distance_to(bot.global_position) < 0.75 or bot.motor.arrived:
				_hide(now)
		"hide":
			gun.target = null
			gun.want_fire = false
			gun.aim_at = eye
			_face(eye)
			bot.crouched = spot.low or bot.suppression > 0.5
			if spot.position.distance_to(bot.global_position) > 0.6:
				bot.motor.go(spot.position, Pace.JOG)
			if gun.mag_ratio() < 0.35:
				gun.reload()
			# Se o inimigo o vê escondido, a cobertura não serve mais.
			_exposed = _exposed + delta if s.visible else 0.0
			if _exposed > 0.5 or (spot.threat.distance_to(eye) > 7.0 and not brain.cover.still_good(spot, eye)):
				_drop_cover(eye)
			elif now > _until and not gun.busy():
				_phase = "peek"
				_peeks += 1
				_until = now + randf_range(1.6, 3.6) * (1.3 if s.role == "suppress" else 1.0)
				_last_peek_hit = bot.hurt_at
		"peek":
			bot.crouched = false
			if not spot.low and spot.side != 0.0:
				bot.motor.lean_target = spot.side * 0.3
				bot.motor.go(spot.peek, Pace.WALK)
			_shoot_if_visible(s)
			if not s.visible:
				_cover_fire(s, eye)
			var hit_now := bot.hurt_at > _last_peek_hit
			if now > _until or hit_now or gun.ammo == 0 or bot.suppression > 0.55 + bot.traits.aggression * 0.4:
				_hide(now)
				if _peeks >= 3 and not s.visible:
					# Ninguém apareceu: muda de posição em vez de repetir o mesmo canto.
					brain.avoid("cover", randf_range(4.0, 8.0))


func _hide(now: float) -> void:
	_phase = "hide"
	bot.motor.lean_target = 0.0
	_until = now + randf_range(0.7, 2.0) * (0.6 + bot.traits.caution * 0.8) / bot.traits.tempo + bot.suppression * 1.2


func _drop_cover(eye: Vector3) -> void:
	brain.spot = null
	_exposed = 0.0
	bot.hub.release_cover(bot)
	brain.cover.begin(eye, bot.traits.range)


func _shoot_if_visible(s: Dictionary) -> void:
	bot.gun.target = s.target if s.visible else null
	bot.gun.want_fire = s.visible
	if s.visible:
		bot.gun.loose = 1.0
		bot.gun.aim_at = Vector3.INF
	_face(_threat_eye(s))


## Atira onde o inimigo sumiu, para segurá-lo lá.
func _cover_fire(s: Dictionary, eye: Vector3) -> void:
	bot.gun.target = null
	bot.gun.aim_at = eye
	bot.gun.loose = 1.8
	bot.gun.want_fire = s.threat != null and s.since < 3.5 and s.threat.error < 4.0 and bot.gun.mag_ratio() > 0.4 \
		and bot.hub.can_ray() and _shot_reaches(eye)


func _shot_reaches(at: Vector3) -> bool:
	var eye := bot.eye_position()
	var hit := bot.hub.ray(eye, at)
	return hit.is_empty() or hit.position.distance_to(eye) > eye.distance_to(at) * 0.6


func _suppress(s: Dictionary) -> void:
	var now := bot.hub.time
	if s.visible:
		_shoot_if_visible(s)
	else:
		var eye := _threat_eye(s)
		bot.gun.target = null
		bot.gun.loose = 2.2
		if now > _look_until:
			# Varre as beiradas de onde ele se escondeu.
			_look_until = now + randf_range(0.5, 1.1)
			_look_at = eye + Vector3(randf_range(-0.9, 0.9), randf_range(-0.5, 0.3), randf_range(-0.9, 0.9))
			_exposed = 1.0 if _shot_reaches(_look_at) else 0.0
		bot.gun.aim_at = _look_at
		bot.gun.want_fire = _exposed > 0.5 and bot.gun.mag_ratio() > 0.15
		_face(eye)
		if _exposed < 0.5 and brain.age() > 1.5:
			brain.avoid("suppress", 4.0)
	bot.crouched = s.distance > 12.0
	if s.distance > bot.traits.range * 1.5 and not s.visible:
		bot.crouched = false
		bot.motor.go(bot.motor.snap(s.threat.position), Pace.JOG)
	else:
		bot.motor.stop()


func _plan_flank(s: Dictionary) -> void:
	_legs.clear()
	var here := bot.global_position
	var there: Vector3 = s.threat.position
	var line := there - here
	line.y = 0.0
	var side: Vector3 = line.normalized().cross(Vector3.UP) * brain.flank_dir
	var width := clampf(line.length() * 0.65, 7.0, 22.0)
	# Duas pernas: abre para o lado e depois fecha por trás. Fica com o primeiro desvio que o mapa permite.
	for scale: float in [1.0, 0.7, 1.35]:
		var wide := bot.motor.snap(here + line * 0.45 + side * width * scale)
		var behind := bot.motor.snap(there + side * width * 0.55 * scale + line.normalized() * 3.0)
		if absf((wide - here).dot(side)) > 4.0 and (not bot.hub.can_ray() or not bot.hub.clear_line(wide + Vector3.UP * 1.4, there + Vector3.UP * 1.4)):
			_legs = [wide, behind]
			break
		if _legs.is_empty():
			_legs = [wide, behind]


func _flank(s: Dictionary) -> void:
	if s.visible and (s.distance < 13.0 or _legs.size() < 2):
		brain.avoid("flank", 8.0)
		return
	if _legs.is_empty():
		brain.avoid("flank", 10.0)
		return
	bot.motor.go(_legs[0], Pace.RUN if _legs.size() > 1 else Pace.JOG)
	if bot.motor.arrived or bot.global_position.distance_to(_legs[0]) < 1.5:
		_legs.pop_front()
	if _legs.size() < 2:
		_face(s.threat.position + Vector3.UP * 1.3)
	else:
		_scan_ahead(0.5)


func _push(s: Dictionary) -> void:
	var at: Vector3 = s.threat.position
	var gap := at.distance_to(bot.global_position)
	if _goal == Vector3.INF or bot.hub.time > _until:
		_until = bot.hub.time + randf_range(1.0, 2.0)
		# Cada um entra por um ângulo, em vez de todos em fila.
		var spread := minf(gap * 0.3, 5.0)
		_goal = bot.motor.snap(at + Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread)))
	bot.motor.go(_goal, Pace.JOG if gap > 9.0 else Pace.WALK)
	_face(at + Vector3.UP * 1.3)
	if gap < 14.0:
		bot.gun.aim_at = at + Vector3.UP * 1.3
	if gap < 2.5 or (bot.motor.arrived and gap < 5.0):
		# Chegou e ele não está: passa a procurar.
		s.threat.level = minf(s.threat.level, 0.5)
		s.threat.known_at = minf(s.threat.known_at, bot.hub.time - 6.0)
		brain.avoid("push", 6.0)


func _reload(s: Dictionary) -> void:
	bot.gun.reload()
	if s.threat == null:
		bot.motor.stop()
		_scan_ahead(1.2)
		return
	# Recarrega andando para fora da linha de tiro, ou agachado se não há para onde ir.
	_face(_threat_eye(s))
	if s.visible and bot.hub.time > _until:
		_until = bot.hub.time + 1.0
		if brain.cover.done and brain.cover.best == null:
			brain.cover.begin(_threat_eye(s), bot.traits.range)
		var away: Vector3 = (bot.global_position - s.threat.position).normalized()
		var side := away.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
		bot.motor.go(bot.motor.snap(bot.global_position + away * 2.0 + side * 3.0), Pace.JOG)
	if not brain.cover.done and brain.cover.step() and brain.cover.best:
		bot.motor.go(brain.cover.best.position, Pace.RUN)
		bot.hub.reserve_cover(brain.cover.best.position, bot)
		_until = bot.hub.time + 4.0
	bot.crouched = not s.visible or bot.motor.arrived


func _retreat(s: Dictionary) -> void:
	if brain.spot == null:
		if not brain.cover.done and not brain.cover.step():
			return
		if brain.cover.best:
			brain.spot = brain.cover.best
			bot.hub.reserve_cover(brain.spot.position, bot)
			_goal = brain.spot.position
		elif _goal == Vector3.INF and s.threat:
			var away: Vector3 = (bot.global_position - s.threat.position).normalized()
			_goal = bot.motor.snap(bot.global_position + away * 14.0)
	if _goal == Vector3.INF:
		return
	bot.motor.go(_goal, Pace.RUN)
	if bot.motor.arrived or bot.global_position.distance_to(_goal) < 1.0:
		bot.crouched = true
		if bot.gun.mag_ratio() < 0.7:
			bot.gun.reload()
		if s.visible or brain.age() > 9.0:
			# Encurralado ou refeito: volta a brigar.
			brain.avoid("retreat", 9.0)
	if not s.visible:
		_face(_threat_eye(s)) if bot.motor.arrived else _scan_ahead(0.4)


func _flee(s: Dictionary) -> void:
	bot.gun.stop()
	bot.crouched = false
	if bot.hub.time < _until and bot.motor.moving:
		return
	_until = bot.hub.time + 0.8
	var away: Vector3 = bot.global_position - s.grenade.global_position
	away.y = 0.0
	if away.length() < 0.1:
		away = bot.global_basis.x
	away = away.normalized()
	var best := bot.global_position + away * 9.0
	var far := 0.0
	for turn: float in [0.0, 0.6, -0.6, 1.2, -1.2]:
		var at := bot.motor.snap(bot.global_position + away.rotated(Vector3.UP, turn) * 9.0)
		var gap: float = at.distance_to(s.grenade.global_position)
		if gap > far + 0.5:
			far = gap
			best = at
	bot.motor.go(best, Pace.RUN)
	_scan_ahead(0.2)
