class_name BotSquad
extends RefCounted
## Esquadrão: um por time. Passa avisos com atraso de fala, reparte papéis e limita quantos atiram no jogador.

const VOICE := 22.0            # alcance de um grito; além disso, rádio
const ROLE_TIME := 5.0

var hub: AiHub
var team := 0
var members: Array[Bot] = []
var focus: Node3D
var roles := {}                # id do bot -> "suppress", "flank", "assault", "hold"
var fallen: Array[Dictionary] = []     # aliados caídos ainda não revistados: {position, time}
var next_grenade := 0.0
var _mail: Array[Dictionary] = []
var _told := {}
var _next_roles := 0.0
var _shooters := {}            # id do bot -> fim da licença
var _last_side := 0.0


func _init(owner_hub: AiHub, for_team: int) -> void:
	hub = owner_hub
	team = for_team
	next_grenade = randf_range(8.0, 16.0)


func tick(now: float) -> void:
	if _mail and _mail[0].due <= now:
		_deliver(_mail.pop_front(), now)
	if now >= _next_roles:
		_next_roles = now + 1.2
		_assign()


func alive_members() -> Array[Bot]:
	return members.filter(func(b: Bot) -> bool: return b.alive)


## --- Avisos

func report(from: Bot, contact: BotSenses.Contact, urgency: float) -> void:
	if members.size() < 2:
		return
	var id := contact.target.get_instance_id()
	if hub.time - _told.get(id, -10.0) < 1.5:
		return
	_told[id] = hub.time
	# O tempo de falar e de entender.
	var delay: float = from.traits.team_delay * randf_range(0.75, 1.35) / urgency
	_mail.append({"due": hub.time + delay, "from": from, "target": contact.target,
		"position": contact.position, "velocity": contact.velocity, "sent": hub.time})
	_mail.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.due < b.due)


func _deliver(letter: Dictionary, now: float) -> void:
	# Quem morreu antes de terminar a frase não avisou ninguém.
	if not is_instance_valid(letter.from) or not letter.from.alive or not is_instance_valid(letter.target):
		return
	for bot in members:
		if bot == letter.from or not bot.alive:
			continue
		var distance: float = bot.global_position.distance_to(letter.from.global_position)
		if distance > 90.0:
			continue
		var age: float = now - letter.sent + (0.0 if distance < VOICE else 0.5)
		bot.senses.told(letter.target, letter.position, letter.velocity, age)
		bot.alarm_until = maxf(bot.alarm_until, now + 10.0)


func someone_fell(at: Vector3) -> void:
	for entry in fallen:
		if entry.position.distance_to(at) < 1.0:
			return
	fallen.append({"position": at, "time": hub.time})
	if fallen.size() > 4:
		fallen.pop_front()


## --- Papéis

func role_of(bot: Bot) -> String:
	return roles.get(bot.get_instance_id(), "assault")


func _assign() -> void:
	roles.clear()
	focus = null
	var votes := {}
	var fighters: Array[Bot] = []
	for bot in members:
		if bot.alive and bot.senses.threat:
			fighters.append(bot)
			var target := bot.senses.threat.target
			votes[target] = votes.get(target, 0) + (2 if bot.senses.threat.visible else 1)
	if fighters.is_empty():
		return
	for target: Node3D in votes:
		if focus == null or votes[target] > votes[focus]:
			focus = target
	if fighters.size() < 2:
		return
	var flankers := 1 if fighters.size() < 5 else 2
	flankers += hub.director.extra_flankers(focus)
	var at_focus := fighters.filter(func(b: Bot) -> bool: return b.senses.threat and b.senses.threat.target == focus)
	# Quem vê o alvo segura o fogo; quem não vê, e gosta de dar a volta, dá a volta.
	at_focus.sort_custom(func(a: Bot, b: Bot) -> bool: return _pin_score(a) > _pin_score(b))
	for i in at_focus.size():
		var bot: Bot = at_focus[i]
		var role := "assault"
		if i == 0:
			role = "suppress"
		elif i >= at_focus.size() - flankers and bot.traits.flank > 0.12:
			role = "flank"
		elif bot.traits.caution > 0.7:
			role = "hold"
		roles[bot.get_instance_id()] = role


func _pin_score(bot: Bot) -> float:
	var score := 1.0 if bot.senses.threat.visible else 0.0
	score += {"lmg": 0.8, "rifle": 0.3, "sniper": 0.4}.get(bot.weapon.kind, 0.0)
	score += bot.brain.role_inertia("suppress") - bot.brain.role_inertia("flank")
	return score - bot.traits.flank


## Lado (-1 ou 1) por onde dar a volta: alterna, e evita aquele em que o jogador já vem acertando.
func flank_side(bot: Bot, target: Node3D) -> float:
	var side := hub.director.safer_side(target, bot)
	if side == 0.0:
		side = -_last_side if _last_side != 0.0 else (1.0 if randf() < 0.5 else -1.0)
	_last_side = side
	return side


## --- Licença para atirar no jogador

func may_fire(bot: Bot, target: Node3D) -> bool:
	if target == null or not is_instance_valid(target) or target.get("is_bot") != false:
		return true
	var id := bot.get_instance_id()
	for key: int in _shooters.keys():
		if _shooters[key] < hub.time:
			_shooters.erase(key)
	if not _shooters.has(id) and _shooters.size() >= int(bot.traits.shooters) + hub.director.extra_shooters():
		# Quem está colado no jogador ou apanhando responde mesmo assim.
		if bot.global_position.distance_to(target.global_position) > 6.0 and hub.time - bot.hurt_at > 2.0:
			return false
	_shooters[id] = hub.time + 1.6
	return true


func burst_over(bot: Bot) -> void:
	# Passa a vez mais cedo quando há fila.
	if members.size() > 2 and randf() < 0.5:
		_shooters.erase(bot.get_instance_id())


func fire_done(bot: Bot) -> void:
	_shooters.erase(bot.get_instance_id())
	roles.erase(bot.get_instance_id())
