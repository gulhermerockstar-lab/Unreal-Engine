class_name Lamp
extends StaticBody3D
## Luminária com luz de verdade, que pisca, se apaga a tiro e economiza sombra conforme o perfil.

static var _shadow_users := 0

var data := {}
var light: Light3D
var _mesh: MeshInstance3D
var _glow_index := -1
var _time := randf() * 10.0
var _base := 1.0
var _rank := 99


func _ready() -> void:
	set_meta("surface", "glass")
	collision_layer = Layers.WORLD
	collision_mask = 0
	var style: String = data.style
	var cold := Color(data.color).b > 0.9
	var bulb := ("lamp_red" if Color(data.color).g < 0.5 else ("lamp_cold" if cold else "lamp_on")) if data.on else "lamp_off"
	var kit := MeshKit.new()
	match style:
		"pendant":
			kit.lathe([Vector2(0.34, 0), Vector2(0.36, 0.02), Vector2(0.2, 0.2), Vector2(0.09, 0.27), Vector2(0.07, 0.42), Vector2(0, 0.42)], Vector3.ZERO, "metal_painted#39453f", {"sides": 24})
			kit.ball(0.15, Vector3(0, 0.02, 0), bulb, {"detail": 1})
			kit.tube([Vector3(0, 0.4, 0), Vector3(0, 2.1, 0)], 0.008, "rubber", {"sides": 5})
		"tube":
			kit.box(Vector3(1.24, 0.05, 0.16), Vector3(0, 0.05, 0), "metal_painted#d8d8d0", {"bevel": 0.008})
			for z: float in [-0.04, 0.04]:
				kit.cylinder(Vector3(-0.59, 0.025, z), Vector3(0.59, 0.025, z), 0.014, bulb, {"sides": 8})
		"cage":
			kit.cylinder(Vector3(0, 0.03, 0), Vector3(0, 0.11, 0), 0.11, "metal_rust", {"sides": 16, "bevel": 0.01})
			kit.ball(Vector3(0.13, 0.2, 0.13), Vector3(0, -0.04, 0), bulb, {"detail": 1})
			for i in 6:
				var a := TAU * i / 6.0
				var side := Vector3(cos(a), 0, sin(a)) * 0.095
				kit.tube([side + Vector3(0, 0.03, 0), side + Vector3(0, -0.1, 0), side * 0.3 + Vector3(0, -0.17, 0)], 0.005, "metal_bare", {"sides": 4})
		"wall":
			kit.box(Vector3(0.3, 0.2, 0.12), Vector3.ZERO, "metal_painted#39453f", {"bevel": 0.02})
			kit.box(Vector3(0.24, 0.13, 0.03), Vector3(0, 0.03, 0.06), bulb, {"bevel": 0.008})
		"street":
			kit.box(Vector3(0.26, 0.11, 0.62), Vector3(0, 0, 0.1), "metal_painted#6b7274", {"bevel": 0.035})
			kit.box(Vector3(0.19, 0.03, 0.4), Vector3(0, -0.015, 0.12), bulb, {"bevel": 0.01})
	if style != "none":
		var made := kit.to_mesh()
		_mesh = MeshInstance3D.new()
		_mesh.mesh = made.mesh
		for i in made.mats.size():
			_mesh.set_surface_override_material(i, WorldMaterials.get_material(made.mats[i], true))
			if made.mats[i] == bulb:
				_glow_index = i
		_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mesh)
		add_child(Things.box_shape(Vector3(0.5, 0.3, 0.3) if style != "tube" else Vector3(1.24, 0.1, 0.18), Vector3(0, 0.05, 0)))
	if data.on:
		_make_light(style)
	set_process(data.on and data.get("flicker", false))


func _make_light(style: String) -> void:
	if style in ["pendant", "street"]:
		var spot := SpotLight3D.new()
		spot.rotation.x = -PI * 0.5
		spot.spot_range = data.range
		spot.spot_angle = 64.0
		spot.spot_angle_attenuation = 0.7
		spot.spot_attenuation = 0.9
		light = spot
	else:
		var omni := OmniLight3D.new()
		omni.omni_range = data.range
		omni.omni_attenuation = 1.1
		light = omni
	light.position.y = -0.08
	light.light_color = Color(data.color)
	_base = data.energy
	light.light_energy = _base
	light.light_volumetric_fog_energy = 1.6
	light.distance_fade_enabled = true
	light.distance_fade_begin = 42.0
	light.distance_fade_length = 14.0
	light.distance_fade_shadow = 26.0
	add_child(light)
	if data.get("shadow", false):
		_rank = get_tree().get_nodes_in_group("lamp_shadow").size()
		add_to_group("lamp_shadow")
	_apply()
	Graphics.profile_changed.connect(_apply)


func _apply() -> void:
	if light:
		light.shadow_enabled = _rank < int(Graphics.profile().lights)


func _process(delta: float) -> void:
	_time += delta
	# Reator ruim: quase sempre aceso, com falhas em rajada.
	var bad := sin(_time * 1.3) * sin(_time * 0.37 + 1.0) > 0.45
	var level := 1.0 if not bad else (0.15 if sin(_time * 41.0) + sin(_time * 67.0) > 0.0 else 0.85)
	light.light_energy = _base * level


func take_damage(info: DamageInfo) -> void:
	if light == null and not data.on or data.get("broken", false):
		return
	data = data.duplicate()
	data.broken = true
	if light:
		light.queue_free()
		light = null
	set_process(false)
	if _mesh and _glow_index >= 0:
		_mesh.set_surface_override_material(_glow_index, WorldMaterials.get_material("lamp_off"))
	Fx.impact(global_position, Vector3.DOWN, "glass")
	Sfx.play_at("glass_break", global_position, -5.0, 1.3)
	Events.noise_made.emit(global_position, 15.0, info.source, "impact")
