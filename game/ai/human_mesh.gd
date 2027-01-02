class_name HumanMesh
extends ModelKit
## Combatente montado em código, com pele presa ao esqueleto: farda, colete, capacete, máscara e botas.
## Usa os mesmos nomes de osso dos personagens do Pagespool, e a frente fica em +Z.

const BONES := [
	["pelvis", "", Vector3(0, 0.95, 0)], ["spine_01", "pelvis", Vector3(0, 1.05, -0.005)], ["spine_02", "spine_01", Vector3(0, 1.18, -0.01)],
	["spine_03", "spine_02", Vector3(0, 1.32, -0.015)], ["neck_01", "spine_03", Vector3(0, 1.495, -0.02)], ["head", "neck_01", Vector3(0, 1.585, 0.0)],
	["upperarm_l", "spine_03", Vector3(0.185, 1.435, -0.015)], ["lowerarm_l", "upperarm_l", Vector3(0.375, 1.235, -0.02)], ["hand_l", "lowerarm_l", Vector3(0.545, 1.055, 0.0)],
	["upperarm_r", "spine_03", Vector3(-0.185, 1.435, -0.015)], ["lowerarm_r", "upperarm_r", Vector3(-0.375, 1.235, -0.02)], ["hand_r", "lowerarm_r", Vector3(-0.545, 1.055, 0.0)],
	["thigh_l", "pelvis", Vector3(0.095, 0.915, 0)], ["calf_l", "thigh_l", Vector3(0.11, 0.495, 0.012)], ["foot_l", "calf_l", Vector3(0.12, 0.085, -0.02)], ["ball_l", "foot_l", Vector3(0.13, 0.03, 0.12)],
	["thigh_r", "pelvis", Vector3(-0.095, 0.915, 0)], ["calf_r", "thigh_r", Vector3(-0.11, 0.495, 0.012)], ["foot_r", "calf_r", Vector3(-0.12, 0.085, -0.02)], ["ball_r", "foot_r", Vector3(-0.13, 0.03, 0.12)],
]
const LOOKS := {
	"hostile_rifleman": {"cloth": "4a4a3c", "pants": "3a3b36", "vest": "2c2c26", "gear": "3b3626", "helmet": "", "mask": "1f2020", "skin": "9a7358", "bulk": 1.0},
	"hostile_heavy": {"cloth": "33363a", "pants": "2b2d30", "vest": "1f2124", "gear": "27292b", "helmet": "2a2c2e", "mask": "151617", "skin": "8c674f", "bulk": 1.13},
	"friendly_operator": {"cloth": "59604d", "pants": "4d5443", "vest": "6a5f47", "gear": "574c37", "helmet": "665c46", "mask": "", "skin": "a87d61", "bulk": 1.03},
}

static var _cache := {}

var look := {}
var _ranges: Array = []         # [do vértice, até, função de pesos]
var _ids := {}


static func make_body(id: String) -> Node3D:
	if not LOOKS.has(id):
		id = "hostile_rifleman"
	if not _cache.has(id):
		var kit := HumanMesh.new()
		kit.look = LOOKS[id]
		_cache[id] = kit._skinned()
	var made: Array = _cache[id]
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	for bone: Array in BONES:
		var i := skeleton.add_bone(bone[0])
		var at: Vector3 = bone[2]
		if bone[1] != "":
			var parent := skeleton.find_bone(bone[1])
			skeleton.set_bone_parent(i, parent)
			at -= BONES[parent][2]
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
		skeleton.set_bone_pose_position(i, at)
	var mesh := MeshInstance3D.new()
	mesh.mesh = made[0]
	mesh.skin = made[1]
	mesh.set_surface_override_material(0, WeaponMaterials.get_material("solid", 0, false))
	skeleton.add_child(mesh)
	mesh.skeleton = NodePath("..")
	var root := Node3D.new()
	root.add_child(skeleton)
	return root


