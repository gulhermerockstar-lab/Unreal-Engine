class_name BotSenses
extends RefCounted
## O que o bot sabe do inimigo. Ele nunca lê a posição real: só o que viu, ouviu ou lhe contaram.

class Contact:
	var target: Node3D
	var level := 0.0           # suspeita; 1 é certeza
	var visible := false
	var head := false
	var chest := false
	var position := Vector3.ZERO     # onde acha que os pés do inimigo estão
	var velocity := Vector3.ZERO
	var seen_at := -100.0      # última vez à vista
	var seen_since := -100.0   # desde quando está à vista sem interrupção
	var known_at := -100.0     # última notícia por qualquer meio
	var error := 0.0           # raio da incerteza, em metros
	var illum := 1.0
	var illum_at := -10.0

const HALF_FOCUS := 0.96       # ~55 graus
const HALF_EDGE := 1.66        # ~95 graus
const MEMORY := 14.0

var bot: Bot
var contacts := {}             # id -> Contact
var threat: Contact
## Ruído sem dono conhecido que merece ser investigado.
var curious_at := Vector3.INF
var curious_time := -100.0


func _init(owner_bot: Bot) -> void:
	bot = owner_bot


func clear() -> void:
	contacts.clear()
	threat = null
	curious_at = Vector3.INF
	curious_time = -100.0


func think(delta: float) -> void:
	var hub := bot.hub
	for other in hub.combatants:
		if not is_instance_valid(other) or other == bot or other.team == bot.team:
			continue
		if not other.alive:
			contacts.erase(other.get_instance_id())
			continue
		_look(other, delta, hub)
	_choose(hub.time)


func _look(other: Node3D, delta: float, hub: AiHub) -> void:
	var id := other.get_instance_id()
	var contact: Contact = contacts.get(id)
	var eye := bot.eye_position()
	var chest: Vector3 = other.aim_point()
	var offset := chest - eye
	var distance := offset.length()
	var sight := 150.0 if bot.traits.id == "marksman" else 110.0
	var angle := bot.look_dir.angle_to(offset)
	var in_cone := distance < sight and (angle < HALF_EDGE or distance < 1.4)
	if contact == null:
		if not in_cone:
			return
		contact = Contact.new()
		contact.target = other
	var seen := false
	if in_cone:
		if hub.can_ray(2):
			contact.chest = hub.clear_line(eye, chest)
			# A cabeça só decide quando o peito está coberto, ou para escolher onde mirar.
			contact.head = hub.clear_line(eye, other.eye_position()) if not contact.chest or contact.level >= 1.0 else true
			seen = contact.chest or contact.head
		else:
			seen = contact.visible
	if seen:
		contact.level = minf(1.3, contact.level + _notice(other, contact, distance, angle) * delta)
	if seen and contact.level >= 1.0:
		if not contact.visible:
			contact.visible = true
			if hub.time - contact.seen_at > 0.7:
				contact.seen_since = hub.time
			bot.squad.report(bot, contact, 1.0)
		contact.position = other.global_position
		contact.velocity = other.velocity
		contact.seen_at = hub.time
		contact.known_at = hub.time
		contact.error = 0.0
	else:
		contact.visible = false
		_forget(contact, delta, hub.time, seen)
	if contact.level > 0.02:
		contacts[id] = contact
		if seen and contact.level > 0.3 and contact.level < 1.0:
			# Viu um vulto: sabe mais ou menos onde.
			contact.position = other.global_position
			contact.error = 2.0
			contact.known_at = hub.time
	else:
		contacts.erase(id)


## Rapidez com que a suspeita cresce, por segundo.
func _notice(other: Node3D, contact: Contact, distance: float, angle: float) -> float:
	var hub := bot.hub
	if hub.time - contact.illum_at > 0.8:
		contact.illum_at = hub.time
		contact.illum = hub.light.at(other.aim_point())
		var torch: Variant = other.get("flashlight_on")
		if torch is bool and torch:
			contact.illum = 1.3
	var rate := 5.0 * pow(clampf(1.1 - distance / 110.0, 0.06, 1.0), 1.6)
	if distance < 6.0:
		rate *= 1.8
	rate *= 1.0 if angle < 0.35 else (0.65 if angle < HALF_FOCUS else 0.22)
	rate *= contact.illum
	rate *= 1.0 if contact.chest and contact.head else 0.55
	var speed: float = (other.velocity as Vector3).length()
	rate *= clampf(0.65 + speed * 0.14, 0.65, 1.5)
	# Agachado a silhueta é menor.
	if other.eye_position().y - other.global_position.y < 1.3:
		rate *= 0.65
	rate *= 1.9 if bot.alerted() else 0.75
	return rate * bot.traits.notice


