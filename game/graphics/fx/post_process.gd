class_name PostProcess
extends CanvasLayer
## Passe final sobre a imagem 3D e abaixo do HUD: lente, grão, vinheta e dano.

var _rect := ColorRect.new()
var _material := ShaderMaterial.new()
var _hurt := 0.0
var _low := 0.0
var _blast := 0.0
var _last_basis := Basis.IDENTITY
var _blur := Vector2.ZERO


func _init() -> void:
	layer = -1


func _ready() -> void:
	_material.shader = load("res://graphics/shaders/post.gdshader")
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_rect)
	Events.player_vitals.connect(func(health: float, most: float, _stamina: float) -> void:
		_low = clampf(1.0 - health / maxf(most * 0.45, 1.0), 0.0, 1.0))
	Events.player_damaged.connect(func(info: DamageInfo) -> void: _hurt = minf(1.0, _hurt + info.amount / 45.0))
	Events.explosion.connect(_on_explosion)
	refresh()


func _on_explosion(at: Vector3, radius: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		_blast = maxf(_blast, clampf(1.3 - camera.global_position.distance_to(at) / (radius * 2.2), 0.0, 1.0))


func refresh() -> void:
	var body: bool = Settings.value("bodycam")
	visible = Graphics.profile().post or body
	_material.set_shader_parameter("bodycam", 1.0 if body else 0.0)
	_material.set_shader_parameter("grain", 1.0 if Settings.value("film_grain") else 0.0)


func _process(delta: float) -> void:
	if Game.state == Game.State.MENU or Game.state == Game.State.LOADING:
		_low = 0.0
		_hurt = 0.0
	_hurt = maxf(0.0, _hurt - delta * 1.6)
	_blast = maxf(0.0, _blast - delta * 0.55)
	if not visible:
		return
	_material.set_shader_parameter("hurt", _hurt)
	_material.set_shader_parameter("low", _low)
	_material.set_shader_parameter("blast", _blast)
	var camera := get_viewport().get_camera_3d()
	var wanted := Vector2.ZERO
	if camera and Settings.value("motion_blur") and not get_tree().paused:
		var now := camera.global_basis.orthonormalized()
		var turn := _last_basis.inverse() * now
		_last_basis = now
		# Obturador de 1/120 s, para o rastro não depender do número de quadros.
		wanted = Vector2(-turn.z.x, turn.z.y) / maxf(delta, 0.001) / 120.0 * 0.55
	_blur = _blur.lerp(wanted.limit_length(0.03), 0.6)
	_material.set_shader_parameter("motion", _blur)
