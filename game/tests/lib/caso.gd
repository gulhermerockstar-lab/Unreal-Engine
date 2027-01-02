extends Node
## Base dos testes que rodam dentro do jogo. Escreva run() e use check().
## Com --fixed-fps 60 o tempo é simulado: cada quadro vale 1/60 s, não importa quanto demore.

var failures := 0
var checks := 0
var messages: Array[String] = []
var results: Array[Dictionary] = []
var rows: Array = []
var objectives: Array[String] = []


func run() -> void:
	pass


func execute() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.message.connect(func(text: String, _s: float) -> void: messages.append(text))
	Events.match_ended.connect(func(result: Dictionary) -> void: results.append(result))
	Events.score_changed.connect(func(new_rows: Array) -> void: rows = new_rows)
	Events.objective_changed.connect(func(text: String, _at: Variant) -> void: objectives.append(text))
	await run()
	print("%d verificações, %d falhas" % [checks, failures])


func check(condition: bool, text: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
	print("  ok " if condition else "  FALHA ", text)
	return condition


func frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func seconds(amount: float) -> void:
	await frames(int(ceilf(amount * 60.0)))


## Espera a condição por um tempo simulado. Devolve se ela aconteceu.
func until(condition: Callable, limit: float) -> bool:
	for i in int(limit * 60.0):
		if condition.call():
			return true
		await get_tree().process_frame
	return condition.call()


## Uma raiz própria no lugar da cena principal.
func stage() -> Node:
	var root := Node.new()
	root.name = "Main"
	get_tree().root.add_child(root)
	Game.setup(root)
	return root


func play(config: Dictionary) -> bool:
	if Game._root == null or not is_instance_valid(Game._root):
		stage()
	results.clear()
	messages.clear()
	objectives.clear()
	rows.clear()
	Game.start(config)
	# Carregar leva tempo de relógio, e aqui os quadros simulados passam muito mais depressa.
	var deadline := Time.get_ticks_msec() + 60000
	while Game.state != Game.State.PLAYING and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	return check(Game.state == Game.State.PLAYING, "a partida começa: %s" % [config])


## Mata um combatente como se a bala tivesse vindo de outro.
func kill(victim: Node, by: Node, headshot := false) -> void:
	var info := DamageInfo.new()
	info.amount = 10000.0
	info.source = by
	info.position = victim.global_position
	info.headshot = headshot
	victim.take_damage(info)


func bots(team := -1) -> Array[Node]:
	var found: Array[Node] = []
	for node in get_tree().get_nodes_in_group("combatants"):
		if node.is_bot and node.alive and (team < 0 or node.team == team):
			found.append(node)
	return found
