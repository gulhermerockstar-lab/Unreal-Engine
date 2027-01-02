class_name SettingsPage
extends VBoxContainer
## Configurações: usada no menu e na pausa. Cada linha muda na hora.

const TABS := ["Gráficos", "Som", "Controles", "Teclas", "Toque e HUD"]
const TIPS := {
	"quality": "Automático escolhe pelo aparelho.", "dynamic_resolution": "Baixa a resolução só quando os quadros caem.",
	"bodycam": "Imagem de câmera presa ao colete: lente larga, balanço e atraso.",
	"gyro": "Mira inclinando o celular ou o DualSense.",
}

signal edit_layout

var _tab := 0
var _tabs: BoxContainer
var _rows: VBoxContainer
var _tip: Label
var _waiting: Button
var _wait_action := ""
var _wait_slot := 0


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	_tabs = UiKit.box(false, 6)
	add_child(_tabs)
	_rows = UiKit.box(true, 4)
	add_child(UiKit.scroll(_rows, Vector2(1020, 520)))
	_tip = UiKit.text("", 20, UiKit.DIM)
	add_child(_tip)
	_show_tab(0)
	Controls.bindings_changed.connect(func() -> void:
		if _tab == 3:
			_show_tab(3))


func _show_tab(index: int) -> void:
	_tab = index
	_waiting = null
	UiKit.clear(_tabs)
	for i in TABS.size():
		var tab := UiKit.button(TABS[i], _show_tab.bind(i))
		tab.custom_minimum_size.y = 50
		if i == index:
			tab.add_theme_color_override("font_color", UiKit.MARK)
			tab.add_theme_color_override("font_focus_color", UiKit.MARK)
		_tabs.add_child(tab)
	UiKit.clear(_rows)
	_tip.text = ""
	match index:
		0: _graphics()
		1: _sound()
		2: _controls()
		3: _keys()
		4: _touch()
	(_tabs.get_child(index) as Control).grab_focus.call_deferred()


func _graphics() -> void:
	var names := {}
	for id: String in ["auto"] + Array(Quality.ORDER):
		names[id] = Quality.NAMES[id]
	_choice("quality", "Qualidade", names)
	_slider("render_scale", "Escala da imagem", 0.5, 1.5, 0.05, "%d%%", 100.0)
	_toggle("dynamic_resolution", "Resolução dinâmica")
	_choice("fps_cap", "Limite de quadros", {30: "30", 60: "60", 90: "90", 120: "120", 0: "Sem limite"})
	if not OS.has_feature("mobile"):
		_toggle("vsync", "Sincronia vertical")
		_toggle("fullscreen", "Tela cheia")
	_slider("fov", "Campo de visão", 60, 105, 1, "%d°")
	_slider("brightness", "Brilho", 0.6, 1.6, 0.05, "%d%%", 100.0)
	_toggle("bodycam", "Câmera corporal")
	_toggle("motion_blur", "Borrão de movimento")
	_toggle("dof", "Profundidade de campo")
	_toggle("film_grain", "Grão de filme")
	_slider("head_bob", "Balanço da câmera", 0, 1.5, 0.1, "%d%%", 100.0)


func _sound() -> void:
	for row: Array in [["vol_master", "Geral"], ["vol_sfx", "Efeitos e tiros"], ["vol_ambient", "Ambiente e chuva"], ["vol_music", "Música"], ["vol_ui", "Interface"]]:
		_slider(row[0], row[1], 0, 1, 0.05, "%d%%", 100.0)


func _controls() -> void:
	_slider("sens_mouse", "Sensibilidade do mouse", 0.1, 4, 0.05, "%.2f")
	_slider("sens_pad", "Sensibilidade do controle", 0.2, 3, 0.05, "%.2f")
	_slider("sens_touch", "Sensibilidade do toque", 0.2, 3, 0.05, "%.2f")
	_slider("sens_ads", "Multiplicador ao mirar", 0.2, 1.5, 0.05, "%.2f")
	_toggle("invert_y", "Inverter eixo vertical")
	_toggle("toggle_ads", "Mirar: alternar em vez de segurar")
	_toggle("toggle_crouch", "Agachar: alternar em vez de segurar")
	_toggle("aim_assist", "Ajuda de mira (toque e controle)")
	_toggle("vibration", "Vibração")
	_toggle("gyro", "Mira por giroscópio")
	_slider("sens_gyro", "Sensibilidade do giroscópio", 0.2, 4, 0.1, "%.1f")


func _touch() -> void:
	_choice("touch_controls", "Botões na tela", {"auto": "Automático", "on": "Sempre", "off": "Nunca"})
	_slider("hud_scale", "Tamanho do HUD", 0.7, 1.4, 0.05, "%d%%", 100.0)
	_slider("hud_opacity", "Opacidade do HUD", 0.3, 1, 0.05, "%d%%", 100.0)
	_toggle("crosshair", "Retículo no centro")
	_rows.add_child(UiKit.button("Editar posição dos botões de toque", func() -> void: edit_layout.emit()))
	_rows.add_child(UiKit.button("Restaurar posições de fábrica", func() -> void:
		Settings.change("touch_layout", {})
		_tip.text = "Os botões voltaram ao lugar original."))


