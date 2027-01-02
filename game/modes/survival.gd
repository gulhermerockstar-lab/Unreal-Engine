extends GameMode
## Ondas de inimigos, com uma vida só. A cada onda limpa chegam suprimentos.

const TOGETHER := 9            # inimigos vivos ao mesmo tempo

var wave := 0
var left := 0                  # que ainda vão nascer nesta onda
var alive := 0
var _next := 0.0
var _pause := 6.0


func _begin() -> void:
	put_player("spawn_ffa")
	join(Game.player)
	Events.objective_changed.emit("Prepare-se. A primeira onda está chegando.", null)


func _start_wave() -> void:
	wave += 1
	left = 4 + wave * 2 + difficulty
	_next = 0.0
	Sfx.ui("objective")
	Sfx.music("combat" if wave % 3 == 0 else "tension")
	Events.message.emit("Onda %d" % wave, 2.5)
	Events.objective_changed.emit("Derrube todos os inimigos da onda %d." % wave, null)


func _tick(delta: float) -> void:
	if left == 0 and alive == 0:
		_pause -= delta
		if _pause <= 0.0:
			_start_wave()
		return
	_next -= delta
	if left > 0 and alive < TOGETHER and _next <= 0.0:
		_next = maxf(0.6, 2.4 - wave * 0.12)
		left -= 1
		alive += 1
		var tough := mini(3, difficulty + wave / 5)
		var opts := {"hunt": true, "auto_free": true, "difficulty": tough}
		if wave >= 4 and left % 5 == 0:
			opts.model = "hostile_heavy"
			opts.personality = "suppressor"
		spawn("spawn_ffa", 1, opts)


func _died(victim: Node, _info: DamageInfo) -> void:
	if victim == Game.player:
		var best: int = Profile.data.stats.best_wave
		Profile.data.stats.best_wave = maxi(best, wave)
		end(wave >= 10, "Onda %d" % wave, "Você derrubou %d antes de cair.%s" % [kills, " Novo recorde." if wave > best else ""])
		return
	alive -= 1
	board.erase(victim)
	if left == 0 and alive == 0:
		gain(XP.wave + wave * 20)
		_pause = 12.0
		Game.player.resupply("medkit")
		Game.player.resupply("ammo")
		Events.message.emit("Onda %d limpa. Vida e munição repostas." % wave, 3.5)
		Events.objective_changed.emit("A próxima onda chega em instantes.", null)


func status() -> Dictionary:
	var info := super()
	info.left = "Onda %d" % wave if wave > 0 else ""
	info.middle = "%d restantes" % (left + alive) if left + alive > 0 else ("%d" % ceili(_pause))
	return info
