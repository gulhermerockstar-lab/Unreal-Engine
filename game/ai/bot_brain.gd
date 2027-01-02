class_name BotBrain
extends RefCounted
## Escolhe o que fazer. Cada ação recebe uma nota pela situação e pelo temperamento; ganha a maior,
## com uma vantagem para a que já está em curso. A execução fica em BotActions.

const COMMIT := {"flank": 5.0, "cover": 2.5, "retreat": 3.0, "grenade": 1.2, "flee": 1.0, "push": 2.0,
	"search": 2.0, "investigate": 1.5, "inspect": 2.0, "suppress": 1.5, "reload": 0.6}

var bot: Bot
var acts: BotActions
var action := ""
var action_since := 0.0
var flank_dir := 1.0
var spot: BotCover.Spot
var cover: BotCover
var scores := {}
## Quanto tempo passou em cada ação, para os testes.
var spent := {}
var _dislike := {}             # ação -> até quando evitar
var _taste := {}               # variação pessoal das notas
var _taste_at := 0.0


func _init(owner_bot: Bot) -> void:
	bot = owner_bot
	cover = BotCover.new(bot)
	acts = BotActions.new(bot, self)
	reset()


func reset() -> void:
	action = ""
	action_since = bot.hub.time
	spot = null
	_dislike.clear()
	acts.reset()


func think(delta: float) -> void:
	var now := bot.hub.time
	if now > _taste_at:
		# O gosto muda com o tempo: a mesma situação não leva sempre à mesma resposta.
		_taste_at = now + randf_range(4.0, 9.0)
		for key: String in ["cover", "engage", "push", "flank", "suppress", "search", "grenade"]:
			_taste[key] = randf_range(-0.09, 0.09)
	var situation := _read_situation(now)
	var next := _pick(situation, now)
	if next != action:
		acts.leave(action)
		action = next
		action_since = now
		acts.enter(action, situation)
	spent[action] = spent.get(action, 0.0) + delta
	acts.run(action, situation, delta)


func age() -> float:
	return bot.hub.time - action_since


func avoid(what: String, seconds: float) -> void:
	_dislike[what] = bot.hub.time + seconds


## Quem já está num papel tende a continuar nele.
func role_inertia(role: String) -> float:
	return 0.9 if action == role else 0.0


func _read_situation(now: float) -> Dictionary:
	var threat := bot.senses.threat
	var s := {"threat": threat, "visible": false, "distance": 999.0, "since": 999.0, "hurt": 1.0 - bot.health / bot.max_health,
		"mag": bot.gun.mag_ratio(), "role": "assault", "grenade": _nearest_grenade(), "target": null, "sure": false}
	if threat:
		s.visible = threat.visible
		s.target = threat.target
		s.distance = threat.position.distance_to(bot.global_position)
		s.since = now - threat.seen_at
		s.news = now - threat.known_at
		s.sure = threat.level >= 0.8
		s.role = bot.squad.role_of(bot)
	return s


