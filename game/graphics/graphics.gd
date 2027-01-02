extends Node
## Fachada dos gráficos: perfil em uso, ambientes, materiais, resolução dinâmica e pós-processamento.

signal profile_changed

var materials := MaterialLibrary.new()
var method := ""
var post: PostProcess
var _name := "medio"
var _stage: WeatherStage
var _factor := 1.0       # parte dinâmica da escala
var _average := 1.0 / 60.0
var _wait := 2.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	method = RenderingServer.get_current_rendering_method()
	post = PostProcess.new()
	add_child(post)
	Events.settings_changed.connect(_on_setting)
	_choose()
	_apply_window()


func profile() -> Dictionary:
	return Quality.PROFILES[_name]


func profile_name() -> String:
	return _name


func full() -> bool:
	return method == "forward_plus"


func material(id: String, moving := false) -> Material:
	return materials.get_material(id, moving)


func make_environment(preset: String) -> Node3D:
	_stage = WeatherStage.new()
	_stage.preset = preset
	return _stage


func stage() -> WeatherStage:
	return _stage if is_instance_valid(_stage) else null


func _on_setting(key: String) -> void:
	match key:
		"quality": _choose()
		"render_scale", "dynamic_resolution":
			_factor = 1.0
			_apply_scale()
		"fps_cap", "vsync", "fullscreen": _apply_window()
		"brightness", "dof":
			if stage():
				_stage.apply()
		"bodycam", "film_grain", "motion_blur": post.refresh()


func _choose() -> void:
	var wanted: String = Settings.value("quality")
	_name = wanted if Quality.PROFILES.has(wanted) else Quality.guess()
	_factor = 1.0
	var p := profile()
	materials.set_lite(p.lite)
	materials.set_shared(&"shade_indoor", 0.0 if p.gi and full() else 0.78)
	var view := get_viewport()
	view.msaa_3d = p.msaa if method != "gl_compatibility" else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if p.fxaa and method != "gl_compatibility" else Viewport.SCREEN_SPACE_AA_DISABLED
	view.use_taa = p.taa and full()
	view.mesh_lod_threshold = p.lod
	view.positional_shadow_atlas_size = mini(p.shadow, 4096)
	view.anisotropic_filtering_level = p.aniso
	RenderingServer.directional_shadow_atlas_set_size(p.shadow, p.soft < 4)
	RenderingServer.directional_soft_shadow_filter_set_quality(p.soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(p.soft)
	_apply_scale()
	if stage():
		_stage.apply()
	post.refresh()
	profile_changed.emit()


func _apply_scale() -> void:
	var view := get_viewport()
	var scale := clampf(float(profile().scale) * float(Settings.value("render_scale")) * _factor, 0.35, 1.5)
	# FSR só compensa quando há o que ampliar, e não existe na Web.
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.95 and full() else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale


func _apply_window() -> void:
	Engine.max_fps = int(Settings.value("fps_cap"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.value("vsync") else DisplayServer.VSYNC_DISABLED)
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile") or OS.has_feature("movie"):
		return
	var full_screen := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if full_screen != bool(Settings.value("fullscreen")):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED)


## Desce depressa quando falta tempo e sobe devagar quando sobra, com folga no meio para não oscilar.
func _process(delta: float) -> void:
	if not Settings.value("dynamic_resolution") or Game.state != Game.State.PLAYING or OS.has_feature("movie"):
		return
	_average = lerpf(_average, minf(delta, 0.1), 0.05)
	_wait -= delta
	if _wait > 0.0:
		return
	var cap := int(Settings.value("fps_cap"))
	var target := 1.0 / (float(cap) if cap > 0 else 60.0)
	if _average > target * 1.12 and _factor > 0.6:
		_factor = maxf(0.6, _factor - 0.08)
		_wait = 0.7
		_apply_scale()
	elif _average < target * 1.03 and _factor < 1.0:
		_factor = minf(1.0, _factor + 0.04)
		_wait = 3.0
		_apply_scale()
