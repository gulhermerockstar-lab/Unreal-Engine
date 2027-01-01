extends Node
## Preferências do jogador, salvas em user://settings.cfg.

const PATH := "user://settings.cfg"
const DEFAULTS := {
	# Gráficos. quality: muito_baixo, baixo, medio, alto, ultra, cinematografico, auto
	"quality": "auto", "render_scale": 1.0, "dynamic_resolution": true, "fps_cap": 60,
	"vsync": true, "fullscreen": false, "fov": 78.0, "motion_blur": true, "dof": true,
	"film_grain": true, "bodycam": false, "head_bob": 1.0, "brightness": 1.0,
	# Som, de 0 a 1
	"vol_master": 0.9, "vol_sfx": 1.0, "vol_music": 0.6, "vol_ambient": 0.8, "vol_ui": 0.8,
	# Controles
	"sens_mouse": 1.0, "sens_ads": 0.7, "sens_touch": 1.0, "sens_pad": 1.0, "sens_gyro": 1.0,
	"invert_y": false, "gyro": false, "vibration": true, "aim_assist": true, "toggle_ads": false,
	"toggle_crouch": true, "touch_controls": "auto", "touch_layout": {}, "bindings": {},
	"hud_scale": 1.0, "hud_opacity": 1.0, "crosshair": true,
}

var _values := {}
var _dirty := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_values = DEFAULTS.duplicate(true)
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		for key: String in DEFAULTS:
			var value: Variant = file.get_value("settings", key, DEFAULTS[key])
			if typeof(value) == typeof(DEFAULTS[key]):
				_values[key] = value


func value(key: String) -> Variant:
	assert(DEFAULTS.has(key), "configuração desconhecida: " + key)
	return _values[key]


func change(key: String, new_value: Variant) -> void:
	assert(DEFAULTS.has(key), "configuração desconhecida: " + key)
	if _values[key] == new_value and not (new_value is Dictionary):
		return
	_values[key] = new_value
	Events.settings_changed.emit(key)
	if not _dirty:
		_dirty = true
		get_tree().create_timer(0.5).timeout.connect(save)


func reset(keys: Array = DEFAULTS.keys()) -> void:
	for key: String in keys:
		var fresh: Variant = DEFAULTS[key]
		change(key, fresh.duplicate(true) if fresh is Dictionary else fresh)


func save() -> void:
	_dirty = false
	var file := ConfigFile.new()
	for key: String in _values:
		file.set_value("settings", key, _values[key])
	file.save(PATH)


func _notification(what: int) -> void:
	if _dirty and what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		save()
