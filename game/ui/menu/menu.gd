extends Control
## Menu principal sobre a siderúrgica ao vivo.

const ABOUT := {
	"campaign": "Cinco missões na siderúrgica, com rádio, alvos e um parceiro ao seu lado.",
	"survival": "Ondas cada vez mais duras. Uma vida só. Até onde você chega?",
	"deathmatch": "Cada um por si. O primeiro a fechar o placar vence.",
	"team_deathmatch": "Duas equipes disputam o complexo. Seus companheiros lutam de verdade.",
	"open_world": "O complexo inteiro aberto: patrulhas, suprimentos escondidos e postos a tomar.",
	"training": "Munição livre, alvos e um passo a passo dos controles.",
}
const LEVELS := ["Recruta", "Soldado", "Veterano", "Implacável"]
const PITCH := {"survival": [6, 6], "deathmatch": [3, 11], "team_deathmatch": [5, 15], "open_world": [6, 14]}

static var _last := {"mode": "team_deathmatch", "difficulty": 1, "bots": 9, "map": "industrial"}

var _page: Control
var _body: MarginContainer
var _camera: Camera3D
var _anchor := Transform3D.IDENTITY
var _clock := 0.0
var _home := true
var _shade: ColorRect
var _settings: SettingsPage


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Controls.capture(false)
	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.022, 0.025)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	var side := TextureRect.new()
	side.texture = GradientTexture2D.new()
	side.texture.gradient = Gradient.new()
	side.texture.gradient.set_color(0, Color(0.01, 0.012, 0.015, 0.90))
	side.texture.gradient.set_color(1, Color(0.01, 0.012, 0.015, 0.0))
	side.stretch_mode = TextureRect.STRETCH_SCALE
	side.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	side.anchor_right = 0.75
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	_body = MarginContainer.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var safe := UiKit.safe_margins(get_viewport())
	_body.add_theme_constant_override("margin_left", int(90 + safe.x))
	_body.add_theme_constant_override("margin_right", int(60 + safe.z))
	_body.add_theme_constant_override("margin_top", int(56 + safe.y))
	_body.add_theme_constant_override("margin_bottom", int(44 + safe.w))
	add_child(_body)
	show_home()
	Sfx.music("menu")
	Sfx.ambience("rain")
	_backdrop()


## O mapa de verdade ao fundo; se o aparelho for fraco, fica só a cor.
func _backdrop() -> void:
	if Graphics.profile_name() == "muito_baixo" or DisplayServer.get_name() == "headless":
		return
	var path: String = Game.MAPS.industrial.scene
	Game.warm_scripts()
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var scene := ResourceLoader.load_threaded_get(path) as PackedScene
	if scene == null or not is_inside_tree():
		return
	var map: GameMap = scene.instantiate()
	add_child(map)
	move_child(map, 0)
	_camera = Camera3D.new()
	_camera.fov = 62
	add_child(_camera)
	_anchor = map.points("camera_menu")[0].global_transform
	_camera.global_transform = _anchor
	_camera.make_current()
	await map.prepare()
	if not is_inside_tree():
		return
	create_tween().tween_property(_shade, "color:a", 0.0, 1.6)


