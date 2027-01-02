class_name BotCover
extends RefCounted
## Procura cobertura aos poucos: cada pensamento avalia alguns candidatos, entre marcadores do mapa e
## pontos achados com raios em volta do bot.

const PER_STEP := 4
const RANGE := 20.0

class Spot:
	var position := Vector3.ZERO
	var threat := Vector3.ZERO      # de onde ela protege
	var low := true                 # dá para atirar por cima, de pé
	var peek := Vector3.ZERO        # de onde se atira quando é alta
	var side := 0.0                 # -1 esquerda, 1 direita, 0 por cima
	var score := -INF

var bot: Bot
var best: Spot
var done := true
var _threat := Vector3.ZERO
var _queue: Array[Vector3] = []
var _marked := 0
var _prefer := 15.0


func _init(owner_bot: Bot) -> void:
	bot = owner_bot


func begin(threat_eye: Vector3, prefer: float, toward := Vector3.ZERO) -> void:
	_threat = threat_eye
	_prefer = prefer
	best = null
	done = false
	_queue.clear()
	_marked = 0
	var here := bot.global_position
	for marker: Node3D in bot.hub.markers("cover"):
		var at := marker.global_position
		var to_threat := threat_eye - at
		to_threat.y = 0.0
		if at.distance_to(here) < RANGE and (-marker.global_basis.z).dot(to_threat.normalized()) > 0.35:
			_queue.append(at)
	_queue.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(here) < b.distance_squared_to(here))
	_queue = _queue.slice(0, 10)
	_marked = _queue.size()
	# Com poucos marcadores, procura sozinho em anéis à volta.
	if _marked < 5:
		var start := randf() * TAU
		for ring: float in [2.5, 5.0, 8.5, 12.0]:
			for i in 6:
				var angle := start + TAU * i / 6.0 + ring
				_queue.append(here + toward * ring * 0.6 + Vector3(cos(angle), 0.0, sin(angle)) * ring)


## Devolve true quando terminou.
func step() -> bool:
	for i in PER_STEP:
		if _queue.is_empty():
			done = true
			return true
		if not bot.hub.can_ray(4):
			return false
		_marked -= 1
		_judge(_queue.pop_front(), _marked >= 0)
	return false


func _judge(at: Vector3, marked: bool) -> void:
	var hub := bot.hub
	if not marked:
		at = bot.motor.snap(at)
		at = _hug(at)
		if at == Vector3.INF:
			return
	if not hub.cover_free(at, bot):
		return
	var feet := at
	var hidden := hub.ray(feet + Vector3.UP * 0.85, _threat)
	if hidden.is_empty() or hidden.position.distance_to(feet) > 2.6:
		return
	var spot := Spot.new()
	spot.position = at
	spot.threat = _threat
	var away := _threat - feet
	away.y = 0.0
	var to_threat := away.normalized()
	if hub.clear_line(feet + Vector3.UP * 1.62, _threat):
		spot.peek = at
	else:
		spot.low = false
		var right := to_threat.cross(Vector3.UP)
		for side: float in ([1.0, -1.0] if randf() < 0.5 else [-1.0, 1.0]):
			var beside := at + right * side * 1.0
			if hub.clear_line(beside + Vector3.UP * 1.5, _threat) and hub.clear_line(feet + Vector3.UP, beside + Vector3.UP):
				spot.side = side
				spot.peek = beside
				break
	var travel := at.distance_to(bot.global_position)
	var score := 3.0 - travel * 0.13 - absf(away.length() - _prefer) * 0.035
	score += 0.7 if marked else 0.0
	score += 0.5 if spot.low else (0.3 if spot.side != 0.0 else -0.9)
	if away.length() < 5.0:
		score -= 1.5
	# Não atravessa a frente do inimigo para se esconder.
	var path := at - bot.global_position
	if travel > 2.0 and path.normalized().dot(to_threat) > 0.8 and travel > away.length() * 0.6:
		score -= 1.0
	spot.score = score + randf() * 0.25
	if best == null or spot.score > best.score:
		best = spot


## Encosta o ponto no obstáculo que fica entre ele e a ameaça.
func _hug(at: Vector3) -> Vector3:
	var knee := at + Vector3.UP * 0.7
	var to := _threat - knee
	to.y = 0.0
	var hit := bot.hub.ray(knee, knee + to.normalized() * 4.0)
	if hit.is_empty() or absf(hit.normal.y) > 0.5:
		return Vector3.INF
	var place: Vector3 = hit.position + hit.normal * 0.5
	place.y = at.y
	return bot.motor.snap(place)


## Ainda protege contra quem está ali?
func still_good(spot: Spot, threat_eye: Vector3) -> bool:
	if not bot.hub.can_ray():
		return true
	return not bot.hub.clear_line(spot.position + Vector3.UP * 0.85, threat_eye)
