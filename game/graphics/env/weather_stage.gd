class_name WeatherStage
extends Node3D
## Céu, luz do dia, névoa, chuva e relâmpagos de um mapa.

const PRESETS := {
	"rain_dusk": {"sun": Vector3(-24, 132, 0), "sun_color": "a9b9cc", "sun_energy": 0.55, "ambient": 2.3, "zenith": "4a545e", "horizon": "8b9399", "glow": "c49a72",
		"cover": 0.92, "fog": "717a80", "fog_density": 0.0036, "vol": 0.0075, "wet": 1.0, "rain": 1.0, "storm": true, "exposure": 1.05, "sat": 0.86},
	"overcast": {"sun": Vector3(-48, 60, 0), "sun_color": "d5dbe0", "sun_energy": 0.8, "ambient": 0.9, "zenith": "67717a", "horizon": "aeb5b8", "glow": "c9c5ba",
		"cover": 0.85, "fog": "9aa2a5", "fog_density": 0.0028, "vol": 0.006, "wet": 0.35, "rain": 0.0, "storm": false, "exposure": 0.95, "sat": 0.9},
	"night": {"sun": Vector3(-38, 200, 0), "sun_color": "8fa6cf", "sun_energy": 0.16, "ambient": 0.35, "zenith": "0a0e15", "horizon": "1e2833", "glow": "3a3430",
		"cover": 0.7, "fog": "18202a", "fog_density": 0.006, "vol": 0.014, "wet": 0.8, "rain": 0.5, "storm": false, "exposure": 1.25, "sat": 0.8},
	"clear_day": {"sun": Vector3(-36, 40, 0), "sun_color": "fff0d8", "sun_energy": 1.7, "ambient": 0.7, "zenith": "2f5d94", "horizon": "a8bccb", "glow": "f3dcb4",
		"cover": 0.35, "fog": "a7b6c2", "fog_density": 0.0012, "vol": 0.002, "wet": 0.0, "rain": 0.0, "storm": false, "exposure": 0.85, "sat": 0.98},
	"interior": {"sun": Vector3(-60, 30, 0), "sun_color": "8a949c", "sun_energy": 0.0, "ambient": 0.22, "zenith": "0c0d0e", "horizon": "14161a", "glow": "14161a",
		"cover": 1.0, "fog": "14171a", "fog_density": 0.006, "vol": 0.02, "wet": 0.25, "rain": 0.0, "storm": false, "exposure": 1.3, "sat": 0.85},
}

var preset := "overcast"
var env: Environment
var sun: DirectionalLight3D
var rain: RainField
var _look: Dictionary
var _attributes: CameraAttributesPractical
var _sky: ShaderMaterial
var _flash := 0.0
var _next_bolt := 9.0


func _ready() -> void:
	_look = PRESETS.get(preset, PRESETS.overcast)
	env = Environment.new()
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://graphics/shaders/sky.gdshader")
	for key: String in ["zenith", "horizon", "glow"]:
		_sky.set_shader_parameter(key, Color(_look[key]))
	_sky.set_shader_parameter("cover", _look.cover)
	_sky.set_shader_parameter("noise_tex", MaterialLibrary.texture("_macro", "macro"))
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = _sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = _look.ambient
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(_look.fog)
	env.fog_density = _look.fog_density
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.35
	env.adjustment_enabled = true
	env.adjustment_saturation = _look.sat
	env.adjustment_contrast = 1.06
	_attributes = CameraAttributesPractical.new()
	var node := WorldEnvironment.new()
	node.environment = env
	node.camera_attributes = _attributes
	add_child(node)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = _look.sun
	sun.light_color = Color(_look.sun_color)
	sun.light_energy = _look.sun_energy
	sun.visible = _look.sun_energy > 0.0
	sun.light_angular_distance = 3.0 if _look.cover > 0.6 else 0.5
	sun.light_volumetric_fog_energy = 1.4
	# Sol atrás de nuvem não faz um disco no chão molhado.
	sun.light_specular = 0.0 if _look.cover > 0.6 else 1.0
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.6 if _look.cover > 0.6 else 1.0
	add_child(sun)
	if _look.rain > 0.0:
		rain = RainField.new()
		rain.strength = _look.rain
		add_child(rain)
	Graphics.materials.set_shared(&"wetness", _look.wet)
	Graphics.materials.set_shared(&"rain", _look.rain)
	Graphics.materials.set_shared(&"cover_rect", Vector4.ZERO)
	apply()


