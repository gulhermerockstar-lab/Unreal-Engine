class_name UiKit
extends RefCounted
## Cores, letras e peças da interface. Chapas escuras, letra condensada, um só tom de destaque.

const INK := Color("eceae4")
const DIM := Color("a4a59f")
const FAINT := Color(0.93, 0.92, 0.88, 0.14)
const PLATE := Color(0.035, 0.04, 0.045, 0.78)
const SOLID := Color(0.045, 0.05, 0.056, 0.96)
const MARK := Color("e0873a")
const GOOD := Color("7fb08a")
const BAD := Color("d4513c")
const ALLY := Color("7fb3d9")

static var _theme: Theme


static func font(weight: int, title := false) -> Font:
	return load("res://ui/fonts/%s_%d.woff2" % ["titulo" if title else "texto", weight])


static func flat(color: Color, pad := Vector2(18, 10), edge := Color.TRANSPARENT, left := 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.content_margin_left = pad.x
	box.content_margin_right = pad.x
	box.content_margin_top = pad.y
	box.content_margin_bottom = pad.y
	box.border_color = edge
	if left > 0:
		box.border_width_left = left
	elif edge.a > 0.0:
		box.set_border_width_all(1)
	return box


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font(500)
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_font("font", "Button", font(600, true))
	t.set_font_size("font_size", "Button", 28)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(DIM, 0.45))
	t.set_stylebox("normal", "Button", flat(Color(0.93, 0.92, 0.88, 0.06)))
	t.set_stylebox("hover", "Button", flat(Color(0.93, 0.92, 0.88, 0.14), Vector2(18, 10), MARK, 3))
	t.set_stylebox("focus", "Button", flat(Color(0.93, 0.92, 0.88, 0.10), Vector2(18, 10), MARK, 3))
	t.set_stylebox("pressed", "Button", flat(Color(MARK, 0.30), Vector2(18, 10), MARK, 3))
	t.set_stylebox("disabled", "Button", flat(Color(0.93, 0.92, 0.88, 0.03)))
	t.set_stylebox("panel", "PanelContainer", flat(PLATE, Vector2(28, 24)))
	var track := flat(Color(0.93, 0.92, 0.88, 0.16), Vector2(0, 3))
	var fill := flat(MARK, Vector2(0, 3))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var knob := GradientTexture2D.new()
	knob.width = 26
	knob.height = 26
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(0.5, 0.5)
	knob.fill_to = Vector2(0.5, 1.0)
	knob.gradient = Gradient.new()
	knob.gradient.set_color(0, INK)
	knob.gradient.set_color(1, Color(INK, 0.0))
	knob.gradient.add_point(0.82, INK)
	knob.gradient.add_point(0.94, Color(INK, 0.0))
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(state, "HSlider", knob)
	t.set_stylebox("background", "ProgressBar", flat(Color(0.93, 0.92, 0.88, 0.12), Vector2.ZERO))
	t.set_stylebox("fill", "ProgressBar", flat(MARK, Vector2.ZERO))
	var bar := flat(Color(0.93, 0.92, 0.88, 0.05), Vector2(3, 3))
	t.set_stylebox("scroll", "VScrollBar", bar)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", flat(Color(0.93, 0.92, 0.88, 0.25), Vector2(3, 3)))
	_theme = t
	return t


static func text(words: String, size := 22, color := INK, title := false, weight := 0) -> Label:
	var label := Label.new()
	label.text = words
	label.add_theme_font_override("font", font(weight if weight else (700 if title else 500), title))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## Texto corrido, com quebra de linha numa largura dada.
static func prose(words: String, width: float, size := 22, color := DIM) -> Label:
	var label := text(words, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width
	return label


static func button(words: String, action: Callable, big := false) -> Button:
	var node := Button.new()
	node.text = words
	node.alignment = HORIZONTAL_ALIGNMENT_LEFT
	node.custom_minimum_size = Vector2(0, 64 if big else 54)
	node.focus_entered.connect(func() -> void: Sfx.ui("focus"))
	node.mouse_entered.connect(func() -> void:
		if not node.disabled:
			node.grab_focus())
	node.pressed.connect(func() -> void:
		Sfx.ui("click")
		action.call())
	return node


## Botão cheio, para a ação principal da tela.
static func main_button(words: String, action: Callable) -> Button:
	var node := button(words, action, true)
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", 34)
	node.add_theme_font_override("font", font(700, true))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, Color("17110b"))
	node.add_theme_stylebox_override("normal", flat(MARK, Vector2(36, 12)))
	node.add_theme_stylebox_override("hover", flat(MARK.lightened(0.18), Vector2(36, 12)))
	node.add_theme_stylebox_override("focus", flat(MARK.lightened(0.18), Vector2(36, 12), INK))
	node.add_theme_stylebox_override("pressed", flat(MARK.darkened(0.2), Vector2(36, 12)))
	return node


static func box(vertical: bool, gap := 12, children: Array = []) -> BoxContainer:
	var node: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	node.add_theme_constant_override("separation", gap)
	for child: Control in children:
		node.add_child(child)
	return node


static func panel(child: Control, color := PLATE, pad := Vector2(28, 24)) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", flat(color, pad))
	node.add_child(child)
	return node


static func bar(ratio: float, width: float, height := 8.0, color := MARK) -> ProgressBar:
	var node := ProgressBar.new()
	node.max_value = 1.0
	node.step = 0.001
	node.value = ratio
	node.show_percentage = false
	node.custom_minimum_size = Vector2(width, height)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.add_theme_stylebox_override("fill", flat(color, Vector2.ZERO))
	return node


static func scroll(child: Control, size: Vector2) -> ScrollContainer:
	var node := ScrollContainer.new()
	node.custom_minimum_size = size
	node.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	node.follow_focus = true
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_right", 20)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_child(child)
	node.add_child(room)
	return node


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## O primeiro botão recebe o foco, para teclado e controle.
static func focus_first(node: Node) -> void:
	for child in node.find_children("*", "Button", true, false):
		if not (child as Button).disabled and (child as Button).is_visible_in_tree():
			focus(child)
			return


## Foco no fim do quadro, se o controle ainda existir até lá.
static func focus(node: Control) -> void:
	(func() -> void:
		if is_instance_valid(node) and node.is_inside_tree():
			node.grab_focus()).call_deferred()


static func clock(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]


## Área segura da tela: recortes de câmera e cantos do celular, em unidades da interface.
static func safe_margins(view: Viewport) -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var window := Vector2(DisplayServer.window_get_size())
	var area := Rect2(DisplayServer.get_display_safe_area())
	if window.x < 1.0 or area.size.x < 1.0:
		return Vector4.ZERO
	var unit := view.get_visible_rect().size / window
	return Vector4(maxf(0, area.position.x) * unit.x, maxf(0, area.position.y) * unit.y, maxf(0, window.x - area.end.x) * unit.x, maxf(0, window.y - area.end.y) * unit.y)
