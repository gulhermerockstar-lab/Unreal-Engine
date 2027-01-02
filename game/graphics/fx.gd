extends Node
## Efeitos com reserva fixa: nada é criado durante a partida.

## cor do pó, quantidade de faíscas, lascas, fumaça
const LOOK := {
	"concrete": ["9d9890", 3, 7, 1.0], "plaster": ["c9c4b8", 0, 8, 1.2], "metal": ["8d8a86", 14, 0, 0.35],
	"wood": ["8a6f50", 0, 9, 0.6], "dirt": ["5e4c3a", 0, 9, 1.0], "grass": ["5b5a35", 0, 8, 0.7], "gravel": ["7d776d", 2, 9, 0.9],
	"glass": ["c4d2d2", 2, 10, 0.25], "water": ["b9c4cb", 0, 12, 0.6], "flesh": ["5a0f0c", 0, 5, 0.5],
}
const MARKS := 160
const PUFFS := 20
const TRACERS := 20

var _root: Node3D
var _puffs: Array[GPUParticles3D] = []
var _chips: Array[GPUParticles3D] = []
var _sparks: Array[GPUParticles3D] = []
var _blasts: Array[Dictionary] = []
var _flashes: Array[Dictionary] = []
var _tracers: Array[Dictionary] = []
var _marks: MultiMesh
var _next := {}


func _ready() -> void:
	_root = Node3D.new()
	_root.name = "Efeitos"
	add_child(_root)
	var smoke := FxTextures.smoke(4)
	var chip := FxTextures.chip()
	var spark := FxTextures.spark()
	for i in PUFFS:
		_puffs.append(_emitter(smoke, 7, 1.1, {"size": Vector2(0.1, 0.24), "grow": 3.4, "speed": Vector2(0.5, 2.3), "drag": 2.6, "gravity": -0.25, "spread": 34.0, "alpha": 0.42}))
		_chips.append(_emitter(chip, 12, 0.7, {"size": Vector2(0.008, 0.026), "grow": 1.0, "speed": Vector2(1.5, 4.8), "drag": 0.4, "gravity": -9.0, "spread": 42.0, "alpha": 1.0}))
		_sparks.append(_emitter(spark, 16, 0.32, {"size": Vector2(0.012, 0.022), "grow": 0.5, "speed": Vector2(4.0, 11.0), "drag": 1.0, "gravity": -9.0, "spread": 46.0, "alpha": 1.0, "glow": true}))
	for i in 3:
		_blasts.append(_make_blast(smoke, spark))
	var flash := FxTextures.flash()
	for i in 8:
		_flashes.append(_make_flash(flash))
	for i in TRACERS:
		_tracers.append(_make_tracer())
	_make_marks()


func _emitter(texture: Texture2D, amount: int, life: float, o: Dictionary) -> GPUParticles3D:
	var node := GPUParticles3D.new()
	node.emitting = false
	node.one_shot = true
	node.explosiveness = 0.95
	node.amount = amount
	node.lifetime = life
	node.visibility_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3(0, 0, -1)
	flow.spread = o.spread
	flow.initial_velocity_min = o.speed.x
	flow.initial_velocity_max = o.speed.y
	flow.gravity = Vector3(0, o.gravity, 0)
	flow.damping_min = o.drag
	flow.damping_max = o.drag * 1.5
	flow.scale_min = o.size.x
	flow.scale_max = o.size.y
	flow.angle_min = 0.0
	flow.angle_max = 0.0 if o.get("glow") else 360.0
	var curve := Curve.new()
	curve.max_value = maxf(1.0, o.grow)
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, o.grow))
	flow.scale_curve = CurveTexture.new()
	(flow.scale_curve as CurveTexture).curve = curve
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, o.alpha))
	fade.set_color(1, Color(1, 1, 1, 0))
	if o.alpha > 0.9:
		fade.add_point(0.75, Color(1, 1, 1, 1))
	flow.color_ramp = GradientTexture1D.new()
	(flow.color_ramp as GradientTexture1D).gradient = fade
	node.process_material = flow
	var quad := QuadMesh.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = texture
	skin.vertex_color_use_as_albedo = true
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skin.billboard_keep_scale = true
	if o.get("glow"):
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		skin.albedo_color = Color(4.0, 2.3, 0.9)
		node.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		skin.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		skin.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.size = Vector2(0.5, 6.0)
	elif o.alpha < 0.9:
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		skin.proximity_fade_enabled = Graphics.method != "gl_compatibility"
		skin.proximity_fade_distance = 0.25
	else:
		skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		skin.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	quad.material = skin
	node.draw_pass_1 = quad
	_root.add_child(node)
	return node


