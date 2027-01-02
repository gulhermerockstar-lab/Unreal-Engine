class_name TouchEditor
extends Control
## Arrasta e redimensiona os botões de toque. Funciona com dedo ou mouse.

signal closed

var _layer: TouchLayer
var _picked := ""
var _draft := {}
var _before := {}
var _size: HSlider
var _name: Label


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_before = Settings.value("touch_layout").duplicate(true)
	_draft = _before.duplicate(true)
	var back := ColorRect.new()
	back.color = Color(0.03, 0.035, 0.04, 0.88)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_layer = TouchLayer.new()
	_layer.editing = true
	add_child(_layer)
	_layer.visible = true
	_name = UiKit.text("Arraste um botão para mudar de lugar", 26, UiKit.INK, true)
	_size = HSlider.new()
	_size.min_value = 0.6
	_size.max_value = 1.8
	_size.step = 0.05
	_size.custom_minimum_size = Vector2(300, 36)
	_size.value = 1.0
	_size.editable = false
	_size.value_changed.connect(func(value: float) -> void:
		if _picked != "":
			_store(_picked, _spot(_picked), value))
	var bar := UiKit.panel(UiKit.box(true, 14, [_name, UiKit.box(false, 14, [UiKit.text("Tamanho", 22), _size]), UiKit.box(false, 10, [
		UiKit.button("Salvar", func() -> void: _finish(true)), UiKit.button("Cancelar", func() -> void: _finish(false)),
		UiKit.button("Posições de fábrica", func() -> void:
			_draft = {}
			_push())])]), UiKit.SOLID)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 30)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH


func _spot(id: String) -> Vector2:
	var at := _layer.place(id)
	return Vector2(at.x / size.x, at.y / size.y)


func _factor(id: String) -> float:
	return _draft[id][2] if _draft.has(id) else 1.0


func _store(id: String, at: Vector2, factor: float) -> void:
	_draft[id] = [snappedf(clampf(at.x, 0.02, 0.98), 0.001), snappedf(clampf(at.y, 0.04, 0.96), 0.001), factor]
	_push()


func _push() -> void:
	Settings.change("touch_layout", _draft.duplicate(true))
	_layer.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_picked = _layer.at_point(event.position)
			_size.editable = _picked != ""
			if _picked != "":
				_name.text = TouchLayer.LAYOUT[_picked][0] if _picked != "stick" else "Joystick"
				_size.set_value_no_signal(_factor(_picked))
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _picked != "":
		_store(_picked, event.position / size, _factor(_picked))


func _finish(keep: bool) -> void:
	if not keep:
		Settings.change("touch_layout", _before)
	closed.emit()
	queue_free()
