class_name HudRadar
extends Control
## Mapa pequeno que gira com o jogador. As paredes vêm das colisões do mapa, desenhadas uma vez só.

const SIDE := 190.0
const SCALE := 3.1             # pontos por metro
const MEMORY := 2.5

class Walls extends Control:
	var shapes: Array[PackedVector2Array] = []
	func _draw() -> void:
		for shape in shapes:
			draw_colored_polygon(shape, Color(0.93, 0.92, 0.88, 0.30))

var _walls := {}               # andar -> Walls
var _spin := Control.new()
var _heard: Array = []
var _dots: Control


func _ready() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spin.position = custom_minimum_size * 0.5
	add_child(_spin)
	_read_map()
	_dots = Control.new()
	_dots.draw.connect(_draw_dots)
	add_child(_dots)
	Events.shot_fired.connect(_on_shot)


func _on_shot(shooter: Node, weapon: WeaponData, origin: Vector3, _end: Vector3) -> void:
	var player := Game.player
	if weapon.suppressed or not is_instance_valid(player) or shooter == player or shooter.get("team") == player.team:
		return
	if origin.distance_to(player.global_position) < 70.0:
		_heard.append([origin, MEMORY])


func _read_map() -> void:
	for level: int in [0, -1]:
		_walls[level] = Walls.new()
		_spin.add_child(_walls[level])
	if Game.world == null:
		return
	for node: CollisionShape3D in Game.world.find_children("*", "CollisionShape3D", true, false):
		if not node.get_parent() is StaticBody3D or not node.get_parent().get_collision_layer_value(1):
			continue
		var box := node.shape as BoxShape3D
		if box == null or box.size.y < 0.6 or box.size.y > 13.0 or minf(box.size.x, box.size.z) > 16.0 or maxf(box.size.x, box.size.z) < 0.5:
			continue
		var bottom := node.global_position.y - box.size.y * 0.5
		if bottom > 1.2:
			continue
		var shape := PackedVector2Array()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := node.global_transform * Vector3(c.x * maxf(box.size.x, 0.25) * 0.5, 0, c.y * maxf(box.size.z, 0.25) * 0.5)
			shape.append(Vector2(p.x, p.z))
		if absf(Geometry2D.triangulate_polygon(shape).size()) >= 3:
			_walls[-1 if bottom < -1.5 else 0].shapes.append(shape)


func _process(delta: float) -> void:
	var player := Game.player as Player
	if player == null or not is_instance_valid(player):
		return
	var level := -1 if player.global_position.y < -2.0 else 0
	for key: int in _walls:
		_walls[key].visible = key == level
		_walls[key].position = -Vector2(player.global_position.x, player.global_position.z)
	_spin.rotation = player.yaw
	_spin.scale = Vector2.ONE * SCALE
	_walls[level].position = -Vector2(player.global_position.x, player.global_position.z)
	for sound: Array in _heard:
		sound[1] -= delta
	_heard = _heard.filter(func(h: Array) -> bool: return h[1] > 0.0)
	queue_redraw()
	_dots.queue_redraw()


func _to_map(at: Vector3, player: Player) -> Vector2:
	var flat := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).rotated(player.yaw) * SCALE
	return size * 0.5 + flat


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.024, 0.028, 0.55))


func _draw_dots() -> void:
	var player := Game.player as Player
	if player == null or not is_instance_valid(player):
		return
	for other in get_tree().get_nodes_in_group("combatants"):
		if other != player and other.alive and other.team == player.team:
			_dots.draw_circle(_to_map(other.global_position, player), 4.0, UiKit.ALLY, true, -1, true)
	for sound: Array in _heard:
		_dots.draw_circle(_to_map(sound[0], player), 4.5, Color(UiKit.BAD, clampf(sound[1], 0, 1)), true, -1, true)
	var goal: Variant = (get_parent().get_meta("overlay") as HudOverlay).objective if get_parent().has_meta("overlay") else null
	if goal is Vector3:
		var at := _to_map(goal, player).clamp(Vector2(8, 8), size - Vector2(8, 8))
		_dots.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -6), at + Vector2(6, 0), at + Vector2(0, 6), at + Vector2(-6, 0)]), UiKit.MARK)
	var c := size * 0.5
	_dots.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(6.5, 7), c + Vector2(0, 3.5), c + Vector2(-6.5, 7)]), UiKit.INK)
