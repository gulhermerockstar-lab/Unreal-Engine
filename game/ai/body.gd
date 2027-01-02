class_name BotBody
extends Node3D
## Corpo do combatente: passos, tronco que mira, mãos na arma, golpes e queda.
## Tudo é calculado em pontos (juntas) no espaço do corpo, e os ossos seguem os pontos; por isso
## serve tanto para o modelo importado quanto para o montado em código. Na queda, os mesmos pontos viram boneco de pano.

const SIDES := ["l", "r"]
const LINKS := [["pelvis", "chest"], ["chest", "neck"], ["neck", "head"], ["chest", "sh_l"], ["chest", "sh_r"], ["sh_l", "sh_r"], ["neck", "sh_l"], ["neck", "sh_r"],
	["sh_l", "el_l"], ["el_l", "ha_l"], ["sh_r", "el_r"], ["el_r", "ha_r"], ["pelvis", "hip_l"], ["pelvis", "hip_r"], ["hip_l", "hip_r"], ["hip_l", "kn_l"], ["kn_l", "ft_l"], ["hip_r", "kn_r"], ["kn_r", "ft_r"],
	["ft_l", "toe_l"], ["ft_r", "toe_r"], ["chest", "hip_l"], ["chest", "hip_r"], ["sh_l", "hip_l"], ["sh_r", "hip_r"], ["head", "sh_l"], ["head", "sh_r"]]
## Distância mínima: joelho e cotovelo não fecham para o lado errado nem atravessam o corpo.
const APART := [["hip_l", "ft_l", 0.55], ["hip_r", "ft_r", 0.55], ["sh_l", "ha_l", 0.24], ["sh_r", "ha_r", 0.24], ["kn_l", "kn_r", 0.16], ["ft_l", "ft_r", 0.16], ["head", "pelvis", 0.5], ["ha_l", "pelvis", 0.2], ["ha_r", "pelvis", 0.2]]
const THICK := {"pelvis": 0.12, "chest": 0.13, "head": 0.10, "neck": 0.07, "sh_l": 0.08, "sh_r": 0.08}

var bot: Bot
var skeleton: Skeleton3D
var gun: Node3D
var model: Node3D
var _bones := {}
var _rest := {}                 # osso -> Transform3D no espaço do corpo
var _parents := {}
var _joint := {}                # junta -> posição de repouso
var _points := {}               # juntas agora, no espaço do corpo
var _posed := {}
var _to_skeleton := Transform3D.IDENTITY
var _phase := 0.0
var _raise := 0.0
var _lower := 0.0
var _speed := Vector3.ZERO
var _twist := 0.0
var _kick := 0.0
var _flinch := Vector2.ZERO
var _flinch_speed := Vector2.ZERO
var _action := ""
var _action_time := 0.0
var _action_length := 1.0
var _hit_shapes := {}
var _dead := false
var _has_fingers := false
var _before := {}
var _lengths: Array[float] = []
var _still := 0.0
var _sleep := false
var _muzzle: Node3D
var _skip := 0
var _foot_lock := {}


func setup(owner_bot: Bot, model_id: String) -> void:
	bot = owner_bot
	model = Assets.model(model_id)
	if model == null:
		model = HumanMesh.make_body(model_id)
	else:
		_weave(model)
	model.rotation.y = PI          # os modelos olham para +Z; o jogo, para -Z
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		player.queue_free()
	var frame := Transform3D.IDENTITY
	var node: Node = skeleton
	while node != self:
		frame = (node as Node3D).transform * frame
		node = node.get_parent()
	_to_skeleton = frame.affine_inverse()
	for i in skeleton.get_bone_count():
		var bone := skeleton.get_bone_name(i)
		_bones[bone] = i
		_rest[bone] = frame * skeleton.get_bone_global_rest(i)
		_parents[bone] = skeleton.get_bone_name(skeleton.get_bone_parent(i)) if skeleton.get_bone_parent(i) >= 0 else ""
	_joint = {"pelvis": _rest.pelvis.origin, "chest": _rest.spine_03.origin, "neck": _rest.neck_01.origin, "head": _rest.head.origin}
	for s: String in SIDES:
		_joint["sh_" + s] = _rest["upperarm_" + s].origin
		_joint["el_" + s] = _rest["lowerarm_" + s].origin
		_joint["ha_" + s] = _rest["hand_" + s].origin
		_joint["hip_" + s] = _rest["thigh_" + s].origin
		_joint["kn_" + s] = _rest["calf_" + s].origin
		_joint["ft_" + s] = _rest["foot_" + s].origin
		_joint["toe_" + s] = _rest["ball_" + s].origin
	_points = _joint.duplicate()
	if _bones.has("index_01_l"):
		_has_fingers = true
		_close_hands()
	gun = WeaponCatalog.make_model(bot.weapon.id)
	add_child(gun)
	_muzzle = gun.get_node_or_null("Muzzle")
	_make_hitboxes()
	_phase = randf()
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		mesh.extra_cull_margin = 0.6


