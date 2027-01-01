class_name InputDefaults
extends RefCounted
## Ações do jogo, teclas de fábrica e a forma de texto em que cada entrada é guardada.
## Códigos: "key:87" (tecla física), "mouse:1", "pad:0" (botão), "axis:5+" (gatilho ou alavanca).

## [ação, nome na tela, grupo, [teclado/mouse: 2 vagas], controle]
const ACTIONS: Array[Array] = [
	["move_forward", "Avançar", "Movimento", ["key:87", ""], "axis:1-"],
	["move_back", "Recuar", "Movimento", ["key:83", ""], "axis:1+"],
	["move_left", "Esquerda", "Movimento", ["key:65", ""], "axis:0-"],
	["move_right", "Direita", "Movimento", ["key:68", ""], "axis:0+"],
	["sprint", "Correr", "Movimento", ["key:4194325", ""], "pad:7"],
	["jump", "Pular", "Movimento", ["key:32", ""], "pad:0"],
	["crouch", "Agachar", "Movimento", ["key:67", "key:4194326"], "pad:1"],
	["lean_left", "Inclinar à esquerda", "Movimento", ["key:81", ""], "pad:13"],
	["lean_right", "Inclinar à direita", "Movimento", ["key:69", ""], "pad:14"],
	["fire", "Atirar", "Combate", ["mouse:1", ""], "axis:5+"],
	["aim", "Mirar", "Combate", ["mouse:2", ""], "axis:4+"],
	["reload", "Recarregar", "Combate", ["key:82", ""], "pad:2"],
	["melee", "Golpe", "Combate", ["key:86", "mouse:8"], "pad:8"],
	["grenade", "Granada", "Combate", ["key:71", "mouse:9"], "pad:10"],
	["next_weapon", "Próxima arma", "Combate", ["mouse:5", ""], "pad:3"],
	["prev_weapon", "Arma anterior", "Combate", ["mouse:4", ""], ""],
	["weapon_1", "Arma principal", "Combate", ["key:49", ""], ""],
	["weapon_2", "Arma secundária", "Combate", ["key:50", ""], ""],
	["interact", "Interagir", "Ações", ["key:70", ""], "pad:9"],
	["flashlight", "Lanterna", "Ações", ["key:84", ""], "pad:12"],
	["inspect", "Inspecionar arma", "Ações", ["key:73", ""], "pad:11"],
	["scoreboard", "Placar", "Ações", ["key:4194306", ""], "pad:4"],
	["pause", "Pausa", "Ações", ["key:4194305", "key:80"], "pad:6"],
]

const PAD_XBOX := {"pad:0": "A", "pad:1": "B", "pad:2": "X", "pad:3": "Y", "pad:4": "VIEW", "pad:5": "XBOX",
	"pad:6": "MENU", "pad:7": "LS", "pad:8": "RS", "pad:9": "LB", "pad:10": "RB", "pad:15": "SHARE"}
const PAD_SONY := {"pad:0": "CRUZ", "pad:1": "CÍRCULO", "pad:2": "QUADRADO", "pad:3": "TRIÂNGULO", "pad:4": "CREATE",
	"pad:5": "PS", "pad:6": "OPTIONS", "pad:7": "L3", "pad:8": "R3", "pad:9": "L1", "pad:10": "R1", "pad:15": "MUDO", "pad:20": "TOUCHPAD"}
const PAD_COMMON := {"pad:11": "D↑", "pad:12": "D↓", "pad:13": "D←", "pad:14": "D→",
	"axis:0-": "L←", "axis:0+": "L→", "axis:1-": "L↑", "axis:1+": "L↓",
	"axis:2-": "R←", "axis:2+": "R→", "axis:3-": "R↑", "axis:3+": "R↓"}
const MOUSE := {1: "MOUSE ESQ", 2: "MOUSE DIR", 3: "MOUSE MEIO", 4: "RODA ↑", 5: "RODA ↓", 8: "MOUSE 4", 9: "MOUSE 5"}
const KEY_NAMES := {KEY_SHIFT: "SHIFT", KEY_CTRL: "CTRL", KEY_ALT: "ALT", KEY_SPACE: "ESPAÇO", KEY_TAB: "TAB",
	KEY_ESCAPE: "ESC", KEY_ENTER: "ENTER", KEY_BACKSPACE: "BACKSPACE", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←",
	KEY_RIGHT: "→", KEY_DELETE: "DEL", KEY_CAPSLOCK: "CAPS"}


static func entry(action: String) -> Array:
	for row in ACTIONS:
		if row[0] == action:
			return row
	return []


static func to_event(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts.size() != 2:
		return null
	match parts[0]:
		"key":
			var key := InputEventKey.new()
			key.physical_keycode = int(parts[1]) as Key
			return key
		"mouse":
			var button := InputEventMouseButton.new()
			button.button_index = int(parts[1]) as MouseButton
			return button
		"pad":
			var pad := InputEventJoypadButton.new()
			pad.button_index = int(parts[1]) as JoyButton
			pad.device = -1
			return pad
		"axis":
			var axis := InputEventJoypadMotion.new()
			axis.axis = int(parts[1].left(-1)) as JoyAxis
			axis.axis_value = -1.0 if parts[1].ends_with("-") else 1.0
			axis.device = -1
			return axis
	return null


## Texto da entrada, ou "" se o evento não serve para um atalho (soltar, eixo parado, toque).
static func to_code(event: InputEvent) -> String:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		return "key:%d" % key
	if event is InputEventMouseButton and event.pressed:
		return "mouse:%d" % event.button_index
	if event is InputEventJoypadButton and event.pressed:
		return "pad:%d" % event.button_index
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.6:
		return "axis:%d%s" % [event.axis, "-" if event.axis_value < 0.0 else "+"]
	return ""


static func is_pad(code: String) -> bool:
	return code.begins_with("pad:") or code.begins_with("axis:")


static func label(code: String, sony: bool) -> String:
	if code == "":
		return "—"
	var number := int(code.get_slice(":", 1))
	if code.begins_with("mouse:"):
		return MOUSE.get(number, "MOUSE %d" % number)
	if code.begins_with("key:"):
		if KEY_NAMES.has(number):
			return KEY_NAMES[number]
		# No teclado ABNT ou AZERTY a tecla física pode ter outra letra.
		var local := DisplayServer.keyboard_get_keycode_from_physical(number as Key) if DisplayServer.get_name() != "headless" else number
		return OS.get_keycode_string(local if local else number as Key).to_upper()
	if code == "axis:4+":
		return "L2" if sony else "LT"
	if code == "axis:5+":
		return "R2" if sony else "RT"
	var table := PAD_SONY if sony else PAD_XBOX
	return table.get(code, PAD_COMMON.get(code, code.to_upper()))