func _skinned() -> Array:
	for i in BONES.size():
		_ids[BONES[i][0]] = i
	make()
	var g := _raw
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for span: Array in _ranges:
		for i in range(span[0], span[1]):
			var v: Vector3 = g.v[i]
			var bones := PackedInt32Array([0, 0, 0, 0])
			var weights := PackedFloat32Array([1, 0, 0, 0])
			var list: Array = span[2].call(v)
			var total := 0.0
			for k in mini(4, list.size()):
				bones[k] = _ids[list[k][0]]
				weights[k] = list[k][1]
				total += list[k][1]
			for k in 4:
				weights[k] /= maxf(total, 0.0001)
			tool.set_normal(g.n[i])
			tool.set_color(g.c[i])
			tool.set_uv(g.uv[i])
			tool.set_uv2(g.uv2[i])
			tool.set_bones(bones)
			tool.set_weights(weights)
			tool.add_vertex(v)
	tool.index()
	var skin := Skin.new()
	for bone: Array in BONES:
		skin.add_named_bind(bone[0], Transform3D(Basis.IDENTITY, -(bone[2] as Vector3)))
	root.free()
	var levels := ImporterMesh.from_mesh(tool.commit())
	levels.generate_lods(60.0, 60.0, [])
	return [levels.get_mesh(), skin]


var _raw := {}


func _finish(p: Dictionary) -> void:
	_raw = p.groups.solid


## Tudo que "body" desenhar fica preso pelos pesos de "weigh".
func bind(weigh: Callable, body: Callable) -> void:
	var from: int = _part.groups.solid.v.size() if _part.groups.has("solid") else 0
	body.call()
	_ranges.append([from, _part.groups.solid.v.size(), weigh])


func stiff(bone: String) -> Callable:
	return func(_v: Vector3) -> Array: return [[bone, 1.0]]


func at_bone(bone: String) -> Vector3:
	return BONES[_ids[bone]][2]


func ring(c: Vector3, u: Vector3, v: Vector3, a: float, b: float, n := 18, wrinkle := 0.0, seed_value := 0.0) -> Array:
	var points: Array = []
	for i in n:
		var t := TAU * i / n
		var r := 1.0 + wrinkle * (sin(t * 3.0 + seed_value) * 0.6 + sin(t * 5.0 - seed_value * 1.7) * 0.4)
		points.append(c + (u * cos(t) * a + v * sin(t) * b) * r)
	return points


func blob(c: Vector3, size: Vector3, color: String, n := 14) -> void:
	var rings: Array = []
	for i in 11:
		var t := PI * (i + 0.02) / 10.04
		rings.append(ring(c + Vector3(0, -cos(t) * size.y, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), sin(t) * size.z, sin(t) * size.x, n))
	loft(rings, color)


## Membro de tecido que dobra na junta do meio. Raios em [posição 0..2, raio].
func limb(a: String, b: String, c: String, radii: Array, color: String, root_bone: String, end := 2.0) -> void:
	var pa := at_bone(a)
	var pb := at_bone(b)
	var pc := at_bone(c)
	var where := func(t: float) -> Vector3: return pa.lerp(pb, t) if t <= 1.0 else pb.lerp(pc, t - 1.0)
	var weigh := func(v: Vector3) -> Array:
		var along := (pb - pa).normalized()
		var t := (v - pa).dot(along) / pa.distance_to(pb)
		if t > 0.8:
			var later := (pc - pb).normalized()
			t = maxf(t if t < 1.0 else 0.0, 1.0 + (v - pb).dot(later) / pb.distance_to(pc))
		var bend := smoothstep(0.82, 1.18, t)
		var hip := 1.0 - smoothstep(-0.18, 0.16, t)
		return [[a, (1.0 - bend) * (1.0 - hip)], [b, bend], [root_bone, hip]]
	bind(weigh, func() -> void:
		var rings: Array = []
		var n := 30
		for i in n + 1:
			var t := lerpf(-0.10, end, float(i) / n)
			var r: float = radii[-1][1]
			for k in radii.size() - 1:
				if t >= radii[k][0] and t <= radii[k + 1][0]:
					r = lerpf(radii[k][1], radii[k + 1][1], smoothstep(radii[k][0], radii[k + 1][0], t))
					break
			if t < radii[0][0]:
				r = radii[0][1]
			var p: Vector3 = where.call(t)
			var d := ((where.call(t + 0.06) as Vector3) - (where.call(t - 0.06) as Vector3)).normalized()
			var u := Vector3(0, 0, 1).cross(d).normalized()
			var v := d.cross(u).normalized()
			# Dobras do tecido, mais fundas atrás do joelho e do cotovelo.
			var fold := 0.03 + 0.045 * exp(-pow((t - 1.0) * 5.0, 2.0)) + 0.05 * exp(-pow((t - end) * 6.0, 2.0))
			r *= 1.0 + 0.03 * sin(t * 31.0) + 0.02 * sin(t * 53.0 + 1.0)
			rings.append(ring(p, u, v, r, r * 1.05, 16, fold, t * 11.0))
		loft(rings, color))


