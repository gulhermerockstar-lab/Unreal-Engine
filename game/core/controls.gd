extends Node
## Entrada do jogo: ações, aparelho em uso, olhar, giroscópio, vibração e captura do mouse.
## look_delta(): x positivo vira à direita, y positivo olha para baixo.

enum Device { KEYBOARD, TOUCH, XBOX, DUALSENSE }

signal device_changed(device: Device)
signal bindings_changed
## O navegador soltou o mouse (Esc ou troca de aba): o HUD abre a pausa.
signal capture_lost

const MOUSE_RADIANS := 0.0021      # por pixel, com sensibilidade 1
const TOUCH_RADIANS := 0.0062      # por ponto (dp)
const PAD_SPEED := Vector2(3.7, 2.3)  # radianos por segundo com a alavanca no fim
const PAD_CURVE := 1.9
const DEADZONE_LOOK := 0.11
const DEADZONE_MOVE := 0.16
const DEADZONE_TRIGGER := 0.35

var device := Device.KEYBOARD
var pad_id := 0
## Escrito pela camada de toque: direção do joystick virtual, de 0 a 1.
var touch_move := Vector2.ZERO
var wants_capture := false
## Escrito pelo HUD enquanto edita, pausa ou mostra o resultado: o olhar fica parado.
var look_blocked := false

var _pending := Vector2.ZERO
var _pad_ramp := 0.0
var _was_captured := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_actions()
	_extend_ui_actions()
	if DisplayServer.is_touchscreen_available() and OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		device = Device.TOUCH
	elif not Input.get_connected_joypads().is_empty() and OS.has_feature("mobile"):
		_use_pad(Input.get_connected_joypads()[0])
	# Os botões do Godot só ouvem o mouse: nos menus o toque vira mouse; na partida, não.
	Input.emulate_mouse_from_touch = true
	Input.use_accumulated_input = false
	Input.joy_connection_changed.connect(_on_pad_connection)
	Events.settings_changed.connect(_on_setting)
	for pad in Input.get_connected_joypads():
		_enable_motion(pad)


#region ações

