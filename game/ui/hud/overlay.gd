class_name HudOverlay
extends Control
## O que é desenhado direto na tela: retículo, acerto, direção do dano, marcadores no mundo e luneta.

var objective: Variant = null
var _hit := 0.0
var _hit_kill := false
var _hit_head := false
var _wounds: Array = []        # [posição de quem atirou, tempo restante]
var _clock := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.hit_marker.connect(func(head: bool, kill: bool) -> void:
		_hit = 1.0
		_hit_kill = kill
		_hit_head = head
		Sfx.play("kill" if kill else ("hit_head" if head else "hit"), -5.0))
	Events.player_damaged.connect(func(info: DamageInfo) -> void:
		var from := info.position - info.direction * 6.0
		if info.source is Node3D and is_instance_valid(info.source):
			from = (info.source as Node3D).global_position
		_wounds.append([from, 1.6]))
	Events.objective_changed.connect(func(_text: String, at: Variant) -> void: objective = at)


func _process(delta: float) -> void:
	_clock += delta
	_hit = maxf(0.0, _hit - delta * 3.4)
	for wound: Array in _wounds:
		wound[1] -= delta
	_wounds = _wounds.filter(func(w: Array) -> bool: return w[1] > 0.0)
	queue_redraw()


func _draw() -> void:
	var player := Game.player as Player
	var camera := get_viewport().get_camera_3d()
	if player == null or camera == null or not is_instance_valid(player):
		return
	var middle := size * 0.5
	var alpha := float(Settings.value("hud_opacity"))
	if player.scoped:
		_scope(middle, player)
	elif player.alive and Settings.value("crosshair") and not Settings.value("bodycam"):
		_cross(middle, player, camera, alpha)
	if _hit > 0.0:
		var tone := UiKit.BAD if _hit_kill else (UiKit.MARK if _hit_head else UiKit.INK)
		var gap := 9.0 + (1.0 - _hit) * 7.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(middle + d * gap, middle + d * (gap + 11.0), Color(tone, _hit), 3.0 if _hit_kill else 2.2, true)
	for wound: Array in _wounds:
		var flat := (wound[0] as Vector3) - camera.global_position
		var local := Basis(Vector3.UP, player.yaw).inverse() * flat
		var angle := atan2(local.x, -local.z) - PI * 0.5
		var strong := clampf(wound[1], 0.0, 1.0)
		draw_arc(middle, 190.0, angle - 0.24, angle + 0.24, 20, Color(UiKit.BAD, strong * 0.85), 7.0, true)
	if objective is Vector3:
		_marker(camera, objective, alpha)
	if Game.mode and Game.mode.has_method("markers"):
		for mark: Dictionary in Game.mode.markers():
			_friend(camera, mark, alpha)


func _cross(middle: Vector2, player: Player, camera: Camera3D, alpha: float) -> void:
	var view := player.view
	var fade := (1.0 - smoothstep(0.35, 0.85, view.ads)) * alpha
	if fade <= 0.01 or view._run > 0.6:
		return
	var gun := view.data()
	# O retículo mostra o cone de verdade para a abertura atual.
	var spread := gun.spread_hip + Vector2(player.velocity.x, player.velocity.z).length() * 0.16 + view._heat * 0.5
	if not player.is_on_floor():
		spread += 2.5
	var gap := maxf(5.0, tan(deg_to_rad(spread)) / tan(deg_to_rad(camera.fov * 0.5)) * size.y * 0.5 * 0.75)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(middle + d * gap, middle + d * (gap + 11.0), Color(0, 0, 0, 0.5 * fade), 4.0)
		draw_line(middle + d * gap, middle + d * (gap + 11.0), Color(UiKit.INK, 0.9 * fade), 2.0)
	draw_circle(middle, 1.6, Color(UiKit.INK, 0.9 * fade))


func _scope(middle: Vector2, player: Player) -> void:
	# A borda da luneta escapa um pouco para o lado quando se vira rápido.
	var at := middle + Vector2(-player.view._sway.x, player.view._sway.y) * 620.0
	var r := size.y * 0.455
	var big := size.length()
	draw_arc(at, r + big * 0.5, 0, TAU, 96, Color.BLACK, big)
	for i in 14:
		draw_arc(at, r - i * 3.0, 0, TAU, 96, Color(0, 0, 0, 0.5 * pow(1.0 - i / 14.0, 1.6)), 3.4, true)
	var ink := Color(0.02, 0.02, 0.02, 0.95)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN]:
		draw_line(at + d * r * 0.30, at + d * r, ink, 5.0)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		draw_line(at + d * 5.0, at + d * r * (0.30 if d != Vector2.UP else 0.96), ink, 1.3, true)
		for k in range(1, 5):
			var side := d.orthogonal()
			draw_line(at + d * r * 0.06 * k - side * 5.0, at + d * r * 0.06 * k + side * 5.0, ink, 1.3, true)
	draw_circle(at, 1.7, Color(0.85, 0.16, 0.08))


func _edge(camera: Camera3D, at: Vector3, border: float) -> Array:
	var behind := camera.is_position_behind(at)
	var spot := camera.unproject_position(at)
	var middle := size * 0.5
	if behind:
		spot = middle - (spot - middle)
		spot = middle + (spot - middle).normalized() * size.length()
	var inside := Rect2(Vector2(border, border), size - Vector2(border, border) * 2.0)
	var out := not inside.has_point(spot)
	if out:
		var d := spot - middle
		var fit := minf((inside.size.x * 0.5) / maxf(absf(d.x), 0.01), (inside.size.y * 0.5) / maxf(absf(d.y), 0.01))
		spot = middle + d * fit
	return [spot, out]


func _marker(camera: Camera3D, at: Vector3, alpha: float) -> void:
	var found := _edge(camera, at + Vector3.UP * 1.4, 120.0)
	var spot: Vector2 = found[0]
	var pulse := 1.0 + sin(_clock * 3.0) * 0.06
	var r := 11.0 * pulse
	var shape := PackedVector2Array([spot + Vector2(0, -r), spot + Vector2(r, 0), spot + Vector2(0, r), spot + Vector2(-r, 0)])
	draw_colored_polygon(shape, Color(UiKit.MARK, 0.92 * alpha))
	draw_polyline(shape + PackedVector2Array([shape[0]]), Color(0, 0, 0, 0.6 * alpha), 2.0, true)
	var words := "%d m" % roundi(camera.global_position.distance_to(at))
	var face := UiKit.font(600, true)
	var wide := face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string_outline(face, spot + Vector2(-wide * 0.5, 36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.6 * alpha))
	draw_string(face, spot + Vector2(-wide * 0.5, 36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(UiKit.INK, alpha))


func _friend(camera: Camera3D, mark: Dictionary, alpha: float) -> void:
	if camera.is_position_behind(mark.at):
		return
	var spot := camera.unproject_position(mark.at)
	var fade := clampf(1.3 - camera.global_position.distance_to(mark.at) / 60.0, 0.25, 1.0) * alpha
	var face := UiKit.font(600, true)
	var wide := face.get_string_size(mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	draw_string_outline(face, spot + Vector2(-wide * 0.5, 0), mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 4, Color(0, 0, 0, 0.55 * fade))
	draw_string(face, spot + Vector2(-wide * 0.5, 0), mark.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(UiKit.ALLY, fade))