## Trama de tecido no equipamento do modelo importado (o material é de todos, muda uma vez só).
static func _weave(from: Node3D) -> void:
	for mesh: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if paint == null or paint.detail_enabled or paint.resource_name != "matte":
				continue
			paint.detail_enabled = true
			paint.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
			paint.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
			paint.detail_normal = MaterialLibrary.texture("fabric", "normal")
			paint.roughness = 0.92
			paint.metallic_specular = 0.3


## Modelos com dedos vêm de mão aberta, palma para baixo: fecha os dedos em volta da arma.
func _close_hands() -> void:
	for s: String in SIDES:
		var side: float = signf(_joint["ha_" + s].x - _joint["el_" + s].x)
		for finger: String in ["index", "middle", "ring", "pinky", "thumb"]:
			for k in 3:
				var bone := "%s_0%d_%s" % [finger, k + 1, s]
				if not _bones.has(bone):
					continue
				var angle: float = [0.95, 1.15, 0.7][k] if finger != "thumb" else [0.35, 0.35, 0.4][k]
				if finger == "index" and s == "r":
					angle *= 0.55   # perto do gatilho
				var axis := Vector3(0, 0, -side)
				if finger == "thumb":
					axis = Vector3(0, side * 0.5, -side).normalized()
				var above := (_rest[_parents[bone]] as Transform3D).basis.orthonormalized()
				var local := (above.inverse() * axis).normalized()
				var i: int = _bones[bone]
				skeleton.set_bone_pose_rotation(i, Quaternion(local, angle) * skeleton.get_bone_rest(i).basis.get_rotation_quaternion())


func _make_hitboxes() -> void:
	for spec: Array in [["head", "head", 0.125, 0.0], ["chest", "torso", 0.19, 0.46], ["hips", "torso", 0.17, 0.36],
			["thigh_l", "limb", 0.085, 0.5], ["thigh_r", "limb", 0.085, 0.5], ["calf_l", "limb", 0.07, 0.5], ["calf_r", "limb", 0.07, 0.5],
			["arm_l", "limb", 0.06, 0.34], ["arm_r", "limb", 0.06, 0.34]]:
		var area := Area3D.new()
		area.collision_layer = Layers.HITBOX
		area.collision_mask = 0
		area.monitoring = false
		area.set_meta("combatant", bot)
		area.set_meta("part", spec[1])
		var shape := CollisionShape3D.new()
		if spec[3] > 0.0:
			shape.shape = CapsuleShape3D.new()
			shape.shape.height = spec[3]
		else:
			shape.shape = SphereShape3D.new()
		shape.shape.radius = spec[2]
		area.add_child(shape)
		add_child(area)
		_hit_shapes[spec[0]] = area


func muzzle() -> Node3D:
	return _muzzle


func play(what: String, seconds: float) -> void:
	_action = what
	_action_time = 0.0
	_action_length = seconds


func kick(recoil: float) -> void:
	_kick = minf(1.0, _kick + 0.35 + recoil * 0.25)


func flinch(strength: float, direction := Vector3.ZERO) -> void:
	var local := global_basis.inverse() * direction
	if direction == Vector3.ZERO:
		local = Vector3(randf_range(-0.5, 0.5), 0, 0.4)
	_flinch_speed += Vector2(local.z, -local.x) * strength * 5.0


func tick(delta: float) -> void:
	# De longe o corpo se mexe menos vezes por segundo.
	_skip += 1
	var every := 1 if bot.viewer_distance < 45.0 else (2 if bot.viewer_distance < 80.0 else 4)
	if _skip % every != 0:
		return
	delta *= every
	_animate(delta)
	_apply()
	_place_hitboxes()