func _build_actions() -> void:
	for row in InputDefaults.ACTIONS:
		var action: String = row[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var trigger := codes(action)[2].begins_with("axis:4") or codes(action)[2].begins_with("axis:5")
		InputMap.action_set_deadzone(action, DEADZONE_TRIGGER if trigger else DEADZONE_MOVE)
		InputMap.action_erase_events(action)
		for code in codes(action):
			var event := InputDefaults.to_event(code)
			if event:
				InputMap.action_add_event(action, event)


func _extend_ui_actions() -> void:
	for pair: Array in [["ui_accept", "pad:0"], ["ui_cancel", "pad:1"]]:
		InputMap.action_add_event(pair[0], InputDefaults.to_event(pair[1]))
	for pair: Array in [["ui_page_prev", "pad:9"], ["ui_page_next", "pad:10"]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		InputMap.action_add_event(pair[0], InputDefaults.to_event(pair[1]))


## As três vagas da ação: teclado 1, teclado 2, controle.
func codes(action: String) -> Array[String]:
	var row := InputDefaults.entry(action)
	var result: Array[String] = [row[3][0], row[3][1], row[4]]
	var saved: Variant = Settings.value("bindings").get(action)
	if saved is Array and saved.size() == 3:
		for i in 3:
			result[i] = str(saved[i])
	return result


## A ação que já usa esta entrada, ou "".
func conflict(action: String, code: String) -> String:
	if code == "":
		return ""
	for row in InputDefaults.ACTIONS:
		if row[0] != action and code in codes(row[0]):
			return row[0]
	return ""


## Troca a entrada de uma vaga. Se outra ação usava a mesma, ela recebe a antiga.
func rebind(action: String, slot: int, code: String) -> void:
	var saved: Dictionary = Settings.value("bindings").duplicate(true)
	var mine := codes(action)
	var old := mine[slot]
	var other := conflict(action, code)
	var repeated := mine.find(code)
	if repeated >= 0 and code != "":
		mine[repeated] = ""
	mine[slot] = code
	saved[action] = mine
	if other != "":
		var theirs := codes(other)
		theirs[theirs.find(code)] = old
		saved[other] = theirs
	Settings.change("bindings", saved)


func reset_bindings() -> void:
	Settings.change("bindings", {})


## Código a mostrar para a ação no aparelho em uso.
func active_code(action: String) -> String:
	var list := codes(action)
	if device in [Device.XBOX, Device.DUALSENSE]:
		return list[2]
	return list[0] if list[0] != "" else list[1]


func action_label(action: String) -> String:
	return InputDefaults.label(active_code(action), device == Device.DUALSENSE)


func _on_setting(key: String) -> void:
	if key == "bindings":
		_build_actions()
		bindings_changed.emit()
	elif key == "gyro":
		for pad in Input.get_connected_joypads():
			_enable_motion(pad)
	elif key == "touch_controls":
		device_changed.emit(device)
#endregion


#region aparelho

func _input(event: InputEvent) -> void:
	# device -1 é o mouse imitado do toque.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_use(Device.TOUCH)
	elif event is InputEventJoypadButton:
		_use_pad(event.device)
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.4:
			_use_pad(event.device)
	elif event is InputEventKey:
		_use(Device.KEYBOARD)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		_use(Device.KEYBOARD)
		# O navegador só entrega o mouse dentro de um clique; este clique não atira.
		if wants_capture and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.pressed and not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			add_look(event.screen_relative * MOUSE_RADIANS * float(Settings.value("sens_mouse")))
		if event.screen_relative.length() > 2.0:
			_use(Device.KEYBOARD)


func _process(_delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _was_captured and not captured and wants_capture:
		capture_lost.emit()
	_was_captured = captured


func _use(new_device: Device) -> void:
	if device == new_device:
		return
	device = new_device
	device_changed.emit(device)


func _use_pad(id: int) -> void:
	pad_id = id
	_use(Device.DUALSENSE if is_sony(Input.get_joy_name(id)) else Device.XBOX)


static func is_sony(pad_name: String) -> bool:
	var lower := pad_name.to_lower()
	for word: String in ["dualsense", "dualshock", "ps5", "ps4", "playstation", "sony", "wireless controller"]:
		if word in lower and not "xbox" in lower:
			return true
	return false


func _on_pad_connection(id: int, connected: bool) -> void:
	if connected:
		_enable_motion(id)
		_use_pad(id)
	elif id == pad_id and device in [Device.XBOX, Device.DUALSENSE]:
		_use(Device.TOUCH if DisplayServer.is_touchscreen_available() else Device.KEYBOARD)
		if Game.state == Game.State.PLAYING:
			capture_lost.emit()


func _enable_motion(id: int) -> void:
	if Input.has_joy_motion_sensors(id):
		Input.set_joy_motion_sensors_enabled(id, Settings.value("gyro"))


func is_pad() -> bool:
	return device in [Device.XBOX, Device.DUALSENSE]


func is_touch() -> bool:
	match Settings.value("touch_controls"):
		"on": return true
		"off": return false
	return device == Device.TOUCH
#endregion


#region olhar e mover

## Soma ao olhar, em radianos já com sensibilidade.
func add_look(radians: Vector2) -> void:
	if not look_blocked:
		_pending += radians


## Arrasto do dedo, em pontos (dp), para a mesma mão em telas de densidades diferentes.
func add_touch_look(points: Vector2) -> void:
	# Aceleração leve: gesto curto é preciso, gesto rápido vira mais.
	var boost := clampf(points.length() / 14.0, 0.75, 1.6)
	add_look(points * boost * TOUCH_RADIANS * float(Settings.value("sens_touch")))


func look_delta() -> Vector2:
	var delta := get_process_delta_time()
	var look := _pending + _pad_look(delta) + _gyro_look(delta)
	_pending = Vector2.ZERO
	if look_blocked:
		return Vector2.ZERO
	if is_aiming():
		look *= float(Settings.value("sens_ads"))
	if Settings.value("invert_y"):
		look.y = -look.y
	return look


## O jogador diz se está mirando (ele guarda o alternar); sem jogador, vale o botão.
func is_aiming() -> bool:
	var player := Game.player
	if is_instance_valid(player) and player.get("aiming") is bool:
		return player.get("aiming")
	return Input.is_action_pressed("aim")


func _pad_look(delta: float) -> Vector2:
	if Input.get_connected_joypads().is_empty():
		return Vector2.ZERO
	var stick := Vector2(Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad_id, JOY_AXIS_RIGHT_Y))
	var shaped := shape_stick(stick, DEADZONE_LOOK, PAD_CURVE)
	# No fim do curso a velocidade sobe aos poucos, para virar de costas sem perder a mira fina.
	_pad_ramp = move_toward(_pad_ramp, 1.0 if shaped.length() > 0.92 else 0.0, delta * 3.0)
	return shaped * PAD_SPEED * (1.0 + 0.55 * _pad_ramp) * delta * float(Settings.value("sens_pad"))


## Zona morta radial: o que passa dela recomeça do zero, sem salto.
static func shape_stick(stick: Vector2, deadzone: float, curve: float) -> Vector2:
	var length := stick.length()
	if length <= deadzone:
		return Vector2.ZERO
	return stick / length * pow(clampf((length - deadzone) / (0.97 - deadzone), 0.0, 1.0), curve)


func _gyro_look(delta: float) -> Vector2:
	if not Settings.value("gyro"):
		return Vector2.ZERO
	var rate := Vector3.ZERO
	var gravity := Vector3.ZERO
	if is_pad() and Input.has_joy_motion_sensors(pad_id):
		rate = Input.get_joy_gyroscope(pad_id)
		gravity = Input.get_joy_gravity(pad_id)
	elif device == Device.TOUCH:
		rate = Input.get_gyroscope()
		gravity = Input.get_gravity()
	return gyro_to_look(rate, gravity) * delta * float(Settings.value("sens_gyro"))


## Gira em torno da gravidade: inclinar o aparelho no colo não entorta a mira.
static func gyro_to_look(rate: Vector3, gravity: Vector3) -> Vector2:
	if rate.length() < 0.02:  # ruído com o aparelho parado
		return Vector2.ZERO
	var yaw := rate.y
	if gravity.length() > 1.0:
		var up := -gravity.normalized()
		# A tela sempre olha para quem joga, então "para cima" tem y ou z positivo.
		if up.y + up.z < 0.0:
			up = -up
		var world_yaw := rate.y * up.y + rate.z * up.z
		yaw = signf(world_yaw) * minf(absf(world_yaw) * 1.41, Vector2(rate.y, rate.z).length())
	return Vector2(-yaw, -rate.x)


func move_vector() -> Vector2:
	if touch_move != Vector2.ZERO:
		return touch_move
	return Input.get_vector("move_left", "move_right", "move_back", "move_forward", DEADZONE_MOVE)


## Ajuda leve e só onde o dedo é menos preciso que o mouse.
func aim_assist_strength() -> float:
	if not Settings.value("aim_assist"):
		return 0.0
	if is_touch():
		return 0.6
	return 0.45 if is_pad() else 0.0
#endregion


func vibrate(weak: float, strong: float, seconds: float) -> void:
	if not Settings.value("vibration") or seconds <= 0.0:
		return
	if is_pad():
		Input.start_joy_vibration(pad_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), seconds)
	elif is_touch() and (OS.has_feature("mobile") or OS.has_feature("web")):
		Input.vibrate_handheld(int(clampf(seconds, 0.012, 0.6) * 1000.0), clampf(maxf(weak * 0.6, strong), 0.05, 1.0))


func capture(on: bool) -> void:
	wants_capture = on
	look_blocked = not on
	_pending = Vector2.ZERO
	Input.emulate_mouse_from_touch = not on
	if not on:
		_was_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif device != Device.TOUCH and not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Solta tudo o que o toque apertou (pausa, fim de partida, troca de aparelho).
func release_touch() -> void:
	touch_move = Vector2.ZERO
	for row in InputDefaults.ACTIONS:
		Input.action_release(row[0])