func _forget(contact: Contact, delta: float, time: float, glimpsed: bool) -> void:
	var since := time - contact.seen_at
	if since < 1.2:
		# Por um instante a pessoa imagina o inimigo seguindo no mesmo rumo.
		contact.position += contact.velocity * delta * 0.8
	contact.error = minf(contact.error + delta * 0.8, 14.0)
	if glimpsed:
		return
	var memory: float = MEMORY * bot.traits.patience
	if time - contact.known_at > memory:
		contact.level = maxf(0.0, contact.level - delta * 0.35)
	elif contact.level >= 1.0:
		contact.level = 0.98
	elif contact.known_at < 0.0 or contact.level < 0.3:
		contact.level = maxf(0.0, contact.level - delta * 0.15)


func _choose(time: float) -> void:
	var best: Contact = null
	var best_score := 0.15
	for id: int in contacts:
		var contact: Contact = contacts[id]
		if not is_instance_valid(contact.target) or contact.level < 0.3:
			continue
		var distance := contact.position.distance_to(bot.global_position)
		var score := contact.level + 14.0 / (distance + 8.0)
		score += 1.2 if contact.visible else -0.06 * (time - contact.known_at)
		if contact.target == bot.last_attacker and time - bot.hurt_at < 4.0:
			score += 0.6
		if threat and threat.target == contact.target:
			score += 0.35
		if score > best_score:
			best_score = score
			best = contact
	threat = best


## Um som chega atenuado pela distância e pelas paredes, e diz só mais ou menos de onde veio.
func hear(at: Vector3, radius: float, source: Node, kind: String) -> void:
	var ear := bot.eye_position()
	var distance := ear.distance_to(at)
	var reach: float = radius * bot.traits.hearing
	if distance > reach:
		return
	var friend: bool = source != null and is_instance_valid(source) and source.get("team") == bot.team
	if friend and kind != "shot":
		return
	var hub := bot.hub
	if distance > 3.0 and not hub.clear_line(ear, at + Vector3.UP * 0.4):
		reach *= 0.5
		# Duas paredes ou um andar inteiro abafam ainda mais.
		if absf(at.y - bot.global_position.y) > 3.0:
			reach *= 0.6
		if distance > reach:
			return
	if friend:
		# Um companheiro atirando: algo acontece para aquele lado.
		if threat == null and hub.time - curious_time > 3.0:
			_wonder(at, 6.0)
		return
	var clarity := 1.0 - distance / reach
	var blur := distance * lerpf(0.28, 0.08, clarity)
	var guess := at + Vector3(randf_range(-blur, blur), 0.0, randf_range(-blur, blur))
	if source is Node3D and source.is_in_group("combatants") and kind != "explosion":
		var contact := contact_for(source)
		if contact.visible:
			return
		var weight: float = {"shot": 0.75, "step": 0.35, "reload": 0.4}.get(kind, 0.35)
		contact.level = clampf(contact.level + weight * (0.35 + clarity * 0.65), 0.0, 0.95)
		if contact.error > blur or hub.time - contact.seen_at > 2.0:
			contact.position = guess
			contact.velocity = Vector3.ZERO
			contact.error = blur
		contact.known_at = hub.time
		bot.noticed(kind, clarity)
	else:
		_wonder(guess, blur)


func _wonder(at: Vector3, _blur: float) -> void:
	curious_at = at
	curious_time = bot.hub.time
	bot.noticed("noise", 0.3)


func contact_for(target: Node3D) -> Contact:
	var id := target.get_instance_id()
	if not contacts.has(id):
		var contact := Contact.new()
		contact.target = target
		contact.position = target.global_position
		contact.error = 10.0
		contacts[id] = contact
	return contacts[id]


## Aviso de um companheiro: vale como notícia, não como visão.
func told(target: Node3D, at: Vector3, velocity: Vector3, age: float) -> void:
	if not is_instance_valid(target) or not target.alive:
		return
	var contact := contact_for(target)
	if contact.visible or bot.hub.time - contact.known_at < age:
		return
	contact.level = maxf(contact.level, 0.85)
	contact.position = at
	contact.velocity = velocity * 0.5
	contact.error = 1.5 + age * 1.5
	contact.known_at = bot.hub.time - age


## Levou ou quase levou um tiro: a direção denuncia o atirador.
func shot_at_from(shooter: Node3D, origin: Vector3) -> void:
	if not is_instance_valid(shooter) or not shooter.alive:
		return
	var contact := contact_for(shooter)
	if contact.visible:
		return
	var blur := origin.distance_to(bot.global_position) * 0.1
	contact.level = clampf(contact.level + 0.5, 0.6, 0.98)
	contact.position = shooter.global_position + Vector3(randf_range(-blur, blur), 0.0, randf_range(-blur, blur))
	contact.error = blur
	contact.known_at = bot.hub.time