func _animate(delta: float) -> void:
	var inverse := bot.global_basis.inverse()
	_speed = _speed.lerp(inverse * Vector3(bot.velocity.x, 0, bot.velocity.z), 1.0 - exp(-9.0 * delta))
	var speed := _speed.length()
	_raise = move_toward(_raise, 1.0 if bot.gun.raised and _action != "throw" else 0.0, delta * 4.2)
	_kick = maxf(0.0, _kick - delta * 7.0)
	_flinch_speed += (-_flinch * 120.0 - _flinch_speed * 13.0) * delta
	_flinch += _flinch_speed * delta
	if _action != "":
		_action_time += delta / _action_length
		if _action_time >= 1.0:
			_action = ""
	var time := bot.hub.time + _phase * 10.0
	var crouch := bot.crouch_ratio
	var aim := inverse * bot.gun.aim_dir
	var look := inverse * bot.look_dir
	var aim_yaw := clampf(atan2(-aim.x, -aim.z), -1.25, 1.25)
	var aim_pitch := clampf(asin(clampf(aim.y, -1, 1)), -1.1, 1.1)

	# Passada: o passo cresce com a velocidade, e correndo há um instante sem apoio.
	var run := smoothstep(2.6, 4.6, speed)
	var stride := lerpf(0.62, 1.15, clampf(speed / 3.2, 0.0, 1.0)) + run * 0.75
	stride *= lerpf(1.0, 0.72, crouch)
	_phase = fposmod(_phase + speed * delta / maxf(stride * 2.0, 0.2), 1.0)
	var go := _speed / speed if speed > 0.05 else Vector3.FORWARD
	var move := smoothstep(0.05, 0.7, speed)
	var hip_drop := lerpf(0.018, 0.36, crouch) + 0.03 * run + 0.018 * move
	var bounce := absf(sin(_phase * TAU)) * lerpf(0.018, 0.055, run) * move
	var breathe := sin(time * 1.7) * 0.004 * (1.0 - move)
	var pelvis: Vector3 = _joint.pelvis + Vector3(0, -hip_drop + bounce + breathe, 0) - go * 0.02 * run
	pelvis.x += sin(_phase * TAU) * 0.018 * move + sin(time * 0.6) * 0.008 * (1.0 - move)
	pelvis.z += crouch * 0.05
	# A bacia acompanha a passada; o tronco contrabalança.
	var hip_yaw := sin(_phase * TAU) * 0.14 * move * -go.z + aim_yaw * 0.22 * _raise
	var hips := Basis.from_euler(Vector3(0, hip_yaw, cos(_phase * TAU) * 0.03 * move))
	_points.pelvis = pelvis
	for s: String in SIDES:
		_points["hip_" + s] = pelvis + hips * (_joint["hip_" + s] - _joint.pelvis)
		_leg(s, go, move, run, stride, crouch, hips)
	# Tronco: inclina com a corrida e o agachar, gira para a mira e cede aos golpes.
	var bend := -0.10 * run * clampf(-go.z, -0.4, 1.0) - 0.30 * crouch - 0.05 * _raise + _flinch.x * 0.12 + _kick * 0.025
	bend += aim_pitch * 0.42 * _raise
	var side := -go.x * 0.07 * run + _flinch.y * 0.12 - bot.motor.lean_offset.dot(bot.global_basis.x) * 0.9
	var yaw := aim_yaw * 0.62 * _raise + (-0.30 if bot.weapon.kind != "pistol" else -0.1) * _raise - hip_yaw * 0.6
	var chest := Basis.from_euler(Vector3(bend, yaw, side), EULER_ORDER_YXZ)
	_points.chest = pelvis + Basis.from_euler(Vector3(bend * 0.6, yaw * 0.4, side * 0.7), EULER_ORDER_YXZ) * (_joint.chest - _joint.pelvis)
	_points.neck = _points.chest + chest * (_joint.neck - _joint.chest)
	var look_yaw := clampf(atan2(-look.x, -look.z), -1.35, 1.35)
	var look_pitch := clampf(asin(clampf(look.y, -1, 1)), -0.8, 0.8)
	var head := Basis.from_euler(Vector3(look_pitch * 0.85 - 0.06 * _raise, look_yaw, -0.10 * _raise), EULER_ORDER_YXZ)
	_points.head = _points.neck + chest.slerp(head, 0.4) * (_joint.head - _joint.neck)
	_posed = {"chest": chest, "head": head, "hips": hips}
	for s: String in SIDES:
		var shoulder: Vector3 = _joint["sh_" + s] - _joint.chest
		# O ombro vem à frente quando a mão segura a arma.
		shoulder.z -= 0.035 if s == "l" else 0.02
		_points["sh_" + s] = _points.chest + chest * shoulder
	_hold_gun(aim_yaw, aim_pitch, chest, run, move, time)


