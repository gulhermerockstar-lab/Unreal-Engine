class_name GameMode
extends Node
## Base dos modos: equipes, renascimento, placar, experiência e fim de partida.
## Game chama begin(config) com mapa e jogador já na árvore. O HUD lê status() e markers().

const XP := {"kill": 100, "head": 50, "win": 500, "wave": 150, "step": 60, "mission": 600}

var config := {}
var difficulty := 1
var clock := 0.0
var limit := 0.0                # segundos; 0 é sem tempo
var running := false
var xp := 0
var kills := 0
var deaths := 0
var heads := 0
## quem -> {name, team, kills, deaths, score}
var board := {}
var rng := RandomNumberGenerator.new()
var _returning := {}            # morto -> momento de voltar
var _streak := 0
var _streak_at := -10.0
var _rows_dirty := true


func begin(new_config: Dictionary) -> void:
	config = new_config
	difficulty = int(config.get("difficulty", 1))
	rng.randomize()
	running = true
	Events.combatant_died.connect(_on_died)
	_begin()
	Sfx.ambience("rain")
	Sfx.music("tension")


## Cada modo monta a partida aqui.
func _begin() -> void:
	pass


func _tick(_delta: float) -> void:
	pass


func _died(_victim: Node, _info: DamageInfo) -> void:
	pass


func _time_over() -> void:
	pass


func status() -> Dictionary:
	var info := {"middle": UiKit.clock(limit - clock) if limit > 0.0 else ""}
	if is_instance_valid(Game.player) and _returning.has(Game.player):
		info.wait = "De volta em %d" % maxi(1, ceili(_returning[Game.player] - clock))
	return info


## Nomes flutuantes dos aliados.
func markers() -> Array:
	var list: Array = []
	for other in get_tree().get_nodes_in_group("combatants"):
		if other != Game.player and other.alive and other.team == Game.player.team:
			list.append({"at": other.global_position + Vector3.UP * 2.05, "name": other.display_name})
	return list


func _physics_process(delta: float) -> void:
	if not running or Game.state != Game.State.PLAYING:
		return
	clock += delta
	Profile.data.stats.seconds += delta
	for who: Node in _returning.keys():
		if not is_instance_valid(who):
			_returning.erase(who)
		elif clock >= _returning[who]:
			_returning.erase(who)
			who.respawn(_place_for(who))
	if limit > 0.0 and clock >= limit:
		_time_over()
	if running:
		_tick(delta)
	if _rows_dirty:
		_rows_dirty = false
		Events.score_changed.emit(rows())


func _place_for(who: Node) -> Transform3D:
	return Game.world.best_spawn("spawn_ffa", who.team)


func put_player(group: String) -> void:
	Game.player.respawn(Game.world.best_spawn(group, Game.player.team))


func join(who: Node) -> void:
	board[who] = {"name": who.display_name, "team": who.team, "kills": 0, "deaths": 0, "score": 0, "who": who}
	_rows_dirty = true


func spawn(group: String, team: int, opts := {}) -> Node3D:
	return spawn_at(Game.world.best_spawn(group, team), team, opts)


func spawn_at(at: Transform3D, team: int, opts := {}) -> Node3D:
	# Dois nascendo no mesmo ponto se afastam um pouco.
	var bot := BotSpawner.spawn(Game.world, at, team, int(opts.get("difficulty", difficulty)), opts)
	join(bot)
	return bot


func come_back(who: Node, seconds: float) -> void:
	_returning[who] = clock + seconds


func rows() -> Array:
	var list: Array = []
	for who: Variant in board:
		if is_instance_valid(who):
			var row: Dictionary = board[who].duplicate()
			row.you = who == Game.player
			row.ally = who != Game.player and who.team == Game.player.team
			list.append(row)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score or a.score == b.score and a.deaths < b.deaths)
	return list


func _on_died(victim: Node, info: DamageInfo) -> void:
	if not running:
		return
	var killer: Node = info.source if is_instance_valid(info.source) else null
	if board.has(victim):
		board[victim].deaths += 1
	if killer and killer != victim and board.has(killer) and killer.team != victim.team:
		board[killer].kills += 1
		board[killer].score += 100 + (50 if info.headshot else 0)
	_rows_dirty = true
	if victim == Game.player:
		deaths += 1
		_streak = 0
	elif killer == Game.player and victim.team != killer.team:
		_my_kill(info)
	_died(victim, info)


func _my_kill(info: DamageInfo) -> void:
	kills += 1
	Profile.add_stat("kills")
	gain(XP.kill)
	if info.headshot:
		heads += 1
		Profile.add_stat("headshots")
		gain(XP.head)
	_streak = _streak + 1 if clock - _streak_at < 5.0 else 1
	_streak_at = clock
	if _streak >= 2:
		gain(50 * (_streak - 1))
		Events.message.emit(["Duas seguidas", "Três seguidas", "Quatro seguidas", "Ninguém segura"][mini(_streak - 2, 3)], 1.8)


func gain(amount: int) -> void:
	xp += amount
	Profile.add_xp(amount)


func end(won: bool, title := "", text := "", more := {}) -> void:
	if not running:
		return
	running = false
	Profile.add_stat("matches")
	if won:
		Profile.add_stat("wins")
		gain(XP.win)
	var result := {"won": won, "text": text, "numbers": [["eliminações", kills], ["mortes", deaths], ["na cabeça", heads], ["tempo", UiKit.clock(clock)], ["experiência", "+%d" % xp]]}
	if title != "":
		result.title = title
	result.merge(more, true)
	Events.score_changed.emit(rows())
	Game.finish(result)
