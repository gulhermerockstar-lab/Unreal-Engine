extends CanvasLayer
## HUD da partida, com pausa e resultado.

var _root := Control.new()
var _play := Control.new()      # some na pausa e no resultado
var _overlay := HudOverlay.new()
var _touch: TouchLayer
var _health: ProgressBar
var _stamina: ProgressBar
var _health_text: Label
var _mag: Label
var _reserve: Label
var _gun: Label
var _grenades: Label
var _objective: Label
var _prompt: PanelContainer
var _prompt_text: Label
var _message: Label
var _message_left := 0.0
var _feed: VBoxContainer
var _status: Array[Label] = []
var _board: PanelContainer
var _rows: Array = []
var _menu: Control
var _settings: SettingsPage
var _fps: Label
var _respawn: Label
var _corners: Array = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.theme = UiKit.theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_play)
	_play.add_child(_overlay)
	_build()
	_touch = TouchLayer.new()
	_touch.process_mode = Node.PROCESS_MODE_ALWAYS
	_play.add_child(_touch)
	_connect()
	_restyle()
	Controls.capture(true)


func _corner(node: Control, preset: Control.LayoutPreset, gap: Vector2) -> void:
	_play.add_child(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corners.append([node, preset, gap])


func _build() -> void:
	# Vida e fôlego, embaixo à esquerda
	_health_text = UiKit.text("100", 46, UiKit.INK, true)
	_health = UiKit.bar(1.0, 230, 8, UiKit.INK)
	_stamina = UiKit.bar(1.0, 230, 4, UiKit.DIM)
	_corner(UiKit.box(true, 5, [_health_text, _health, _stamina]), Control.PRESET_BOTTOM_LEFT, Vector2(44, 36))
	# Munição, embaixo à direita
	_mag = UiKit.text("30", 66, UiKit.INK, true)
	_reserve = UiKit.text("120", 30, UiKit.DIM, true, 600)
	_reserve.size_flags_vertical = Control.SIZE_SHRINK_END
	_gun = UiKit.text("", 22, UiKit.DIM)
	_grenades = UiKit.text("", 22, UiKit.DIM)
	for label: Label in [_gun, _grenades]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var numbers := UiKit.box(false, 10, [_mag, _reserve])
	numbers.alignment = BoxContainer.ALIGNMENT_END
	_corner(UiKit.box(true, -4, [_gun, numbers, _grenades]), Control.PRESET_BOTTOM_RIGHT, Vector2(48, 30))
	# Radar e objetivo, em cima à esquerda
	var radar := HudRadar.new()
	_objective = UiKit.prose("", 330, 23, UiKit.INK)
	_objective.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_objective.add_theme_constant_override("outline_size", 5)
	var left := UiKit.box(true, 12, [radar, _objective])
	left.set_meta("overlay", _overlay)
	_corner(left, Control.PRESET_TOP_LEFT, Vector2(40, 34))
	# Placar e tempo no alto
	var line := UiKit.box(false, 22)
	for i in 3:
		var label := UiKit.text("", 40 if i != 1 else 30, [UiKit.ALLY, UiKit.INK, UiKit.BAD][i], true)
		_status.append(label)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		label.add_theme_constant_override("outline_size", 6)
		line.add_child(label)
	_corner(line, Control.PRESET_CENTER_TOP, Vector2(0, 26))
	# Quem derrubou quem
	_feed = UiKit.box(true, 4)
	_feed.custom_minimum_size.x = 430
	_corner(_feed, Control.PRESET_TOP_RIGHT, Vector2(96, 34))
	_prompt_text = UiKit.text("", 24)
	_prompt = UiKit.panel(_prompt_text, UiKit.PLATE, Vector2(18, 9))
	_prompt.visible = false
	_corner(_prompt, Control.PRESET_CENTER, Vector2(0, 120))
	_message = UiKit.text("", 30, UiKit.INK, true, 600)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	_message.add_theme_constant_override("outline_size", 7)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = 860
	_corner(_message, Control.PRESET_CENTER, Vector2(0, 230))
	_respawn = UiKit.text("", 34, UiKit.INK, true)
	_respawn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn.custom_minimum_size.x = 700
	_corner(_respawn, Control.PRESET_CENTER, Vector2(0, -60))
	_fps = UiKit.text("", 18, Color(UiKit.DIM, 0.7))
	_corner(_fps, Control.PRESET_CENTER_BOTTOM, Vector2(0, 14))
	_board = UiKit.panel(UiKit.box(true, 4), UiKit.SOLID)
	_board.visible = false
	_corner(_board, Control.PRESET_CENTER, Vector2.ZERO)


func _restyle() -> void:
	var scale_ := float(Settings.value("hud_scale"))
	var safe := UiKit.safe_margins(get_viewport())
	for entry: Array in _corners:
		var node: Control = entry[0]
		var gap: Vector2 = entry[2]
		var preset: int = entry[1]
		node.modulate.a = float(Settings.value("hud_opacity")) if node != _board else 1.0
		node.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
		var need := node.get_combined_minimum_size()
		match preset:
			Control.PRESET_BOTTOM_LEFT:
				node.grow_vertical = Control.GROW_DIRECTION_BEGIN
				node.position += Vector2(gap.x + safe.x, -gap.y - safe.w)
				node.pivot_offset = Vector2(0, need.y)
			Control.PRESET_BOTTOM_RIGHT:
				node.grow_vertical = Control.GROW_DIRECTION_BEGIN
				node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				node.position += Vector2(-gap.x - safe.z, -gap.y - safe.w)
				node.pivot_offset = need
			Control.PRESET_TOP_LEFT:
				node.position += gap + Vector2(safe.x, safe.y)
			Control.PRESET_TOP_RIGHT:
				node.grow_horizontal = Control.GROW_DIRECTION_BEGIN
				node.position += Vector2(-gap.x - safe.z, gap.y + safe.y)
				node.pivot_offset = Vector2(need.x, 0)
			_:
				node.grow_horizontal = Control.GROW_DIRECTION_BOTH
				if preset == Control.PRESET_CENTER:
					node.grow_vertical = Control.GROW_DIRECTION_BOTH
				elif preset == Control.PRESET_CENTER_BOTTOM:
					node.grow_vertical = Control.GROW_DIRECTION_BEGIN
					gap.y = -gap.y
				node.position += gap
		node.scale = Vector2.ONE * scale_
	# Com botões na tela, a munição sobe para não ficar embaixo deles.
	if Controls.is_touch():
		for entry: Array in _corners:
			if entry[1] == Control.PRESET_BOTTOM_RIGHT:
				(entry[0] as Control).position += Vector2(-_root.size.x * 0.36, 0)
			elif entry[1] == Control.PRESET_BOTTOM_LEFT:
				(entry[0] as Control).position += Vector2(_root.size.x * 0.25, 0)


func _connect() -> void:
	Events.player_vitals.connect(func(health: float, most: float, stamina: float) -> void:
		_health.value = health / most
		_stamina.value = stamina / 100.0
		_health_text.text = str(ceili(health))
		var tone := UiKit.BAD if health < most * 0.3 else UiKit.INK
		_health_text.add_theme_color_override("font_color", tone)
		_health.add_theme_stylebox_override("fill", UiKit.flat(tone, Vector2.ZERO)))
	Events.weapon_changed.connect(func(weapon: WeaponData) -> void: _gun.text = weapon.display_name)
	Events.ammo_changed.connect(func(mag: int, reserve: int) -> void:
		_mag.text = str(mag)
		_reserve.text = "livre" if reserve < 0 else str(reserve)
		var size_: int = Game.player.view.data().mag_size if is_instance_valid(Game.player) else 30
		_mag.add_theme_color_override("font_color", UiKit.BAD if mag <= size_ * 0.2 else UiKit.INK)
		if is_instance_valid(Game.player):
			_grenades.text = "%d %s" % [Game.player.view.grenades, "granada" if Game.player.view.grenades == 1 else "granadas"])
	Events.objective_changed.connect(func(text: String, _at: Variant) -> void:
		if text != _objective.text and text != "":
			Sfx.ui("objective")
		_objective.text = text)
	Events.interact_prompt.connect(func(text: String) -> void:
		_prompt.visible = text != "" and not Controls.is_touch()
		_prompt_text.text = "[%s]  %s" % [Controls.action_label("interact"), text])
	Events.message.connect(func(text: String, seconds: float) -> void:
		_message.text = text
		_message_left = seconds)
	Events.combatant_died.connect(_on_death)
	Events.score_changed.connect(func(rows: Array) -> void:
		_rows = rows
		if _board.visible:
			_fill_board())
	Events.match_ended.connect(_show_result)
	Events.settings_changed.connect(func(key: String) -> void:
		if key in ["hud_scale", "hud_opacity", "touch_controls"]:
			_restyle())
	Controls.device_changed.connect(func(_d: int) -> void: _restyle.call_deferred())
	Controls.capture_lost.connect(_pause)
	Profile.leveled_up.connect(func(level: int) -> void:
		Sfx.ui("level")
		Events.message.emit("Nível %d" % level, 3.0))
	get_viewport().size_changed.connect(func() -> void: _restyle.call_deferred())
	# Quem chegou antes do HUD já falou; pergunta de novo.
	if is_instance_valid(Game.player):
		(Game.player as Player)._last_vitals = Vector3.ZERO
		Events.weapon_changed.emit(Game.player.view.data())
		Game.player.view._tell_ammo()


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_message_left -= delta
	_message.modulate.a = clampf(_message_left * 2.0, 0.0, 1.0)
	_fps.text = "%d quadros/s" % Engine.get_frames_per_second() if OS.is_debug_build() else ""
	if Game.mode and Game.mode.has_method("status"):
		var now: Dictionary = Game.mode.status()
		_status[0].text = str(now.get("left", ""))
		_status[1].text = str(now.get("middle", ""))
		_status[2].text = str(now.get("right", ""))
		_respawn.text = str(now.get("wait", ""))
	if Game.state == Game.State.PLAYING:
		var wanted := Input.is_action_pressed("scoreboard") and not _rows.is_empty()
		if wanted and not _board.visible:
			_fill_board()
		_board.visible = wanted


func _unhandled_input(event: InputEvent) -> void:
	_maybe_pause(event)


func _maybe_pause(event: InputEvent) -> void:
	if not event.is_action_pressed("pause") or Game.state == Game.State.RESULT:
		return
	get_viewport().set_input_as_handled()
	if _menu:
		if _settings and is_instance_valid(_settings):
			if not _settings.listening():
				_open_pause()
		else:
			_resume()
	else:
		_pause()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_GO_BACK_REQUEST] and is_inside_tree() and not "--start" in OS.get_cmdline_user_args():
		_pause()


