class_name BlockWall
extends StaticBody3D
## Divisória de blocos: cada tiro tira lascas, e bloco que perde a vida cai e abre passagem para a bala.

const SIZE := Vector3(0.4, 0.2, 0.15)

var data := {}
var _multi: MultiMesh
var _life := {}
var _shapes := {}


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = 0
	set_meta("surface", "concrete")
	var cols: int = data.cols
	var rows: int = data.rows
	_multi = MultiMesh.new()
	_multi.transform_format = MultiMesh.TRANSFORM_3D
	var kit := MeshKit.new()
	kit.box(SIZE - Vector3.ONE * 0.008, Vector3(0, -SIZE.y * 0.5, 0), "concrete", {"bevel": 0.009})
	_multi.mesh = kit.to_mesh().mesh
	_multi.mesh.surface_set_material(0, Graphics.material("concrete"))
	_multi.instance_count = cols * rows
	for r in rows:
		for c in cols:
			var i := r * cols + c
			var at := Vector3((c - cols * 0.5 + 0.5) * SIZE.x + (0.2 if r % 2 else 0.0), (r + 0.5) * SIZE.y, 0)
			# A fiada de cima já perdeu alguns blocos.
			if r == rows - 1 and c % 3 == 1:
				_multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at))
				continue
			_multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
			var shape := Things.box_shape(SIZE, at)
			add_child(shape)
			_life[i] = 55.0
			_shapes[i] = shape
	var node := MultiMeshInstance3D.new()
	node.multimesh = _multi
	add_child(node)


func take_damage(info: DamageInfo) -> void:
	var local := global_transform.affine_inverse() * info.position
	for i: int in _shapes.keys():
		var gap := (_shapes[i] as CollisionShape3D).position.distance_to(local)
		var share := info.amount * (clampf(1.6 - gap, 0.0, 1.0) if info.explosive else (1.0 if gap < 0.24 else 0.0))
		if share <= 0.0:
			continue
		_life[i] -= share
		if _life[i] <= 0.0:
			_drop(i, info)


func _drop(i: int, info: DamageInfo) -> void:
	var at := (_shapes[i] as CollisionShape3D).position
	(_shapes[i] as CollisionShape3D).queue_free()
	_shapes.erase(i)
	_life.erase(i)
	_multi.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at))
	var pieces: Array = []
	for k in 4:
		pieces.append([at + Vector3(randf_range(-0.15, 0.15), randf_range(-0.06, 0.06), 0), Vector3(randf_range(0.07, 0.19), randf_range(0.06, 0.15), randf_range(0.06, 0.13))])
	Things.shatter(get_parent(), global_transform, pieces, Graphics.material("concrete", true), info.direction * 2.0, 14.0)
	Fx.debris(global_transform * at, "concrete", 6)
	# Sem apoio embaixo, o de cima também cai.
	var cols: int = data.cols
	var above := i + cols
	if _shapes.has(above) and not _shapes.has(above - 1) and not _shapes.has(above + 1):
		_drop.call_deferred(above, info)