func _burst(pool: Array, key: String, at: Vector3, normal: Vector3, color: Color, ratio: float) -> void:
	var i: int = _next.get(key, 0)
	_next[key] = (i + 1) % pool.size()
	var node: GPUParticles3D = pool[i]
	node.global_transform = Transform3D(_face(normal), at)
	node.reset_physics_interpolation()
	(node.process_material as ParticleProcessMaterial).color = color
	node.amount_ratio = clampf(ratio * Graphics.profile().particles, 0.05, 1.0)
	node.restart()


static func _face(normal: Vector3) -> Basis:
	return Basis.looking_at(normal, Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT)


func impact(position: Vector3, normal: Vector3, surface: String) -> void:
	if normal.length_squared() < 0.5:
		normal = Vector3.UP
	var look: Array = LOOK.get(surface, LOOK.concrete)
	var tone := Color(look[0])
	var at := position + normal * 0.02
	_burst(_puffs, "puff", at, normal, tone, look[3])
	if look[2] > 0:
		_burst(_chips, "chip", at, normal, tone.darkened(0.25), look[2] / 12.0)
	if look[1] > 0:
		_burst(_sparks, "spark", at, normal, Color.WHITE, look[1] / 16.0)
	if surface not in ["flesh", "water", "glass", "grass"]:
		_mark(position, normal, tone, 0.055 if surface != "metal" else 0.032)


func blood(position: Vector3, direction: Vector3) -> void:
	_burst(_puffs, "puff", position, direction.normalized() if direction.length() > 0.1 else Vector3.UP, Color("4f0d0a"), 0.5)
	_burst(_chips, "chip", position, direction.normalized() if direction.length() > 0.1 else Vector3.UP, Color("3d0806"), 0.5)


func debris(position: Vector3, surface: String, amount: int) -> void:
	var tone := Color((LOOK.get(surface, LOOK.concrete) as Array)[0])
	for i in clampi(amount / 6, 1, 4):
		var off := Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		_burst(_chips, "chip", position + off, Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)).normalized(), tone.darkened(0.2), 1.0)
		_burst(_puffs, "puff", position + off, Vector3.UP, tone, 1.0)


#region marcas
func _make_marks() -> void:
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	var quad := QuadMesh.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = FxTextures.hole()
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 0.95
	skin.render_priority = 1
	quad.material = skin
	_marks.mesh = quad
	_marks.instance_count = MARKS
	_clear_marks()
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 200, 1000))
	_root.add_child(node)


func _clear_marks() -> void:
	for i in MARKS:
		_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -900, 0)))


func _mark(at: Vector3, normal: Vector3, tone: Color, size: float) -> void:
	var i: int = _next.get("mark", 0)
	_next["mark"] = (i + 1) % MARKS
	var basis := _face(-normal).rotated(normal, randf() * TAU).scaled(Vector3.ONE * size * randf_range(0.85, 1.35) * 2.0)
	_marks.set_instance_transform(i, Transform3D(basis, at + normal * (0.004 + i * 0.00001)))
	_marks.set_instance_color(i, tone.lightened(0.1))
#endregion


#region boca do cano
func _make_flash(texture: Texture2D) -> Dictionary:
	var node := Node3D.new()
	node.visible = false
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = texture
	skin.albedo_color = Color(5.0, 3.6, 2.2)
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.disable_fog = true
	for k in 3:
		var mesh := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.material = skin
		quad.size = Vector2(0.17, 0.17) if k == 0 else Vector2(0.09, 0.28)
		mesh.mesh = quad
		if k > 0:
			mesh.rotation = Vector3(PI * 0.5, 0, PI * 0.5 * (k - 1))
			mesh.rotation_order = EULER_ORDER_ZXY
			mesh.position.z = -0.11
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mesh)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.42)
	light.omni_range = 7.0
	light.light_energy = 3.2
	light.position.z = -0.1
	node.add_child(light)
	_root.add_child(node)
	return {"node": node, "light": light, "left": 0.0}


func muzzle(node: Node3D, weapon: WeaponData) -> void:
	if node == null or not node.is_inside_tree():
		return
	var i: int = _next.get("flash", 0)
	_next["flash"] = (i + 1) % _flashes.size()
	var flash := _flashes[i]
	var body: Node3D = flash.node
	var size := randf_range(0.75, 1.2) * (0.3 if weapon and weapon.suppressed else 1.0) * (1.45 if weapon and weapon.kind in ["shotgun", "sniper"] else 1.0)
	body.global_transform = Transform3D(node.global_basis.orthonormalized().rotated(-node.global_basis.z.normalized(), randf() * TAU).scaled(Vector3.ONE * size), node.global_position)
	body.reset_physics_interpolation()
	body.visible = true
	flash.light.light_energy = 3.2 * size
	flash.left = 0.045
	_burst(_puffs, "puff", node.global_position - node.global_basis.z.normalized() * 0.08, -node.global_basis.z.normalized(), Color(0.62, 0.62, 0.6, 0.45), 0.45)
