extends "res://tests/lib/caso.gd"
## Leva cada modo e cada missão até o fim e confere resultado, experiência e progresso salvo.
# limite: 110


func run() -> void:
	await play({"mode": "deathmatch", "bots": 4})
	for i in 25:
		kill(bots()[0], Game.player, i % 5 == 0)
		await seconds(1.3)
		if not results.is_empty():
			break
	check(results.size() == 1 and results[0].won, "mata-mata: 25 eliminações vencem")
	check(rows.size() == 5, "o placar lista todos: %d" % rows.size())
	check(Profile.data.stats.kills >= 25 and Profile.data.xp > 2500, "a carreira guarda: %d eliminações, %d XP" % [Profile.data.stats.kills, Profile.data.xp])
	await play({"mode": "team_deathmatch", "bots": 9})
	Game.mode.points[1] = 49
	Game.player.health = 1.0
	kill(Game.player, bots(1)[0])
	await seconds(0.2)
	check(results.size() == 1 and not results[0].won, "equipes: o inimigo chega a 50 e vence")
	await play({"mode": "survival", "difficulty": 0})
	await _clear_waves(3)
	check(Game.mode.wave >= 3, "sobrevivência: chega à onda %d" % Game.mode.wave)
	kill(Game.player, null)
	await seconds(0.2)
	check(results.size() == 1, "sobrevivência: cair encerra")
	check(Profile.data.stats.best_wave >= 3, "guarda a melhor onda")
	await play({"mode": "open_world", "bots": 6})
	for i in 20:
		for bot in bots(1):
			kill(bot, Game.player)
		await seconds(0.7)
		if not results.is_empty():
			break
	check(results.size() == 1 and results[0].won, "mundo aberto: tomar os postos vence")
	for mission in Missions.all():
		await _mission(mission)
	check(Profile.data.campaign.done.size() == Missions.all().size(), "a campanha inteira fica marcada")


func _clear_waves(count: int) -> void:
	for i in count * 60:
		if Game.mode.wave >= count and Game.mode.alive > 0:
			return
		for bot in bots(1):
			kill(bot, Game.player)
		if Game.mode.left == 0 and Game.mode.alive == 0:
			Game.mode._pause = minf(Game.mode._pause, 0.3)
		await seconds(0.5)


func _mission(mission: Dictionary) -> void:
	await play({"mode": "campaign", "mission": mission.id, "difficulty": 0})
	var mode: Node = Game.mode
	for i in 400:
		if not results.is_empty():
			break
		for bot in bots(1):
			kill(bot, Game.player)
		if mode.step < mission.steps.size():
			var now: Dictionary = mission.steps[mode.step]
			Game.player.health = 100.0
			Game.player.global_position = mode._at + Vector3(0.3, 0.1, 0.3)
			if now.kind == "use":
				await seconds(0.1)
				if is_instance_valid(mode._terminal) and mode._terminal.armed != "":
					mode._terminal.interact(Game.player)
			elif now.kind in ["hold", "blast"]:
				mode._time = minf(mode._time, 1.0)
		await seconds(0.25)
	check(results.size() == 1 and results[0].won, "missão %s: dá para concluir (parou no passo %d)" % [mission.id, mode.step])
