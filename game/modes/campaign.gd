extends "res://modes/open_world.gd"
## Campanha: segue o roteiro de Missions, passo a passo, com retomada no último passo ao morrer.

const ENOUGH := 3.5            # metros para contar como chegada

var mission := {}
var step := -1
var _at := Vector3.ZERO
var _time := 0.0
var _foes: Array = []
var _wave := 0.0
var _say: Array = []
var _say_wait := 2.0
var _deaths_here := 0
var _terminal: Terminal


func _begin() -> void:
	mission = Missions.find(config.get("mission", "chegada"))
	put_player(mission.start)
	join(Game.player)
	if mission.friend:
		_friend = spawn_at(_beside(), 0, {"follow": Game.player, "name": "Íris", "model": "friendly_operator", "personality": "veteran"})
	_say = mission.intro.duplicate()
	_advance()


func _spot(group: String) -> Vector3:
	if group == "tunnel":
		return Vector3(24, -4.4, 18.5)
	if group == "spawn_guarita":
		return Vector3(-62, 0.05, 2)
	var list: Array = Game.world.points(group)
	return list[rng.randi() % list.size()].global_position if list else Vector3.ZERO


func _advance() -> void:
	step += 1
	_deaths_here = 0
	if step > 0:
		gain(XP.step * 2)
		Profile.touch()
	if step >= mission.steps.size():
		_finish()
		return
	var now: Dictionary = mission.steps[step]
	_at = _spot(now.at)
	_time = now.get("seconds", 0.0)
	_wave = 2.0
	if now.has("say"):
		_say.append(now.say)
	for group: Array in now.get("enemies", []):
		for i in int(group[1]) + (1 if difficulty >= 2 and int(group[1]) > 2 else 0):
			_foes.append(spawn_at(near(_spot(group[0]), 2.0, 8.0), 1, {"auto_free": true}))
	Events.objective_changed.emit(now.text, _at + Vector3.UP * 0.2)
	if now.kind == "use":
		_arm(now.prompt)
	if now.kind in ["hold", "clear"]:
		Sfx.music("combat")
	else:
		Sfx.music("tension")


func _arm(prompt: String) -> void:
	_terminal = null
	for node: Terminal in get_tree().get_nodes_in_group("terminals"):
		if node.global_position.distance_to(_at) < 4.0:
			_terminal = node
	if _terminal == null:
		_terminal = Terminal.new()
		_terminal.position = _at + Vector3.UP * 0.05
		Game.world.add_child(_terminal)
	_terminal.armed = prompt
	_terminal.used.connect(func(_who: Node) -> void: _advance(), CONNECT_ONE_SHOT)


func _tick(delta: float) -> void:
	_say_wait -= delta
	if not _say.is_empty() and _say_wait <= 0.0:
		var words: String = _say.pop_front()
		_say_wait = 2.2 + words.length() * 0.055
		Events.message.emit(words, _say_wait)
	if step >= mission.steps.size():
		return
	var now: Dictionary = mission.steps[step]
	_foes = _foes.filter(func(f: Variant) -> bool: return is_instance_valid(f) and f.alive)
	var gap: float = Game.player.global_position.distance_to(_at)
	match now.kind:
		"reach":
			if Game.player.alive and gap < ENOUGH:
				_advance()
		"clear":
			if _foes.is_empty():
				_advance()
		"hold":
			# O relógio só anda com o jogador por perto.
			if gap < 20.0 and Game.player.alive:
				_time -= delta
			_wave -= delta
			if _wave <= 0.0 and _foes.size() < 5 + difficulty and _time > 8.0:
				_wave = 7.0
				for i in 2:
					var opts := {"hunt": true, "auto_free": true}
					if now.get("heavy", false) and i == 0 and rng.randf() < 0.4:
						opts.model = "hostile_heavy"
						opts.personality = "suppressor"
					_foes.append(spawn_at(near(_spot(now.waves[i % now.waves.size()]), 1.0, 6.0), 1, opts))
			if _time <= 0.0:
				_advance()
		"blast":
			_time -= delta
			if _time <= 0.0:
				for i in 3:
					Ballistics.explode(Game.player, _at + Vector3(i * 2.0 - 2.0, 1.0, 0), 11.0, WeaponCatalog.get_weapon("frag"))
				_advance()


func _finish() -> void:
	var done: Array = Profile.data.campaign.done
	if mission.id not in done:
		done.append(mission.id)
	gain(XP.mission)
	Profile.touch()
	var more := {}
	var next := Missions.after(mission.id)
	if next != "":
		more = {"next": {"map": config.map, "mode": "campaign", "mission": next, "difficulty": difficulty}, "next_label": "Próxima missão"}
	end(true, "Missão cumprida", "%s: concluída em %s." % [mission.name, UiKit.clock(clock)], more)


func _died(victim: Node, _info: DamageInfo) -> void:
	if victim == Game.player:
		_deaths_here += 1
		if _deaths_here > 4 - difficulty:
			end(false, "Missão perdida", "Você caiu vezes demais em: %s" % mission.steps[mini(step, mission.steps.size() - 1)].text)
		else:
			come_back(victim, 4.0)
	elif victim == _friend:
		come_back(victim, 15.0)
	else:
		board.erase(victim)


func _place_for(who: Node) -> Transform3D:
	if who == _friend and Game.player.alive:
		return _beside()
	# Volta perto do objetivo, mas fora da vista de quem está lá.
	return Game.world.best_spawn("spawn_ffa", 0)


func status() -> Dictionary:
	var info := super()
	if step < mission.steps.size() and mission.steps[step].kind in ["hold", "blast"]:
		info.middle = UiKit.clock(_time)
	return info