#endregion


#region traçantes
func _make_tracer() -> Dictionary:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.012, 0.012, 1.0)
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_color = Color(4.5, 2.9, 1.5)
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	box.material = skin
	mesh.mesh = box
	mesh.visible = false
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_root.add_child(mesh)
	return {"node": mesh, "at": 0.0, "length": 0.0, "from": Vector3.ZERO, "dir": Vector3.FORWARD}


func tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 5.0:
		return
	var i: int = _next.get("tracer", 0)
	_next["tracer"] = (i + 1) % TRACERS
	var t := _tracers[i]
	t.from = from
	t.dir = (to - from) / length
	t.length = length
	t.at = 1.5


func _process(delta: float) -> void:
	for flash in _flashes:
		if flash.left > 0.0:
			flash.left -= delta
			if flash.left <= 0.0:
				flash.node.visible = false
	for t in _tracers:
		if t.length <= 0.0:
			continue
		t.at += 260.0 * delta
		var tail := 4.0
		if t.at >= t.length:
			t.length = 0.0
			t.node.visible = false
			continue
		var body: MeshInstance3D = t.node
		var size := minf(tail, t.length - t.at)
		body.visible = true
		body.global_transform = Transform3D(_face(t.dir).scaled_local(Vector3(1, 1, size)), t.from + t.dir * (t.at + size * 0.5))
	for blast in _blasts:
		if blast.left > 0.0:
			blast.left -= delta
			blast.light.light_energy = 14.0 * clampf(blast.left / 0.35, 0.0, 1.0)
#endregion


#region explosão
func _make_blast(smoke: Texture2D, spark: Texture2D) -> Dictionary:
	var fire := _emitter(smoke, 16, 0.45, {"size": Vector2(0.7, 1.5), "grow": 2.2, "speed": Vector2(2.0, 8.0), "drag": 9.0, "gravity": 1.0, "spread": 85.0, "alpha": 0.89})
	var skin := (fire.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	skin.albedo_color = Color(3.4, 1.5, 0.45)
	var cloud := _emitter(smoke, 26, 3.6, {"size": Vector2(0.8, 1.9), "grow": 3.0, "speed": Vector2(1.5, 8.5), "drag": 5.0, "gravity": 0.5, "spread": 88.0, "alpha": 0.62})
	var sparks := _emitter(spark, 40, 0.9, {"size": Vector2(0.02, 0.04), "grow": 0.5, "speed": Vector2(7.0, 20.0), "drag": 1.5, "gravity": -9.0, "spread": 88.0, "alpha": 1.0, "glow": true})
	for node: GPUParticles3D in [fire, cloud, sparks]:
		node.visibility_aabb = AABB(Vector3(-14, -14, -14), Vector3(28, 28, 28))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = 18.0
	light.light_energy = 0.0
	_root.add_child(light)
	return {"parts": [fire, cloud, sparks], "light": light, "left": 0.0}


func explosion(position: Vector3, radius: float) -> void:
	var i: int = _next.get("blast", 0)
	_next["blast"] = (i + 1) % _blasts.size()
	var blast := _blasts[i]
	var tones := [Color.WHITE, Color("5b5751"), Color.WHITE]
	for k in 3:
		var node: GPUParticles3D = blast.parts[k]
		node.global_transform = Transform3D(_face(Vector3.UP).scaled(Vector3.ONE * clampf(radius / 8.0, 0.6, 1.5)), position + Vector3.UP * 0.2)
		node.reset_physics_interpolation()
		(node.process_material as ParticleProcessMaterial).color = tones[k]
		node.restart()
	blast.light.global_position = position + Vector3.UP * 0.8
	blast.left = 0.35
	debris(position + Vector3.UP * 0.2, "concrete", 24)
#endregion


## Mostra cada efeito uma vez atrás da tela de carregamento: os shaders compilam ali.
func warmup(_parent: Node) -> void:
	_clear_marks()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at := camera.global_position - camera.global_basis.z * 4.0
	for surface: String in ["metal", "wood"]:
		impact(at, Vector3.UP, surface)
	explosion(at, 2.0)
	tracer(at, at + Vector3(20, 0, 0))