func build() -> void:
	var bulk: float = look.bulk
	var cloth := "#%s|0.92|1.0" % look.cloth
	var pants := "#%s|0.94|1.0" % look.pants
	var vest := "#%s|0.88|1.0" % look.vest
	var gear := "#%s|0.86|1.0" % look.gear
	var skin := "#%s|0.62|0.3" % look.skin
	var boot := "#1d1a17|0.55|0.6"
	var dark := "#17181a|0.6|0.8"
	# Tronco: a cintura pesa na bacia, o peito na última vértebra.
	var torso := func(v: Vector3) -> Array:
		var y := v.y
		return [["pelvis", 1.0 - smoothstep(0.94, 1.07, y)], ["spine_01", smoothstep(0.94, 1.07, y) * (1.0 - smoothstep(1.07, 1.2, y))],
			["spine_02", smoothstep(1.07, 1.2, y) * (1.0 - smoothstep(1.2, 1.34, y))], ["spine_03", smoothstep(1.2, 1.34, y)]]
	bind(torso, func() -> void:
		var rings: Array = []
		var shape := [[0.84, 0.10, 0.085], [0.88, 0.158, 0.118], [0.95, 0.168, 0.122], [1.03, 0.153, 0.108], [1.12, 0.150, 0.108], [1.22, 0.163, 0.118], [1.32, 0.178, 0.124], [1.40, 0.180, 0.116], [1.455, 0.150, 0.098], [1.49, 0.088, 0.076], [1.52, 0.064, 0.064]]
		for s in 27:
			var k := s / 26.0 * (shape.size() - 1)
			var i := mini(int(k), shape.size() - 2)
			var f := k - i
			var y := lerpf(shape[i][0], shape[i + 1][0], f)
			rings.append(ring(Vector3(0, y, -0.012), Vector3(1, 0, 0), Vector3(0, 0, -1), lerpf(shape[i][1], shape[i + 1][1], f) * bulk, lerpf(shape[i][2], shape[i + 1][2], f) * bulk, 26, 0.012 + (0.03 if y < 1.1 else 0.0), y * 40.0))
		loft(rings, cloth))
	for s: String in ["l", "r"]:
		limb("thigh_" + s, "calf_" + s, "foot_" + s, [[-0.1, 0.088], [0.2, 0.094], [0.85, 0.068], [1.05, 0.066], [1.35, 0.066], [1.8, 0.056], [1.95, 0.06]], pants, "pelvis", 1.84)
		limb("upperarm_" + s, "lowerarm_" + s, "hand_" + s, [[-0.1, 0.068], [0.15, 0.064], [0.9, 0.051], [1.1, 0.052], [1.5, 0.046], [1.95, 0.036]], cloth, "spine_03", 1.9)
		_boot(s, boot)
		_knee(s, dark)
		_glove(s, dark)
	# Cinto e bolsos da perna
	bind(stiff("pelvis"), func() -> void:
		var belt: Array = []
		for k in 4:
			belt.append(ring(Vector3(0, 0.985 + [0.0, 0.004, 0.042, 0.046][k], -0.012), Vector3(1, 0, 0), Vector3(0, 0, -1), (0.166 + [0.0, 0.008, 0.008, 0.0][k]) * bulk, (0.120 + [0.0, 0.008, 0.008, 0.0][k]) * bulk, 24))
		loft(belt, gear)
		box(Vector3(0.05, 0.036, 0.012), Vector3(0, 0.99, 0.123 * bulk), dark, {"bevel": 0.003})
		for x: float in [-0.13, 0.13]:
			box(Vector3(0.07, 0.11, 0.05), Vector3(x * bulk, 0.91, -0.11), gear, {"bevel": 0.012}))
	bind(stiff("thigh_r"), func() -> void:
		box(Vector3(0.045, 0.17, 0.08), Vector3(-0.19 * bulk, 0.68, 0.01), gear, {"bevel": 0.012})
		box(Vector3(0.03, 0.07, 0.05), Vector3(-0.20 * bulk, 0.83, 0.0), dark, {"bevel": 0.008}))
	bind(stiff("thigh_l"), func() -> void:
		box(Vector3(0.045, 0.16, 0.12), Vector3(0.19 * bulk, 0.64, 0.01), pants, {"bevel": 0.014}))
	_vest(vest, gear, dark, bulk)
	_head(skin, vest, dark)