## Liga o que o perfil em uso permite.
func apply() -> void:
	if env == null:
		return
	var p: Dictionary = Graphics.profile()
	var full: bool = Graphics.full()
	env.tonemap_exposure = float(_look.exposure) * float(Settings.value("brightness")) * (1.0 if full and p.post else 1.4)  # sem exposição automática, a cena sairia escura
	env.ssao_enabled = p.ao and full
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.0
	env.ssil_enabled = p.ssil and full
	env.ssr_enabled = p.ssr and full
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.1
	env.sdfgi_enabled = p.gi and full
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	# A luz do céu na GI não passa por ambient_light_energy; a mesma força entra por aqui.
	env.sdfgi_energy = maxf(1.1, float(_look.ambient) * 1.7)
	env.sdfgi_bounce_feedback = 0.45
	env.volumetric_fog_enabled = p.fog and full
	env.volumetric_fog_density = _look.vol
	env.volumetric_fog_albedo = Color(_look.fog).lightened(0.25)
	env.volumetric_fog_length = 70.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.15
	env.glow_enabled = p.glow
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT if Graphics.method == "gl_compatibility" else Environment.GLOW_BLEND_MODE_SCREEN
	_attributes.auto_exposure_enabled = full and p.post
	_attributes.auto_exposure_scale = 0.42
	_attributes.auto_exposure_min_sensitivity = 60.0
	_attributes.auto_exposure_max_sensitivity = 420.0
	_attributes.auto_exposure_speed = 0.9
	_attributes.dof_blur_far_enabled = p.dof and bool(Settings.value("dof")) and Graphics.method != "gl_compatibility"
	_attributes.dof_blur_far_distance = 90.0
	_attributes.dof_blur_far_transition = 70.0
	_attributes.dof_blur_amount = 0.035
	sun.directional_shadow_max_distance = p.shadow_dist
	sun.directional_shadow_mode = [0, 0, 1, 1, 2][p.splits] as DirectionalLight3D.ShadowMode
	sun.directional_shadow_blend_splits = p.soft >= 3
	if rain:
		rain.rebuild()


## Desfoque de perto ao mirar com luneta; 0 desliga.
func set_near_blur(distance: float) -> void:
	var on: bool = distance > 0.0 and Graphics.profile().dof and bool(Settings.value("dof")) and Graphics.method != "gl_compatibility"
	_attributes.dof_blur_near_enabled = on
	_attributes.dof_blur_near_distance = maxf(distance, 0.05)
	_attributes.dof_blur_near_transition = 0.18


## Altura do primeiro obstáculo visto do céu, em grade: separa o que molha do que está coberto.
func scan_cover(bounds: AABB) -> void:
	const SIDE := 224
	var space := get_world_3d().direct_space_state
	var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RH)
	var query := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Layers.WORLD)
	var top := bounds.end.y
	for z in SIDE:
		for x in SIDE:
			var at := Vector2(bounds.position.x + (x + 0.5) / SIDE * bounds.size.x, bounds.position.z + (z + 0.5) / SIDE * bounds.size.z)
			query.from = Vector3(at.x, top, at.y)
			query.to = Vector3(at.x, bounds.position.y, at.y)
			var hit := space.intersect_ray(query)
			image.set_pixel(x, z, Color(hit.position.y if hit else -5.0, 0, 0))
	var texture := ImageTexture.create_from_image(image)
	var rect := Vector4(bounds.position.x, bounds.position.z, 1.0 / bounds.size.x, 1.0 / bounds.size.z)
	Graphics.materials.set_shared(&"cover_tex", texture)
	Graphics.materials.set_shared(&"cover_rect", rect)
	if rain:
		rain.set_cover(texture, rect)


func _process(delta: float) -> void:
	if not _look.storm:
		return
	_next_bolt -= delta
	if _next_bolt <= 0.0:
		_next_bolt = randf_range(14.0, 38.0)
		_flash = randf_range(0.5, 1.0)
		var near := _flash
		get_tree().create_timer(lerpf(4.5, 0.8, near), false).timeout.connect(func() -> void:
			Sfx.play("thunder", lerpf(-12.0, -2.0, near), randf_range(0.9, 1.05)))
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.4)
		# Dois piscos: o raio de retorno vem logo depois do primeiro.
		var pulse := _flash * (1.0 if fmod(_flash * 7.0, 1.0) > 0.35 else 0.3)
		sun.light_energy = float(_look.sun_energy) + pulse * 3.0
		_sky.set_shader_parameter("flash", pulse)