func _process(delta: float) -> void:
	_clock += delta
	if _camera:
		_camera.global_transform = _anchor * Transform3D(Basis.from_euler(Vector3(sin(_clock * 0.13) * 0.012, sin(_clock * 0.09) * 0.05, 0)), Vector3(sin(_clock * 0.07) * 0.6, sin(_clock * 0.11) * 0.08, 0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _home and not (_settings and is_instance_valid(_settings) and _settings.listening()):
		get_viewport().set_input_as_handled()
		Sfx.ui("back")
		show_home()


func _open(title: String, content: Control) -> void:
	_home = title == ""
	if _page:
		_page.queue_free()
		_body.remove_child(_page)
	if title == "":
		_page = content
	else:
		var head := UiKit.box(false, 24, [UiKit.button("Voltar", func() -> void:
			Sfx.ui("back")
			show_home()), UiKit.text(title, 52, UiKit.INK, true)])
		_page = UiKit.box(true, 24, [head, content])
	_page.modulate.a = 0.0
	_page.position.x = -30
	_body.add_child(_page)
	create_tween().tween_property(_page, "modulate:a", 1.0, 0.22)


func show_home() -> void:
	var column := UiKit.box(true, 8)
	column.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_child(UiKit.text("Zona Cinza", 118, UiKit.INK, true))
	column.add_child(UiKit.prose("Uma siderúrgica abandonada, chuva e gente armada que pensa.", 560, 25))
	var gap := Control.new()
	gap.custom_minimum_size.y = 26
	column.add_child(gap)
	var play := UiKit.main_button("Jogar", show_play)
	play.custom_minimum_size = Vector2(420, 72)
	play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(play)
	for entry: Array in [["Equipamento", show_loadout], ["Carreira", show_career], ["Configurações", show_settings], ["Créditos", show_credits]]:
		var node := UiKit.button(entry[0], entry[1])
		node.custom_minimum_size.x = 420
		node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(node)
	if not OS.has_feature("web") and not OS.has_feature("ios"):
		var leave := UiKit.button("Sair do jogo", func() -> void:
			Profile.save()
			get_tree().quit())
		leave.custom_minimum_size.x = 420
		leave.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		column.add_child(leave)
	var level := Profile.level()
	var low := Profile.xp_for_level(level)
	var high := Profile.xp_for_level(level + 1)
	var line := UiKit.box(false, 14, [UiKit.text("Nível %d" % level, 24, UiKit.INK, true), UiKit.bar(float(int(Profile.data.xp) - low) / (high - low), 200, 6), UiKit.text("%d de %d XP" % [int(Profile.data.xp) - low, high - low], 20, UiKit.DIM)])
	column.add_child(line)
	_open("", column)
	play.grab_focus.call_deferred()


func show_play() -> void:
	var row := UiKit.box(false, 30)
	var modes := UiKit.box(true, 6)
	modes.custom_minimum_size.x = 430
	var detail := UiKit.box(true, 16)
	detail.custom_minimum_size.x = 620
	for id: String in Game.MODES:
		var node := UiKit.button(Game.MODES[id].name, func() -> void: pass, true)
		node.name = id
		node.pressed.connect(func() -> void:
			_last.mode = id
			_fill_mode(detail, modes))
		modes.add_child(node)
	row.add_child(modes)
	row.add_child(UiKit.panel(detail))
	_open("Escolha o modo", row)
	_fill_mode(detail, modes)
	(modes.get_node(_last.mode as String) as Control).grab_focus.call_deferred()


func _fill_mode(detail: VBoxContainer, modes: VBoxContainer) -> void:
	for node: Button in modes.get_children():
		node.add_theme_color_override("font_color", UiKit.MARK if node.name == _last.mode else UiKit.INK)
		node.add_theme_color_override("font_focus_color", UiKit.MARK if node.name == _last.mode else UiKit.INK)
	UiKit.clear(detail)
	var id: String = _last.mode
	detail.add_child(UiKit.text(Game.MODES[id].name, 42, UiKit.INK, true))
	detail.add_child(UiKit.prose(ABOUT[id], 600, 24))
	if id == "campaign":
		_missions(detail)
		return
	detail.add_child(UiKit.text("Mapa: " + Game.MAPS[_last.map].name, 24))
	detail.add_child(UiKit.prose(Game.MAPS[_last.map].desc, 600, 21))
	if id != "training":
		detail.add_child(_picker("Dificuldade", "difficulty", 0, 3, func(v: int) -> String: return LEVELS[v]))
	if PITCH.has(id) and PITCH[id][0] != PITCH[id][1]:
		_last.bots = clampi(_last.bots, PITCH[id][0], PITCH[id][1])
		detail.add_child(_picker("Bots", "bots", PITCH[id][0], PITCH[id][1], func(v: int) -> String: return str(v)))
	detail.add_child(UiKit.main_button("Começar", func() -> void:
		Sfx.ui("start")
		Game.start(_last.duplicate())))


func _picker(label: String, key: String, low: int, high: int, name_of: Callable) -> Control:
	var words := UiKit.text(label, 24)
	words.custom_minimum_size.x = 200
	var value := UiKit.text(name_of.call(_last[key]), 26, UiKit.INK, true)
	value.custom_minimum_size.x = 190
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var step := func(by: int) -> void:
		_last[key] = clampi(_last[key] + by, low, high)
		value.text = name_of.call(_last[key])
	var less := UiKit.button("<", step.bind(-1))
	var more := UiKit.button(">", step.bind(1))
	for side: Button in [less, more]:
		side.custom_minimum_size = Vector2(56, 52)
		side.alignment = HORIZONTAL_ALIGNMENT_CENTER
	return UiKit.box(false, 8, [words, less, value, more])


func _missions(detail: VBoxContainer) -> void:
	detail.add_child(_picker("Dificuldade", "difficulty", 0, 3, func(v: int) -> String: return LEVELS[v]))
	var done: Array = Profile.data.campaign.done
	var list := Missions.all()
	for i in list.size():
		var mission: Dictionary = list[i]
		var open: bool = i == 0 or list[i - 1].id in done
		var node := UiKit.button("%d. %s%s" % [i + 1, mission.name, "   cumprida" if mission.id in done else ("" if open else "   bloqueada")], func() -> void:
			Sfx.ui("start")
			Game.start({"map": "industrial", "mode": "campaign", "mission": mission.id, "difficulty": _last.difficulty}))
		node.disabled = not open
		detail.add_child(node)


func show_loadout() -> void:
	_open("Equipamento", LoadoutPage.new())


func show_settings() -> void:
	_settings = SettingsPage.new()
	_settings.edit_layout.connect(func() -> void:
		var editor := TouchEditor.new()
		add_child(editor)
		editor.closed.connect(show_settings))
	_open("Configurações", UiKit.panel(_settings))


func show_career() -> void:
	var s: Dictionary = Profile.data.stats
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 70)
	grid.add_theme_constant_override("v_separation", 30)
	var shots := maxf(1.0, s.shots)
	for row: Array in [["Eliminações", "%d" % s.kills], ["Mortes", "%d" % s.deaths], ["Eliminações por morte", "%.2f" % (s.kills / maxf(1.0, s.deaths))], ["Tiros na cabeça", "%d" % s.headshots],
			["Precisão", "%d%%" % roundi(100.0 * s.hits / shots)], ["Partidas", "%d" % s.matches], ["Vitórias", "%d" % s.wins], ["Melhor onda", "%d" % s.best_wave], ["Tempo em campo", "%d min" % roundi(s.seconds / 60.0)]]:
		grid.add_child(UiKit.box(true, 0, [UiKit.text(row[1], 50, UiKit.INK, true), UiKit.text(row[0], 21, UiKit.DIM)]))
	var next := UiKit.prose(_next_unlock(), 900, 23)
	_open("Carreira", UiKit.panel(UiKit.box(true, 34, [UiKit.text("Nível %d, %d XP" % [Profile.level(), int(Profile.data.xp)], 30, UiKit.MARK, true), grid, next])))
	UiKit.focus_first(_page)


func _next_unlock() -> String:
	for id in WeaponCatalog.ORDER:
		var data := WeaponCatalog.get_weapon(id)
		if data.unlock_level > Profile.level():
			return "Próxima arma: %s, no nível %d." % [data.display_name, data.unlock_level]
	return "Todas as armas estão liberadas."


func show_credits() -> void:
	_open("Créditos", UiKit.panel(UiKit.scroll(UiKit.prose(FileAccess.get_file_as_string("res://ui/menu/creditos.txt"), 960, 22, UiKit.INK), Vector2(1000, 560))))
	UiKit.focus_first(_page)