func _on_death(victim: Node, info: DamageInfo) -> void:
	var killer: String = info.source.display_name if is_instance_valid(info.source) and "display_name" in info.source else ""
	var mine: bool = info.source == Game.player or victim == Game.player
	var weapon: String = WeaponCatalog.SHEETS.get(info.weapon_id, {}).get("display_name", "")
	var words := "%s   %s   %s" % [killer, weapon + (" (cabeça)" if info.headshot else ""), victim.display_name] if killer != "" and info.source != victim else "%s caiu" % victim.display_name
	var label := UiKit.text(words, 20, UiKit.INK if mine else UiKit.DIM)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 4)
	_feed.add_child(label)
	if _feed.get_child_count() > 5:
		_feed.get_child(0).free()
	var fade := label.create_tween()
	fade.tween_interval(5.0)
	fade.tween_property(label, "modulate:a", 0.0, 0.8)
	fade.tween_callback(label.queue_free)


func _fill_board() -> void:
	var column := _board.get_child(0) as VBoxContainer
	UiKit.clear(column)
	column.add_child(_table())


func _table() -> Control:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 46)
	grid.add_theme_constant_override("v_separation", 6)
	for head: String in ["Nome", "Eliminações", "Mortes", "Pontos"]:
		grid.add_child(UiKit.text(head, 20, UiKit.DIM))
	for row: Dictionary in _rows.slice(0, 16):
		var tone: Color = UiKit.MARK if row.get("you", false) else (UiKit.ALLY if row.get("ally", false) else UiKit.INK)
		var who := UiKit.text(row.name, 23, tone)
		who.custom_minimum_size.x = 260
		grid.add_child(who)
		for key: String in ["kills", "deaths", "score"]:
			grid.add_child(UiKit.text(str(row.get(key, 0)), 23, tone))
	return grid