func _pick(s: Dictionary, now: float) -> String:
	var t := bot.traits
	var d := bot.hub.director
	var visible: bool = s.visible
	var fear := clampf(s.hurt * 0.9 + bot.suppression * 0.5, 0.0, 1.2)
	scores.clear()
	scores.patrol = 0.12
	if bot.leader and is_instance_valid(bot.leader):
		var gap := bot.global_position.distance_to(bot.leader.global_position)
		scores.follow = 0.2 + clampf((gap - 9.0) / 14.0, 0.0, 1.0) * 0.75
		scores.patrol = -1.0
	if s.grenade:
		scores.flee = 2.0
	if s.threat == null:
		if now - bot.senses.curious_time < 12.0:
			scores.investigate = 0.35 + t.aggression * 0.2
		if not bot.squad.fallen.is_empty():
			scores.inspect = 0.38
		if s.mag < 0.75:
			scores.reload = 0.5
		if acts.searching():
			scores.search = 0.45
	else:
		var news: float = s.news
		if s.mag <= 0.0:
			scores.reload = 1.35
		elif not visible and s.mag < 0.4:
			scores.reload = 0.95
		elif not visible and news > 4.0 and s.mag < 0.8:
			scores.reload = 0.6
		if s.hurt > 0.55:
			scores.retreat = (s.hurt - 0.35) * 1.5 * (0.45 + t.caution * 0.7) + bot.suppression * 0.2
		if visible or (s.sure and news < 6.0):
			scores.cover = 0.42 + t.caution * 0.32 + fear * 0.35 + d.urge("cover", s.target)
			if s.role == "hold":
				scores.cover += 0.12
			if s.distance < 6.0:
				scores.cover -= 0.35
		if visible:
			scores.engage = 0.5 + t.aggression * 0.22 - fear * 0.3 + clampf((9.0 - s.distance) / 9.0, 0.0, 1.0) * 0.45
		if s.sure and s.role == "suppress" and s.mag > 0.15 and (visible or news < 5.0):
			scores.suppress = 0.62 + (0.14 if bot.weapon.kind == "lmg" else 0.0) - fear * 0.15
		if s.sure and s.role == "flank" and s.distance > 9.0:
			scores.flank = 0.55 + t.flank * 0.35 - fear * 0.3 + d.urge("flank", s.target)
		if not visible and s.sure:
			scores.push = 0.32 + t.aggression * 0.35 + clampf(news / 10.0, 0.0, 0.3) - fear * 0.4 + d.urge("push", s.target)
			if _grenade_ok(s, now):
				scores.grenade = 0.45 + t.grenade * 0.5 + d.urge("grenade", s.target)
		if not visible and not s.sure:
			scores.investigate = 0.45 + t.aggression * 0.2
		if not visible and news > 5.0:
			scores.search = 0.5 + clampf((news - 5.0) / 10.0, 0.0, 0.25)
	for key: String in scores:
		scores[key] += _taste.get(key, 0.0)
		if now < _dislike.get(key, 0.0):
			scores[key] -= 0.6
	# Não troca de ideia a cada piscada: a ação em curso ganha vantagem, maior no começo.
	if scores.has(action):
		scores[action] += 0.1 + (0.35 if age() < COMMIT.get(action, 0.0) else 0.0)
	var best := "patrol"
	for key: String in scores:
		if scores[key] > scores.get(best, -INF):
			best = key
	return best


func _grenade_ok(s: Dictionary, now: float) -> bool:
	if bot.gun.grenades <= 0 or bot.gun.busy() or now < bot.squad.next_grenade:
		return false
	var threat: BotSenses.Contact = s.threat
	if s.distance < 10.0 or s.distance > 30.0 or threat.error > 4.0 or s.since < 1.2 or s.news > 9.0:
		return false
	for other in bot.squad.members:
		if other.alive and other.global_position.distance_to(threat.position) < BotGrenade.RADIUS + 1.0:
			return false
	# O arco precisa passar: nada logo à frente nem teto baixo.
	var eye := bot.eye_position()
	var up := (BotGrenade.arc(eye, threat.position)).normalized()
	return bot.hub.can_ray() and bot.hub.clear_line(eye, eye + up * 4.5)


func _nearest_grenade() -> Node3D:
	for node in bot.hub.grenades:
		if not is_instance_valid(node):
			continue
		var gap := node.global_position.distance_to(bot.global_position)
		if gap > 8.5:
			continue
		# Repara nela se está perto do olhar ou se quica ao lado.
		if gap < 4.0 or bot.look_dir.angle_to(node.global_position - bot.eye_position()) < 1.4:
			return node
	return null


func comrade_fell(at: Vector3) -> void:
	bot.squad.someone_fell(at)


func path_failed(goal: Vector3) -> void:
	acts.path_failed(goal)
	if action in ["flank", "cover", "push", "investigate", "inspect"]:
		avoid(action, 6.0)
