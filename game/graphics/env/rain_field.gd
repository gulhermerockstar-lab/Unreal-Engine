class_name RainField
extends Node3D
## Chuva e respingos em volta da câmera, calculados no vértice: servem igual nos três renderizadores
## e somem debaixo de telhado pelo mapa de cobertura.

var strength := 1.0
var _drops: MultiMeshInstance3D
var _splashes: MultiMeshInstance3D


func _ready() -> void:
	top_level = true
	_drops = _field("res://graphics/shaders/rain.gdshader", Vector2(1, 1))
	_splashes = _field("res://graphics/shaders/splash.gdshader", Vector2(1, 1))
	rebuild()


func _field(shader: String, size: Vector2) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = load(shader)
	quad.material = material
	node.multimesh.mesh = quad
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return node


func rebuild() -> void:
	if _drops == null:
		return
	var p: Dictionary = Graphics.profile()
	_resize(_drops, int(p.rain * strength))
	_resize(_splashes, int(p.splash * strength))


func _resize(node: MultiMeshInstance3D, count: int) -> void:
	node.multimesh.instance_count = count
	for i in count:
		node.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	node.visible = count > 0


func set_cover(texture: Texture2D, rect: Vector4) -> void:
	for node: MultiMeshInstance3D in [_drops, _splashes]:
		var material := (node.multimesh.mesh as QuadMesh).material as ShaderMaterial
		material.set_shader_parameter("cover_tex", texture)
		material.set_shader_parameter("cover_rect", rect)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position