func _keys() -> void:
	var group := ""
	for entry in InputDefaults.ACTIONS:
		if entry[2] != group:
			group = entry[2]
			_rows.add_child(UiKit.text(group, 22, UiKit.MARK, true))
		var codes := Controls.codes(entry[0])
		var line := UiKit.box(false, 8)
		var label := UiKit.text(entry[1], 22)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(label)
		for slot in 3:
			var key := UiKit.button(InputDefaults.label(codes[slot], Controls.device == Controls.Device.DUALSENSE), func() -> void: pass)
			key.custom_minimum_size = Vector2(190, 46)
			key.alignment = HORIZONTAL_ALIGNMENT_CENTER
			key.add_theme_font_size_override("font_size", 22)
			key.pressed.connect(_listen.bind(key, entry[0], slot))
			line.add_child(key)
		_rows.add_child(line)
	_rows.add_child(UiKit.button("Restaurar teclas de fábrica", Controls.reset_bindings))
	_tip.text = "Escolha um campo e aperte a nova tecla. Esc cancela, Backspace limpa."


func _listen(key: Button, action: String, slot: int) -> void:
	key.text = "..."
	_wait_action = action
	_wait_slot = slot
	# Espera soltar o botão que abriu o campo.
	await get_tree().create_timer(0.2, true).timeout
	_waiting = key


func _input(event: InputEvent) -> void:
	if _waiting == null or not is_visible_in_tree():
		return
	var code := InputDefaults.to_code(event)
	if code == "":
		return
	get_viewport().set_input_as_handled()
	_waiting = null
	if code == "key:%d" % KEY_ESCAPE:
		_show_tab(3)
		return
	if code == "key:%d" % KEY_BACKSPACE:
		code = ""
	elif InputDefaults.is_pad(code) != (_wait_slot == 2):
		_tip.text = "A terceira coluna é do controle; as duas primeiras, do teclado e mouse."
		Sfx.ui("error")
		_show_tab(3)
		return
	Controls.rebind(_wait_action, _wait_slot, code)
	_show_tab(3)


func listening() -> bool:
	return _waiting != null


# --- Linhas ---

func _line(label: String, control: Control, key: String) -> void:
	var line := UiKit.box(false, 20)
	line.custom_minimum_size.y = 54
	var words := UiKit.text(label, 23)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(control)
	_rows.add_child(line)
	if TIPS.has(key):
		for node: Control in [control] + control.find_children("*", "Control", true, false):
			node.focus_entered.connect(func() -> void: _tip.text = TIPS[key])


func _toggle(key: String, label: String) -> void:
	var node := UiKit.button("", func() -> void: pass)
	node.custom_minimum_size = Vector2(300, 48)
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var paint := func() -> void:
		node.text = "Ligado" if Settings.value(key) else "Desligado"
		node.add_theme_color_override("font_color", UiKit.INK if Settings.value(key) else UiKit.DIM)
	paint.call()
	node.pressed.connect(func() -> void:
		Settings.change(key, not Settings.value(key))
		paint.call())
	_line(label, node, key)


func _choice(key: String, label: String, options: Dictionary) -> void:
	var ids: Array = options.keys()
	var middle := UiKit.text("", 24, UiKit.INK, true, 600)
	middle.custom_minimum_size.x = 188
	middle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var paint := func() -> void: middle.text = options.get(Settings.value(key), str(Settings.value(key)))
	var step := func(by: int) -> void:
		var at := ids.find(Settings.value(key))
		Settings.change(key, ids[posmod(at + by, ids.size())])
		paint.call()
	paint.call()
	var less := UiKit.button("<", step.bind(-1))
	var more := UiKit.button(">", step.bind(1))
	for side: Button in [less, more]:
		side.custom_minimum_size = Vector2(50, 48)
		side.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line(label, UiKit.box(false, 6, [less, middle, more]), key)


func _slider(key: String, label: String, low: float, high: float, step: float, shape: String, scale := 1.0) -> void:
	var node := HSlider.new()
	node.min_value = low
	node.max_value = high
	node.step = step
	node.value = Settings.value(key)
	node.custom_minimum_size = Vector2(300, 34)
	node.focus_mode = Control.FOCUS_ALL
	var number := UiKit.text("", 22, UiKit.DIM)
	number.custom_minimum_size.x = 76
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var paint := func() -> void:
		var shown: float = node.value * scale
		number.text = shape % (roundi(shown) if "%d" in shape else shown)
	paint.call()
	node.focus_entered.connect(func() -> void: number.add_theme_color_override("font_color", UiKit.MARK))
	node.focus_exited.connect(func() -> void: number.add_theme_color_override("font_color", UiKit.DIM))
	node.value_changed.connect(func(value: float) -> void:
		Settings.change(key, int(value) if typeof(Settings.value(key)) == TYPE_INT else value)
		paint.call()
		if key in ["vol_ui", "vol_master"]:
			Sfx.ui("focus"))
	_line(label, UiKit.box(false, 14, [node, number]), key)