func _boot(s: String, color: String) -> void:
	var foot := at_bone("foot_" + s)
	var turn := 0.1 if s == "l" else -0.1
	var out := Vector3(sin(turn), 0, cos(turn))
	var side := out.cross(Vector3.UP)
	var weigh := func(v: Vector3) -> Array:
		var t := smoothstep(0.10, 0.15, (v - foot).dot(out))
		return [["foot_" + s, 1.0 - t], ["ball_" + s, t]]
	bind(weigh, func() -> void:
		var shaft: Array = []
		for i in 8:
			var t := i / 7.0
			shaft.append(ring(foot + Vector3(0, lerpf(-0.03, 0.17, t), lerpf(0.004, -0.006, t)), side, out, lerpf(0.043, 0.060, t), lerpf(0.055, 0.064, t), 18, 0.02, t * 9.0))
		loft(shaft, color)
		var last: Array = []
		for i in 13:
			var t := i / 12.0
			var z := lerpf(-0.075, 0.205, t)
			var wide := 0.036 + 0.014 * sin(clampf(t * 1.25, 0.0, 1.0) * PI * 0.72) + 0.002
			var high := lerpf(0.060, 0.030, smoothstep(0.35, 0.9, t))
			if i == 0 or i == 12:
				wide *= 0.72
				high *= 0.72
			last.append(ring(Vector3(foot.x, 0.024 + high, foot.z) + out * z, side, Vector3.UP, wide, high, 16))
		loft(last, color)
		# Solado de borracha
		at(Vector3(foot.x, 0.0, foot.z) + out * 0.064, Vector3(0, rad_to_deg(turn), 0), func() -> void:
			box(Vector3(0.094, 0.026, 0.272), Vector3.ZERO, "#0f0f0f|0.9|1.0", {"bevel": 0.01}))
		for k in 5:
			at(Vector3(foot.x, 0.098 + k * 0.022, foot.z) + out * (0.094 - k * 0.017), Vector3(-38, rad_to_deg(turn), 0), func() -> void:
				box(Vector3(0.052, 0.005, 0.006), Vector3.ZERO, "#2e2a25|0.9|1.0")))


