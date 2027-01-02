extends "res://tests/lib/caso.gd"
## Aperta todos os botões de todas as telas e confere que nenhum é enfeite.

var menu: Node


func run() -> void:
	Settings.reset()
	stage()
	Game.to_menu()
	await frames(3)
	menu = Game._root.get_child(0)
	check(menu != null and menu.has_method("show_home"), "o menu abre")
	for page: String in ["show_home", "show_play", "show_loadout", "show_settings", "show_career", "show_credits"]:
		menu.call(page)
		await frames(3)
		await _press_all(page)
	menu.show_settings()
	for tab in 5:
		menu._settings._show_tab(tab)
		await frames(2)
		await _press_all("configurações, aba %d" % tab, menu._settings._rows)
	_fits()
	Settings.reset()
	Controls.reset_bindings()
	await _touch()


## Telas que mudam de página ou saem do jogo ficam de fora; o resto é apertado de verdade.
func _press_all(label: String, where: Node = null) -> void:
	var root: Node = where if where else menu._page
	var count := 0
	var dead := 0
	for i in root.find_children("*", "Button", true, false).size():
		var list := root.find_children("*", "Button", true, false)
		if i >= list.size():
			break
		var node: Button = list[i]
		if node.pressed.get_connections().size() < 1:
			dead += 1
			print("    sem ação: ", node.text)
		if node.disabled or node.text in ["Voltar", "Jogar", "Equipamento", "Carreira", "Configurações", "Créditos", "Sair do jogo", "Começar"] or node.text.begins_with("1.") or "Editar" in node.text or "..." in node.text:
			continue
		if menu._settings and is_instance_valid(menu._settings) and menu._settings._tab == 3 and node.custom_minimum_size.x == 190.0:
			continue  # estes esperam uma tecla; a troca é testada em _touch e no teste de controles
		count += 1
		node.pressed.emit()
		await frames(1)
		if not is_instance_valid(root) or not root.is_inside_tree():
			break
	check(dead == 0, "%s: nenhum botão sem ação (%d apertados)" % [label, count])


func _fits() -> void:
	for page: String in ["show_home", "show_play", "show_loadout", "show_settings", "show_career", "show_credits"]:
		menu.call(page)
		var need: Vector2 = menu._body.get_combined_minimum_size()
		check(need.x <= 1600.0 and need.y <= 900.0, "%s cabe em 1600 por 900: %s" % [page, need])


func _touch() -> void:
	Settings.change("touch_controls", "on")
	await play({"mode": "deathmatch", "bots": 3})
	var layer: TouchLayer
	for node in Game._root.find_children("*", "Control", true, false):
		if node is TouchLayer:
			layer = node
	check(layer != null and layer.visible, "os botões de toque aparecem")
	var from: Vector3 = Game.player.global_position
	var home := layer.place("stick")
	_finger(0, home, true)
	_drag(0, home + Vector2(0, -90))
	await seconds(1.2)
	check(Game.player.global_position.distance_to(from) > 1.5, "o joystick anda: %.1f m" % Game.player.global_position.distance_to(from))
	var yaw: float = Game.player.yaw
	_finger(1, Vector2(900, 200), true)
	for i in 10:
		_drag(1, Vector2(900 + i * 20, 200), Vector2(20, 0))
		await frames(1)
	await frames(3)
	check(absf(wrapf(Game.player.yaw - yaw, -PI, PI)) > 0.05, "arrastar gira a câmera")
	_finger(1, Vector2(1100, 200), false)
	_finger(0, home, false)
	var slot: Dictionary = Game.player.view.slots[0]
	var before: int = slot.mag
	_finger(2, layer.place("fire"), true)
	await seconds(0.4)
	_finger(2, layer.place("fire"), false)
	check(slot.mag < before, "o botão de atirar atira: %d para %d" % [before, slot.mag])
	await frames(3)
	check(not Input.is_action_pressed("fire"), "soltar para de atirar")
	_finger(3, layer.place("pause"), true)
	_finger(3, layer.place("pause"), false)
	await frames(4)
	check(Game.state == Game.State.PAUSED, "o botão de pausa pausa")
	get_tree().paused = false


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _drag(index: int, at: Vector2, by := Vector2.ZERO) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = get_viewport().get_final_transform() * at
	event.relative = by
	event.screen_relative = by
	Input.parse_input_event(event)
	Input.flush_buffered_events()