func _leg(s: String, go: Vector3, move: float, run: float, stride: float, crouch: float, hips: Basis) -> void:
	var p := fposmod(_phase + (0.0 if s == "l" else 0.5), 1.0)
	var support := lerpf(0.58, 0.38, run)
	var base: Vector3 = _joint["ft_" + s]
	var flat := Vector3(base.x * lerpf(1.25, 1.0, move), 0, base.z)
	# Parado: um pé à frente do outro, postura de tiro.
	flat.z += (-0.13 if s == "l" else 0.12) * (1.0 - move) * lerpf(0.6, 1.7, crouch)
	flat.x += (0.03 if s == "r" else -0.02) * (1.0 - move)
	var lift := 0.0
	var along := 0.0
	var roll := 0.0
	var reach := stride * support
	if p < support:
		var t := p / support
		along = lerpf(0.5, -0.5, t) * reach
		roll = lerpf(0.22, 0.0, smoothstep(0.0, 0.25, t)) - smoothstep(0.7, 1.0, t) * 0.55
		lift = smoothstep(0.75, 1.0, t) * 0.055
	else:
		var t := (p - support) / (1.0 - support)
		var ease := smoothstep(0.0, 1.0, t)
		along = lerpf(-0.5, 0.5, ease) * reach
		lift = sin(t * PI) * lerpf(0.10, 0.27, run) + (1.0 - t) * 0.055
		roll = lerpf(-0.75, 0.22, ease) * lerpf(0.8, 1.15, run)
	var foot := flat + go * along * move + Vector3(0, base.y + lift * move, 0)
	roll *= move * clampf(-go.z * 1.2, -0.5, 1.0)
	var hip: Vector3 = _points["hip_" + s]
	var thigh: float = _joint["hip_" + s].distance_to(_joint["kn_" + s])
	var shin: float = _joint["kn_" + s].distance_to(_joint["ft_" + s])
	var out := 0.16 if s == "r" else -0.16
	var knee_way := hips * Vector3(out * (1.0 + crouch), 0.15, -1.0)
	var solved := _bend(hip, foot, thigh, shin, knee_way)
	_points["kn_" + s] = solved[0]
	_points["ft_" + s] = solved[1]
	var toe: Vector3 = _joint["toe_" + s] - base
	_points["toe_" + s] = solved[1] + Basis(Vector3.RIGHT, roll) * toe


## Junta do meio de um membro de dois ossos; devolve [junta, ponta alcançada].
static func _bend(from: Vector3, to: Vector3, a: float, b: float, way: Vector3) -> Array[Vector3]:
	var d := to - from
	var length := d.length()
	var reach := clampf(length, absf(a - b) + 0.01, (a + b) * 0.998)
	d = d / maxf(length, 0.0001)
	var cosine := clampf((a * a + reach * reach - b * b) / (2.0 * a * reach), -1.0, 1.0)
	var side := (way - d * way.dot(d)).normalized()
	return [from + d * a * cosine + side * a * sqrt(maxf(0.0, 1.0 - cosine * cosine)), from + d * reach]