func _knee(s: String, color: String) -> void:
	var knee := at_bone("calf_" + s)
	bind(func(_v: Vector3) -> Array: return [["calf_" + s, 0.6], ["thigh_" + s, 0.4]], func() -> void:
		blob(knee + Vector3(0, -0.01, 0.045), Vector3(0.05, 0.07, 0.034), color)
		for y: float in [-0.05, 0.045]:
			loft([ring(knee + Vector3(0, y, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.073, 0.073), ring(knee + Vector3(0, y + 0.02, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.073, 0.073)], color))


func _glove(s: String, color: String) -> void:
	var wrist := at_bone("hand_" + s)
	var along := (wrist - at_bone("lowerarm_" + s)).normalized()
	var flat := along.cross(Vector3(0, 0, 1)).normalized()
	var wide := flat.cross(along).normalized()
	bind(stiff("hand_" + s), func() -> void:
		loft([ring(wrist - along * 0.035, wide, flat, 0.036, 0.033), ring(wrist - along * 0.005, wide, flat, 0.033, 0.029), ring(wrist + along * 0.02, wide, flat, 0.039, 0.022), ring(wrist + along * 0.06, wide, flat, 0.044, 0.019), ring(wrist + along * 0.092, wide, flat, 0.042, 0.016)], color)
		for f in 4:
			var base := wrist + along * 0.085 + wide * (0.032 - f * 0.0213)
			var curl := flat * (-1.0 if s == "l" else 1.0)
			tube([base, base + along * 0.034 + curl * 0.004, base + along * 0.052 + curl * 0.024, base + along * 0.040 + curl * 0.045], 0.0098, color, {"sides": 8})
		var thumb := wrist + along * 0.025 + wide * 0.036
		tube([thumb, thumb + along * 0.03 + wide * 0.018, thumb + along * 0.062 + wide * 0.016], 0.0115, color, {"sides": 8}))


func _vest(vest: String, gear: String, dark: String, bulk: float) -> void:
	bind(func(v: Vector3) -> Array:
		var t := smoothstep(1.1, 1.3, v.y)
		return [["spine_02", 1.0 - t], ["spine_03", t]], func() -> void:
			# Placas da frente e das costas, curvas, e as faixas do ombro e do flanco
			for side: float in [1.0, -1.0]:
				var plate: Array = []
				for i in 9:
					var t := i / 8.0
					var y := lerpf(1.085, 1.425, t)
					var half := lerpf(0.145, 0.108, smoothstep(0.62, 1.0, t)) * bulk
					var z := (0.112 + 0.022 * sin(t * PI * 0.8)) * bulk
					var edge := 0.72 if i == 0 or i == 8 else 1.0
					var line: Array = []
					for k in 9:
						var x := (k / 8.0 - 0.5) * 2.0
						line.append(Vector3(x * half * edge, y, side * (z + 0.040 * edge - 0.055 * x * x) - 0.012))
					for k in 9:
						var x := (0.5 - k / 8.0) * 2.0
						line.append(Vector3(x * half * edge, y, side * (z - 0.012 - 0.055 * x * x) - 0.012))
					plate.append(line)
				loft(plate, vest)
			for x: float in [-0.085, 0.085]:
				var strap: Array = []
				for k in 9:
					var a := PI * k / 8.0
					strap.append(Vector3(x * bulk, 1.405 + sin(a) * 0.085, -0.012 + cos(a) * 0.122 * bulk))
				_strip(strap, 0.052, 0.014, vest)
			for s: float in [-1.0, 1.0]:
				box(Vector3(0.022, 0.15, 0.16), Vector3(s * 0.163 * bulk, 1.12, -0.012), vest, {"bevel": 0.008})
			# Porta-carregadores, rádio, kit e mochila pequena
			for k in 3:
				var x := (k - 1) * 0.083 * bulk
				var z := 0.158 * bulk - absf(k - 1) * 0.014
				box(Vector3(0.072, 0.135, 0.034), Vector3(x, 1.09, z), gear, {"bevel": 0.007})
				box(Vector3(0.056, 0.03, 0.022), Vector3(x, 1.222, z), dark, {"bevel": 0.004})
				box(Vector3(0.074, 0.034, 0.038), Vector3(x, 1.19, z + 0.002), gear, {"bevel": 0.006})
			box(Vector3(0.055, 0.12, 0.036), Vector3(-0.085 * bulk, 1.29, 0.148 * bulk), dark, {"bevel": 0.006})
			cylinder(Vector3(-0.10 * bulk, 1.41, 0.145 * bulk), Vector3(-0.115 * bulk, 1.58, 0.11 * bulk), 0.0045, dark)
			box(Vector3(0.085, 0.05, 0.03), Vector3(0.055 * bulk, 1.325, 0.152 * bulk), gear, {"bevel": 0.007})
			box(Vector3(0.21, 0.26, 0.085), Vector3(0, 1.13, -0.19 * bulk), gear, {"bevel": 0.024})
			box(Vector3(0.15, 0.12, 0.035), Vector3(0, 1.16, -0.245 * bulk), gear, {"bevel": 0.012})
			for y: float in [1.2, 1.32]:
				box(Vector3(0.215, 0.016, 0.09), Vector3(0, y, -0.191 * bulk), dark, {"bevel": 0.002}))


func _strip(line: Array, width: float, thick: float, color: String) -> void:
	var rings: Array = []
	for i in line.size():
		var d: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := Vector3.RIGHT
		var out := d.cross(side).normalized()
		rings.append([line[i] - side * width * 0.5 - out * thick * 0.5, line[i] + side * width * 0.5 - out * thick * 0.5, line[i] + side * width * 0.5 + out * thick * 0.5, line[i] - side * width * 0.5 + out * thick * 0.5])
	loft(rings, color)


func _head(skin: String, vest: String, dark: String) -> void:
	var masked: bool = look.mask != ""
	var face := "#%s|0.9|1.0" % look.mask if masked else skin
	bind(func(v: Vector3) -> Array:
		var t := smoothstep(1.50, 1.59, v.y)
		return [["neck_01", 1.0 - t], ["head", t]], func() -> void:
			var neck: Array = []
			for i in 5:
				neck.append(ring(Vector3(0, 1.47 + i * 0.033, -0.022 + i * 0.004), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.062 - i * 0.001, 0.064, 18))
			loft(neck, face)
			# Crânio: perfil por alturas, com queixo, maçãs e nuca
			var shape := [[1.572, 0.030, 0.030, 0.052], [1.586, 0.048, 0.055, 0.040], [1.610, 0.060, 0.074, 0.022], [1.640, 0.068, 0.088, 0.010], [1.672, 0.073, 0.095, 0.002], [1.705, 0.076, 0.098, -0.002], [1.735, 0.075, 0.097, -0.004], [1.765, 0.066, 0.085, -0.006], [1.786, 0.046, 0.060, -0.006], [1.796, 0.016, 0.022, -0.006]]
			var rings: Array = []
			for s: Array in shape:
				rings.append(ring(Vector3(0, s[0], s[3]), Vector3(1, 0, 0), Vector3(0, 0, -1), s[1], s[2], 24))
			loft(rings, face)
			# Nariz, sobrancelhas e a faixa dos olhos
			box(Vector3(0.022, 0.044, 0.026), Vector3(0, 1.650, 0.094), face, {"bevel": 0.008, "taper": Vector2(0.6, 0.45)})
			if masked:
				blob(Vector3(0, 1.695, 0.052), Vector3(0.056, 0.014, 0.047), skin)
			for x: float in [-0.029, 0.029]:
				blob(Vector3(x, 1.693, 0.083), Vector3(0.0125, 0.0085, 0.0115), "#d8d4cb|0.15|0.0", 10)
				blob(Vector3(x, 1.693, 0.0925), Vector3(0.0055, 0.0055, 0.004), "#1c1410|0.1|0.0", 8)
				blob(Vector3(x, 1.709, 0.088), Vector3(0.018, 0.006, 0.011), skin if masked else "#3a2a1e|0.9|0.0", 8)
			if not masked:
				blob(Vector3(0, 1.627, 0.088), Vector3(0.022, 0.006, 0.010), "#7c4f40|0.5|0.0", 10)
				for x: float in [-0.077, 0.077]:
					blob(Vector3(x, 1.682, -0.004), Vector3(0.008, 0.028, 0.017), skin, 10))
	bind(stiff("head"), func() -> void:
		if look.helmet != "":
			var shell := "#%s|0.72|0.8" % look.helmet
			var dome: Array = []
			for i in 11:
				var t := i / 10.0
				var a := t * PI * 0.5
				dome.append(ring(Vector3(0, 1.715 + sin(a) * 0.108, -0.010 - t * 0.004), Vector3(1, 0, 0), Vector3(0, 0, -1), maxf(0.004, cos(a) * 0.103), maxf(0.004, cos(a) * 0.125), 28))
			loft(dome, shell)
			for s: float in [-1.0, 1.0]:
				blob(Vector3(s * 0.093, 1.690, -0.006), Vector3(0.020, 0.046, 0.040), dark)
				box(Vector3(0.008, 0.022, 0.095), Vector3(s * 0.106, 1.738, 0.0), dark, {"bevel": 0.002})
				tube([Vector3(s * 0.088, 1.68, 0.03), Vector3(s * 0.062, 1.60, 0.055), Vector3(0, 1.566, 0.07)], 0.005, dark, {"sides": 6})
			box(Vector3(0.042, 0.042, 0.016), Vector3(0, 1.745, 0.112), dark, {"bevel": 0.004})
		else:
			# Gorro com dobra
			var cap: Array = []
			for i in 12:
				var t := i / 11.0
				var y := lerpf(1.712, 1.812, t)
				var a := t * PI * 0.5
				cap.append(ring(Vector3(0, y, -0.007), Vector3(1, 0, 0), Vector3(0, 0, -1), maxf(0.004, pow(cos(a), 0.62) * 0.083), maxf(0.004, pow(cos(a), 0.62) * 0.104), 24, 0.012, t * 8.0))
			loft(cap, vest)
			loft([ring(Vector3(0, 1.706, -0.007), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.082, 0.103, 24), ring(Vector3(0, 1.710, -0.007), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.088, 0.109, 24), ring(Vector3(0, 1.738, -0.007), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.088, 0.109, 24), ring(Vector3(0, 1.742, -0.007), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.080, 0.100, 24)], vest))
