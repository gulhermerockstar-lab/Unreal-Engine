class_name TouchLayer
extends Control
## Joystick virtual, área de olhar e botões de toque, com posições salvas pelo jogador.

## id: [rótulo, x, y, raio]; x e y são frações da tela, medidas a partir do canto mais próximo.
const LAYOUT := {
	"fire": ["Atirar", 0.885, 0.66, 74.0], "fire_left": ["Atirar", 0.075, 0.42, 50.0], "aim": ["Mirar", 0.775, 0.80, 56.0], "reload": ["Recarga", 0.79, 0.61, 44.0],
	"jump": ["Pular", 0.955, 0.45, 48.0], "crouch": ["Agachar", 0.895, 0.90, 46.0], "grenade": ["Granada", 0.865, 0.36, 42.0], "melee": ["Faca", 0.955, 0.25, 40.0],
	"next_weapon": ["Arma", 0.70, 0.93, 42.0], "flashlight": ["Luz", 0.775, 0.38, 36.0], "interact": ["Usar", 0.62, 0.66, 52.0], "pause": ["Pausa", 0.965, 0.07, 34.0],
	"stick": ["", 0.15, 0.74, 104.0],
}
## Estes também giram a câmera enquanto apertados.
const LOOKS := ["fire", "aim"]

var editing := false
var prompt := ""
var _fingers := {}             # dedo -> {kind, id, from}
var _stick_at := Vector2.ZERO
var _stick := Vector2.ZERO
var _dpi := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dpi = maxf(0.5, DisplayServer.screen_get_dpi() / 160.0) if DisplayServer.get_name() != "headless" else 1.0
	Events.interact_prompt.connect(func(text: String) -> void:
		prompt = text
		queue_redraw())
	Controls.device_changed.connect(func(_d: int) -> void: _check())
	resized.connect(queue_redraw)
	_check()


func _check() -> void:
	var on := Controls.is_touch() or editing
	if visible and not on:
		release()
	visible = on


func place(id: String) -> Vector2:
	var saved: Variant = Settings.value("touch_layout").get(id)
	var spot: Array = [LAYOUT[id][1], LAYOUT[id][2]]
	if saved is Array and saved.size() == 3:
		spot = saved
	var safe := UiKit.safe_margins(get_viewport())
	return Vector2(clampf(spot[0] * size.x, safe.x + 30.0, size.x - safe.z - 30.0), spot[1] * size.y)


func radius(id: String) -> float:
	var saved: Variant = Settings.value("touch_layout").get(id)
	var factor: float = saved[2] if saved is Array and saved.size() == 3 else 1.0
	# Telefones pequenos: o alvo nunca fica menor que o dedo.
	return LAYOUT[id][3] * factor * float(Settings.value("hud_scale"))


func shown(id: String) -> bool:
	return editing or id != "interact" or prompt != ""


func at_point(point: Vector2) -> String:
	var best := ""
	var best_gap := INF
	for id: String in LAYOUT:
		if id == "stick" and not editing or not shown(id):
			continue
		var gap := point.distance_to(place(id)) - radius(id) * 1.12
		if gap < 0.0 and gap < best_gap:
			best_gap = gap
			best = id
	return best


func _input(event: InputEvent) -> void:
	if editing or not visible or get_tree().paused or Game.state != Game.State.PLAYING:
		return
	if event is InputEventScreenTouch:
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		if event.pressed:
			_press(event.index, at)
		else:
			_lift(event.index)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		var at: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var finger: Dictionary = _fingers[event.index]
		if finger.kind == "stick":
			_move_stick(at)
		elif finger.kind == "look" or finger.id in LOOKS:
			Controls.add_touch_look(event.screen_relative / _dpi)
		get_viewport().set_input_as_handled()


func _press(index: int, at: Vector2) -> void:
	var id := at_point(at)
	if id == "pause":
		_fingers[index] = {"kind": "button", "id": id}
		var key := InputEventAction.new()
		key.action = "pause"
		key.pressed = true
		Input.parse_input_event(key)
	elif id != "":
		_fingers[index] = {"kind": "button", "id": id}
		if id == "aim" and not Settings.value("toggle_ads"):
			# No toque, mirar sempre alterna: segurar tomaria o dedo do olhar.
			if Input.is_action_pressed("aim"):
				Input.action_release("aim")
			else:
				Input.action_press("aim")
		else:
			Input.action_press("fire" if id == "fire_left" else id)
		Controls.vibrate(0.1, 0.1, 0.012)
	elif at.x < size.x * 0.42 and not _fingers.values().any(func(f: Dictionary) -> bool: return f.kind == "stick"):
		_fingers[index] = {"kind": "stick", "id": "stick"}
		var home := place("stick")
		_stick_at = at if at.distance_to(home) < radius("stick") * 2.2 else home
		_move_stick(at)
	else:
		_fingers[index] = {"kind": "look", "id": ""}
	queue_redraw()


func _lift(index: int) -> void:
	if not _fingers.has(index):
		return
	var finger: Dictionary = _fingers[index]
	_fingers.erase(index)
	if finger.kind == "stick":
		_stick = Vector2.ZERO
		Controls.touch_move = Vector2.ZERO
	elif finger.kind == "button" and finger.id != "pause" and not (finger.id == "aim" and not Settings.value("toggle_ads")):
		var action: String = "fire" if finger.id == "fire_left" else finger.id
		if not _fingers.values().any(func(f: Dictionary) -> bool: return f.id in ["fire", "fire_left"] and action == "fire"):
			Input.action_release(action)
	queue_redraw()


func _move_stick(at: Vector2) -> void:
	var r := radius("stick")
	_stick = ((at - _stick_at) / r)
	# O joystick segue o dedo que sai do círculo.
	if _stick.length() > 1.0:
		_stick_at = at - _stick.normalized() * r
		_stick = _stick.normalized()
	Controls.touch_move = Vector2(_stick.x, -_stick.y) if _stick.length() > 0.12 else Vector2(0, 0.0001) * 0.0
	queue_redraw()


func release() -> void:
	_fingers.clear()
	_stick = Vector2.ZERO
	Controls.release_touch()
	queue_redraw()


func _draw() -> void:
	var alpha := float(Settings.value("hud_opacity"))
	var face := UiKit.font(600, true)
	for id: String in LAYOUT:
		if not shown(id):
			continue
		var at := place(id)
		var r := radius(id)
		if id == "stick":
			if _stick != Vector2.ZERO:
				at = _stick_at
			draw_circle(at, r, Color(0, 0, 0, 0.18 * alpha))
			draw_arc(at, r, 0, TAU, 56, Color(UiKit.INK, 0.35 * alpha), 2.0, true)
			draw_circle(at + _stick * r * 0.72, r * 0.42, Color(UiKit.INK, 0.34 * alpha))
			continue
		var held := _fingers.values().any(func(f: Dictionary) -> bool: return f.id == id) or id == "aim" and Input.is_action_pressed("aim")
		var main := id in ["fire", "fire_left", "interact"]
		draw_circle(at, r, Color(UiKit.MARK if held else Color.BLACK, (0.5 if held else 0.3) * alpha))
		draw_arc(at, r, 0, TAU, 48, Color(UiKit.MARK if main else UiKit.INK, (0.85 if main else 0.45) * alpha), 2.0, true)
		var words: String = LAYOUT[id][0]
		var tall := int(clampf(r * 0.46, 20, 30))
		var wide := face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
		draw_string(face, at + Vector2(-wide * 0.5, tall * 0.34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(UiKit.INK, 0.92 * alpha))