func _hold_gun(aim_yaw: float, aim_pitch: float, chest: Basis, run: float, move: float, time: float) -> void:
	var pistol: bool = bot.weapon.kind == "pistol"
	var eye: Vector3 = _points.head + Vector3(0, 0.09, 0)
	var aim := Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0), EULER_ORDER_YXZ)
	# Ombro direito encostado na coronha, olho na linha de mira.
	var high: Vector3 = eye + aim * (Vector3(0.05, -0.15, -0.27) if not pistol else Vector3(0.02, -0.10, -0.50))
	high += aim * Vector3(0, _kick * 0.012, _kick * 0.035)
	var ready := Transform3D(aim * Basis.from_euler(Vector3(_kick * 0.05, 0, 0)), high)
	var sway := sin(_phase * TAU) * 0.03 * move
	var low := Transform3D(chest * Basis.from_euler(Vector3(-0.62 + run * 0.35, 0.62 + run * 0.35 + sway, 0.22)), _points.chest + chest * Vector3(0.10 + sway * 0.4, -0.17 + sin(time * 1.7) * 0.004, -0.25))
	if pistol:
		low = Transform3D(chest * Basis.from_euler(Vector3(-0.8, 0.15, 0)), _points.chest + chest * Vector3(0.07, -0.20, -0.30))
	var pose := low.interpolate_with(ready, smoothstep(0.0, 1.0, _raise))
	var left_goal := Vector3.INF
	var left_mix := 0.0
	var t := _action_time
	if _action == "reload":
		var deep := smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.88, 1.0, t))
		pose = pose.interpolate_with(Transform3D(chest * Basis.from_euler(Vector3(0.25, 0.35, -0.5)), _points.chest + chest * Vector3(0.10, -0.10, -0.28)), deep)
		var belt: Vector3 = _points.pelvis + chest * Vector3(-0.15, 0.10, -0.12)
		var mag := pose * (gun.get_node("MagHand") as Node3D).position
		var phase := smoothstep(0.18, 0.36, t) - smoothstep(0.46, 0.64, t)
		left_goal = mag.lerp(belt, phase)
		left_mix = deep
		if gun.has_node("mag"):
			(gun.get_node("mag") as Node3D).visible = not (t > 0.3 and t < 0.5)
	elif gun.has_node("mag"):
		(gun.get_node("mag") as Node3D).visible = true
	if _action == "throw":
		pose = pose.interpolate_with(low, smoothstep(0.0, 0.15, t))
		var back: Vector3 = _points.chest + chest * Vector3(-0.30, 0.30, 0.25)
		var front: Vector3 = _points.chest + chest * Vector3(-0.16, 0.26, -0.55)
		left_goal = back.lerp(front, smoothstep(0.42, 0.58, t))
		left_mix = smoothstep(0.05, 0.3, t) * (1.0 - smoothstep(0.75, 1.0, t))
	gun.transform = pose
	var upper: float = _joint.sh_r.distance_to(_joint.el_r)
	var fore: float = _joint.el_r.distance_to(_joint.ha_r)
	var right := pose * Vector3(0.012, -0.045, 0.075)
	var solved := _bend(_points.sh_r, right, upper, fore, chest * Vector3(0.75, -1.0, 0.35))
	_points.el_r = solved[0]
	_points.ha_r = solved[1]
	var grip := (gun.get_node("GripL") as Node3D).position + (Vector3(-0.02, -0.055, 0.05) if not pistol else Vector3(-0.02, -0.03, 0.07))
	var left := pose * grip
	if left_goal != Vector3.INF:
		left = left.lerp(left_goal, left_mix)
	solved = _bend(_points.sh_l, left, upper, fore, chest * Vector3(-0.7, -1.0, 0.1))
	_points.el_l = solved[0]
	_points.ha_l = solved[1]
	_posed.hand_r = [pose.basis * Vector3(-0.02, 0.10, -0.9), pose.basis * Vector3(-1, 0, 0)]
	_posed.hand_l = [pose.basis * (Vector3(0.45, 0.45, -0.75) if left_mix < 0.5 else Vector3(0.3, 0.8, -0.4)), pose.basis * Vector3(0.3, 1, 0)]


# --- Dos pontos para os ossos ---

static func _turn(from: Vector3, to: Vector3) -> Basis:
	var a := from.normalized()
	var b := to.normalized()
	var axis := a.cross(b)
	if axis.length_squared() < 1e-9:
		return Basis.IDENTITY
	return Basis(axis.normalized(), a.angle_to(b))


