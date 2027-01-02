class_name Steam
extends Node3D
## Vazamento de vapor contínuo.

var data := {}


func _ready() -> void:
	var node := GPUParticles3D.new()
	node.amount = 22
	node.lifetime = 2.2
	node.visibility_aabb = AABB(Vector3(-2, -3, -2), Vector3(4, 5, 4))
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3(0.2, -1, 1)
	flow.spread = 11.0
	flow.initial_velocity_min = 1.5
	flow.initial_velocity_max = 2.6
	flow.damping_min = 1.0
	flow.damping_max = 1.6
	flow.gravity = Vector3(0, 0.9, 0)
	flow.scale_min = 0.25
	flow.scale_max = 0.5
	flow.angle_max = 360.0
	var grow := Curve.new()
	grow.max_value = 4.0
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 3.4))
	flow.scale_curve = CurveTexture.new()
	(flow.scale_curve as CurveTexture).curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.8, 0.8, 0.8, 0.0))
	fade.add_point(0.15, Color(0.8, 0.8, 0.8, 0.22))
	fade.set_color(fade.get_point_count() - 1, Color(0.8, 0.8, 0.8, 0.0))
	flow.color_ramp = GradientTexture1D.new()
	(flow.color_ramp as GradientTexture1D).gradient = fade
	node.process_material = flow
	var quad := QuadMesh.new()
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = FxTextures.smoke(9, 64)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skin.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	skin.vertex_color_use_as_albedo = true
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	quad.material = skin
	node.draw_pass_1 = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
