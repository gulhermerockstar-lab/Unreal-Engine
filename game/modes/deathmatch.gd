extends GameMode
## Cada um por si: 25 eliminações ou dez minutos.

const GOAL := 25


func _begin() -> void:
	limit = 600.0
	put_player("spawn_ffa")
	join(Game.player)
	for i in int(config.get("bots", 7)):
		spawn("spawn_ffa", i + 1, {"hunt": true})
	Events.objective_changed.emit("Seja o primeiro a chegar a %d eliminações." % GOAL, null)


func _died(victim: Node, info: DamageInfo) -> void:
	come_back(victim, 3.0 if victim == Game.player else randf_range(2.5, 5.0))
	var killer: Node = info.source if is_instance_valid(info.source) else null
	if killer and board.has(killer) and board[killer].kills >= GOAL:
		end(killer == Game.player, "", "%s fechou o placar com %d eliminações." % [killer.display_name, GOAL])


func _time_over() -> void:
	var first: Dictionary = rows()[0]
	end(first.you, "", "Tempo esgotado. %s ficou na frente." % first.name)


func status() -> Dictionary:
	var info := super()
	var best := 0
	for who: Variant in board:
		if is_instance_valid(who) and who != Game.player:
			best = maxi(best, board[who].kills)
	info.left = kills
	info.right = best
	return info