func _apply() -> void:
	var made := {}
	var p := _points
	var hips := _frame(p.hip_r - p.hip_l, p.chest - p.pelvis, _joint.hip_r - _joint.hip_l, _joint.chest - _joint.pelvis)
	var chest := _frame(p.sh_r - p.sh_l, p.neck - p.chest, _joint.sh_r - _joint.sh_l, _joint.neck - _joint.chest)
	var head: Basis = _posed.head if not _dead else chest.slerp(_turn(_joint.head - _joint.neck, p.head - p.neck) * chest, 0.5)
	if not _dead:
		chest = _posed.chest
	made.pelvis = Transform3D(hips * _rest.pelvis.basis, p.pelvis)
	# A coluna faz uma curva suave entre a bacia e o peito.
	var span: float = _joint.chest.y - _joint.pelvis.y
	for bone: String in ["spine_01", "spine_02"]:
		var t: float = (_rest[bone].origin.y - _joint.pelvis.y) / span
		var bend := hips.orthonormalized().slerp(chest.orthonormalized(), t)
		var along: Vector3 = (p.pelvis as Vector3).lerp(p.chest, t)
		made[bone] = Transform3D(bend * _rest[bone].basis, along + bend * Vector3(0, 0, _rest[bone].origin.z - lerpf(_joint.pelvis.z, _joint.chest.z, t)))
	made.spine_03 = Transform3D(chest * _rest.spine_03.basis, p.chest)
	made.neck_01 = Transform3D(chest.orthonormalized().slerp(head.orthonormalized(), 0.35) * _rest.neck_01.basis, p.neck)
	made.head = Transform3D(head * _rest.head.basis, p.head)
	for s: String in SIDES:
		_limb(made, "upperarm_" + s, chest, "sh_" + s, "el_" + s)
		_limb(made, "lowerarm_" + s, chest, "el_" + s, "ha_" + s)
		var hand: Basis = made["lowerarm_" + s].basis * _rest["lowerarm_" + s].basis.inverse()
		if not _dead and _posed.has("hand_" + s):
			var want: Array = _posed["hand_" + s]
			var reach: Vector3 = (_joint["ha_" + s] - _joint["el_" + s]).normalized()
			var back: Vector3 = -want[1] if _has_fingers else want[1]
			hand = _frame(want[0], back, reach, reach.cross(Vector3(0, 0, -1)) * (1.0 if s == "r" else -1.0))
		made["hand_" + s] = Transform3D(hand * _rest["hand_" + s].basis, p["ha_" + s])
		_limb(made, "thigh_" + s, hips, "hip_" + s, "kn_" + s)
		_limb(made, "calf_" + s, hips, "kn_" + s, "ft_" + s)
		var foot := _turn(hips * (_joint["toe_" + s] - _joint["ft_" + s]), p["toe_" + s] - p["ft_" + s]) * hips
		made["foot_" + s] = Transform3D(foot * _rest["foot_" + s].basis, p["ft_" + s])
	for bone: String in made:
		var above := _parents[bone] as String
		var global: Transform3D = _to_skeleton * (made[bone] as Transform3D)
		var local := global
		if above != "":
			# Ossos entre dois pontos (clavículas, torções) seguem o pai em repouso.
			local = _global_of(above, made).affine_inverse() * global
		var i: int = _bones[bone]
		skeleton.set_bone_pose_position(i, local.origin)
		skeleton.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())


func _global_of(bone: String, made: Dictionary) -> Transform3D:
	if made.has(bone):
		return _to_skeleton * (made[bone] as Transform3D)
	var i: int = _bones[bone]
	var rest := skeleton.get_bone_rest(i)
	var above := _parents[bone] as String
	return _global_of(above, made) * rest if above != "" else rest


## Rotação que leva o par de eixos de repouso ao par atual.
static func _frame(x: Vector3, y: Vector3, rest_x: Vector3, rest_y: Vector3) -> Basis:
	var make := func(a: Vector3, b: Vector3) -> Basis:
		var u := a.normalized()
		var w := u.cross(b).normalized()
		return Basis(u, w.cross(u), w)
	return (make.call(x, y) as Basis) * (make.call(rest_x, rest_y) as Basis).transposed()


func _limb(made: Dictionary, bone: String, base: Basis, from: String, to: String) -> void:
	var rest_dir: Vector3 = _joint[to] - _joint[from]
	var now: Vector3 = _points[to] - _points[from]
	made[bone] = Transform3D(_turn(base * rest_dir, now) * base * _rest[bone].basis, _points[from])


func _place_hitboxes() -> void:
	if _hit_shapes.is_empty():
		return  # morreu no meio deste mesmo quadro
	var p := _points
	(_hit_shapes.head as Node3D).position = p.head + Vector3(0, 0.08, 0)
	_stretch("chest", p.neck, (p.chest as Vector3).lerp(p.pelvis, 0.5))
	_stretch("hips", (p.chest as Vector3).lerp(p.pelvis, 0.6), p.pelvis - Vector3(0, 0.05, 0))
	for s: String in SIDES:
		_stretch("thigh_" + s, p["hip_" + s], p["kn_" + s])
		_stretch("calf_" + s, p["kn_" + s], p["ft_" + s])
		_stretch("arm_" + s, p["sh_" + s], p["el_" + s])


