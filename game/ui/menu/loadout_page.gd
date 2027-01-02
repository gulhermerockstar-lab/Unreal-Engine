class_name LoadoutPage
extends HBoxContainer
## Equipamento: escolhe armas, acessórios, camuflagem e farda, com a arma girando à vista.

var _slot := "primary"
var _list: VBoxContainer
var _detail: VBoxContainer
var _stage: SubViewport
var _turn := Node3D.new()
var _spin := 0.6
var _auto := true


func _ready() -> void:
	add_theme_constant_override("separation", 26)
	_list = UiKit.box(true, 6)
	_list.custom_minimum_size.x = 330
	add_child(_list)
	var middle := UiKit.box(true, 12)
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.custom_minimum_size = Vector2(640, 330)
	holder.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_auto = false
			_spin += event.relative.x * 0.01)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_stage)
	_light_stage()
	middle.add_child(holder)
	_detail = UiKit.box(true, 10)
	middle.add_child(UiKit.scroll(_detail, Vector2(640, 290)))
	add_child(middle)
	_refresh()
	UiKit.focus_first(_list)


func _light_stage() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0, 0, 0, 0)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.55, 0.62, 0.7)
	world.environment.ambient_light_energy = 0.7
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	_stage.add_child(world)
	for lamp: Array in [[Vector3(-50, 40, 0), 2.6, Color(1.0, 0.94, 0.86)], [Vector3(-20, 200, 0), 1.9, Color(0.6, 0.75, 1.0)], [Vector3(35, -60, 0), 0.5, Color(1.0, 0.7, 0.45)]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_energy = lamp[1]
		light.light_color = lamp[2]
		_stage.add_child(light)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.02, 1.0)
	camera.fov = 42
	_stage.add_child(camera)
	_stage.add_child(_turn)


func _process(delta: float) -> void:
	if _auto:
		_spin += delta * 0.25
	_turn.rotation = Vector3(0.12, _spin + PI * 0.5, 0)


func _refresh() -> void:
	UiKit.clear(_list)
	var level := Profile.level()
	for group: Array in [["primary", "Arma principal", WeaponCatalog.PRIMARIES], ["secondary", "Arma secundária", WeaponCatalog.SECONDARIES]]:
		_list.add_child(UiKit.text(group[1], 22, UiKit.MARK, true))
		for id: String in group[2]:
			var data := WeaponCatalog.get_weapon(id)
			var locked := level < data.unlock_level
			var chosen: bool = Profile.data.loadout[group[0]] == id
			var label := data.display_name + ("   nível %d" % data.unlock_level if locked else "")
			var node := UiKit.button(label, _choose.bind(group[0], id))
			node.disabled = locked
			if chosen:
				node.add_theme_color_override("font_color", UiKit.MARK)
				node.add_theme_color_override("font_focus_color", UiKit.MARK)
			_list.add_child(node)
	_list.add_child(UiKit.text("Farda", 22, UiKit.MARK, true))
	var look: Dictionary = Profile.data.look
	_cycle("Luvas", "gloves", HandModels.GLOVES.map(func(g: Array) -> String: return g[0]), look)
	_cycle("Mangas", "sleeves", HandModels.SLEEVES.map(func(g: Array) -> String: return g[0]), look)
	_cycle("Camuflagem", "camo", WeaponMaterials.CAMOS.map(func(g: Dictionary) -> String: return g.name), look)
	_show_weapon()


func _cycle(label: String, key: String, names: Array, look: Dictionary) -> void:
	_list.add_child(UiKit.button("%s: %s" % [label, names[clampi(int(look[key]), 0, names.size() - 1)]], func() -> void:
		look[key] = (int(look[key]) + 1) % names.size()
		Profile.touch()
		var at := get_viewport().gui_get_focus_owner().get_index()
		_refresh()
		(_list.get_child(at) as Control).grab_focus.call_deferred()))


func _choose(slot: String, id: String) -> void:
	_slot = slot
	Profile.data.loadout[slot] = id
	Profile.touch()
	var at := get_viewport().gui_get_focus_owner().get_index()
	_refresh()
	(_list.get_child(at) as Control).grab_focus.call_deferred()


func _show_weapon() -> void:
	var id: String = Profile.data.loadout[_slot]
	var pieces := WeaponCatalog.equipped_attachments(id)
	var data := WeaponCatalog.with_attachments(id, pieces)
	UiKit.clear(_turn)
	var model := WeaponCatalog.make_model(id, pieces, int(Profile.data.look.camo))
	model.position = Vector3(0, -0.07, 0.24 if data.kind != "pistol" else 0.03)
	_turn.add_child(model)
	_turn.scale = Vector3.ONE * {"pistol": 2.3, "smg": 1.15, "sniper": 0.72}.get(data.kind, 0.92)
	UiKit.clear(_detail)
	_detail.add_child(UiKit.text(data.display_name, 34, UiKit.INK, true))
	var bars := GridContainer.new()
	bars.columns = 4
	bars.add_theme_constant_override("h_separation", 16)
	bars.add_theme_constant_override("v_separation", 6)
	for row: Array in [["Dano", data.damage * data.pellets / 130.0], ["Cadência", data.rpm / 950.0], ["Precisão", 1.0 - clampf(data.spread_ads / 2.6, 0, 0.95)], ["Alcance", sqrt(data.falloff_start / 300.0)], ["Controle", 1.0 - clampf(data.recoil.x / 4.6, 0, 0.95)], ["Agilidade", 1.0 - clampf((data.ads_time - 0.1) / 0.5, 0, 0.95)]]:
		bars.add_child(UiKit.text(row[0], 20, UiKit.DIM))
		bars.add_child(UiKit.bar(clampf(row[1], 0.04, 1.0), 170, 7, UiKit.INK))
	_detail.add_child(bars)
	var options := WeaponCatalog.attachments_for(id)
	for slot: String in WeaponCatalog.SLOTS:
		if not options.has(slot):
			continue
		var names: Array = [["", "Nenhuma"]] if not WeaponCatalog.FACTORY.get(id, {}).has(slot) else []
		for piece: Dictionary in options[slot]:
			names.append([piece.id, piece.name])
		var now: String = pieces.get(slot, "")
		var at := 0
		for i in names.size():
			if names[i][0] == now:
				at = i
		var node := UiKit.button("%s: %s" % [WeaponCatalog.SLOTS[slot], names[at][1]], _fit.bind(id, slot, names[(at + 1) % names.size()][0]))
		node.name = slot
		if now != "":
			node.tooltip_text = WeaponCatalog.ATTACHMENTS[now].desc
		_detail.add_child(node)


func _fit(id: String, slot: String, piece: String) -> void:
	var all: Dictionary = Profile.data.loadout.attachments
	if not all.has(id):
		all[id] = {}
	all[id][slot] = piece
	Profile.touch()
	_show_weapon()
	(_detail.get_node(slot) as Control).grab_focus.call_deferred()