# --- Pausa e resultado ---

func _pause() -> void:
	if Game.state != Game.State.PLAYING:
		return
	Game.set_paused(true)
	_touch.release()
	Controls.capture(false)
	_play.visible = false
	_open_pause()


func _resume() -> void:
	_close()
	_play.visible = true
	Controls.capture(true)
	Game.set_paused(false)


func _close() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	_settings = null


func _sheet(title: String, tone := UiKit.INK) -> VBoxContainer:
	_close()
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_menu)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.012, 0.015, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 70)
	_menu.add_child(margin)
	var column := UiKit.box(true, 10)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.text(title, 84, tone, true))
	margin.add_child(column)
	return column


func _open_pause() -> void:
	var column := _sheet("Pausa")
	var first := UiKit.button("Continuar", _resume, true)
	column.add_child(first)
	column.add_child(UiKit.button("Configurações", _open_settings))
	column.add_child(UiKit.button("Recomeçar", func() -> void:
		Game.set_paused(false)
		Game.restart()))
	column.add_child(UiKit.button("Sair para o menu", func() -> void:
		Profile.save()
		Game.to_menu()))
	for node in column.get_children():
		node.custom_minimum_size.x = 440
	first.grab_focus.call_deferred()


func _open_settings() -> void:
	var column := _sheet("Configurações")
	_settings = SettingsPage.new()
	_settings.edit_layout.connect(func() -> void:
		var editor := TouchEditor.new()
		_root.add_child(editor))
	column.add_child(UiKit.panel(_settings))
	column.add_child(UiKit.button("Voltar", _open_pause))


func _show_result(result: Dictionary) -> void:
	_touch.release()
	Controls.capture(false)
	_play.visible = false
	Sfx.music("victory" if result.won else "defeat")
	var column := _sheet(result.get("title", "Vitória" if result.won else "Derrota"), UiKit.GOOD if result.won else UiKit.BAD)
	column.add_child(UiKit.prose(result.get("text", ""), 900, 26, UiKit.INK))
	var line := UiKit.box(false, 56)
	for pair: Array in result.get("numbers", []):
		line.add_child(UiKit.box(true, 0, [UiKit.text(str(pair[1]), 46, UiKit.INK, true), UiKit.text(pair[0], 20, UiKit.DIM)]))
	column.add_child(line)
	if _rows.size() > 1:
		column.add_child(UiKit.scroll(_table(), Vector2(760, 250)))
	var again := UiKit.main_button(result.get("next_label", "Jogar de novo"), func() -> void:
		if result.has("next"):
			Game.start(result.next)
		else:
			Game.restart())
	var leave := UiKit.button("Sair para o menu", Game.to_menu, true)
	column.add_child(UiKit.box(false, 14, [again, leave]))
	again.grab_focus.call_deferred()