func _stretch(id: String, a: Vector3, b: Vector3) -> void:
	var up := (a - b).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	(_hit_shapes[id] as Node3D).transform = Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5)


# --- Queda ---

func die(info: DamageInfo, velocity: Vector3) -> void:
	_dead = true
	for area: Area3D in _hit_shapes.values():
		area.queue_free()
	_hit_shapes.clear()
	_lengths.clear()
	for link: Array in LINKS:
		_lengths.append(_points[link[0]].distance_to(_points[link[1]]))
	# Os pontos passam a viver no mundo; o nó fica parado.
	top_level = true
	var here := global_transform
	for key: String in _points:
		_points[key] = here * (_points[key] as Vector3)
	var push := info.direction * clampf(info.impulse * 0.55, 0.8, 7.0)
	if info.explosive:
		push += Vector3.UP * 2.2
	for key: String in _points:
		var near := clampf(1.0 - (_points[key] as Vector3).distance_to(info.position) / 0.8, 0.12, 1.0)
		var speed := velocity * 0.9 + push * (1.0 if info.explosive else near)
		_before[key] = _points[key] - speed / 60.0
	_drop_gun(velocity + push * 0.3)


func _drop_gun(speed: Vector3) -> void:
	var at := gun.global_transform
	var body := RigidBody3D.new()
	body.collision_layer = Layers.DEBRIS
	body.collision_mask = Layers.WORLD | Layers.PROPS
	body.mass = 3.0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.06, 0.16, 0.66) if bot.weapon.kind != "pistol" else Vector3(0.04, 0.14, 0.2)
	shape.position = Vector3(0, 0.04, -0.14) if bot.weapon.kind != "pistol" else Vector3(0, 0, -0.05)
	body.add_child(shape)
	gun.get_parent().remove_child(gun)
	body.add_child(gun)
	gun.transform = Transform3D.IDENTITY
	body.top_level = true
	add_child(body)
	body.global_transform = at
	body.linear_velocity = speed * 0.6 + Vector3.UP * 0.6
	body.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-3, 3), randf_range(-4, 4))


func _physics_process(delta: float) -> void:
	if not _dead or _sleep:
		return
	var space := get_world_3d().direct_space_state
	var moved := 0.0
	var step := Vector3.DOWN * 9.8 * delta * delta
	for key: String in _points:
		var now: Vector3 = _points[key]
		var flow: Vector3 = (now - _before[key]).limit_length(0.25) * 0.988
		_before[key] = now
		_points[key] = now + flow + step
		moved = maxf(moved, flow.length())
	for round in 6:
		for i in LINKS.size():
			_pull(LINKS[i][0], LINKS[i][1], _lengths[i], false)
		for rule: Array in APART:
			_pull(rule[0], rule[1], rule[2], true)
	# Chão e paredes: cada ponto é uma bolinha.
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = Layers.WORLD
	for key: String in _points:
		var thick: float = THICK.get(key, 0.055)
		var now: Vector3 = _points[key]
		var old: Vector3 = _before[key]
		query.from = Vector3(old.x, old.y + 0.25, old.z)
		query.to = now - Vector3.UP * thick
		var hit := space.intersect_ray(query)
		if hit:
			var normal: Vector3 = hit.normal
			var fixed: Vector3 = hit.position + normal * thick
			if normal.y > 0.6:
				fixed = Vector3(now.x, maxf(now.y, hit.position.y + thick), now.z)
				# Atrito com o chão
				_before[key] = Vector3(lerpf(old.x, now.x, 0.42), fixed.y, lerpf(old.z, now.z, 0.42))
			else:
				_before[key] = fixed
			_points[key] = fixed
	_still = _still + delta if moved < 0.004 else 0.0
	if _still > 0.7:
		_sleep = true
	# O nó acompanha o corpo, para a luz e o descarte de câmera acertarem.
	global_transform = Transform3D(Basis.IDENTITY, (_points.pelvis as Vector3))
	reset_physics_interpolation()
	var world := _points
	_points = {}
	for key: String in world:
		_points[key] = (world[key] as Vector3) - global_position
	_apply()
	_points = world


func _pull(a: String, b: String, length: float, only_near: bool) -> void:
	var d: Vector3 = _points[b] - _points[a]
	var now := d.length()
	if now < 0.0001 or only_near and now > length:
		return
	var fix := d * (now - length) / now * 0.5
	_points[a] += fix
	_points[b] -= fix
