class_name HandModels
extends RefCounted
## Mãos enluvadas que envolvem um cilindro de eixo Y, e antebraços. A palma fica em +Z; os dedos dão a volta pela frente.
## A mão esquerda é o espelho da direita.

const GLOVES := [["Grafite", "2b2c2e", "1a1a1b"], ["Areia", "7a6a4f", "4a3f2f"], ["Oliva", "434a35", "23261c"], ["Couro", "4d3323", "2a1b13"]]
const SLEEVES := [["Cinza", "383c3f"], ["Oliva", "4b5138"], ["Areia", "7d6d51"], ["Marinho", "2b3644"], ["Preto", "222325"]]


class Hand extends ModelKit:
	var radius := 0.017
	var trigger := false
	var along := false          # polegar deitado ao longo do guarda-mão
	var cloth := ""
	var pad := ""

	func build() -> void:
		# Palma: lâminas do punho aos nós dos dedos, arredondadas.
		var sections: Array = []
		for i in 9:
			var t := i / 8.0
			var a := lerpf(-0.55, 0.95, t)          # ângulo em volta do eixo
			var r := radius + 0.014
			var c := Vector3(sin(a) * r, 0, cos(a) * r)
			var out := Vector3(sin(a), 0, cos(a))
			var thick := lerpf(0.016, 0.0115, t)
			var tall := lerpf(0.030, 0.043, smoothstep(0.0, 0.5, t))
			sections.append(_oval(c, out, Vector3.UP, thick, tall, 14))
		loft(sections, cloth)
		# Almofada do polegar e da base da mão
		ball_like(Vector3(-0.012, 0.018, radius + 0.011), Vector3(0.019, 0.026, 0.015), cloth)
		ball_like(Vector3(-0.004, -0.018, radius + 0.014), Vector3(0.021, 0.024, 0.015), cloth)
		# Dedos: do indicador (em cima) ao mínimo
		for f in 4:
			var y := 0.032 - f * 0.0212
			var thick: float = [0.0094, 0.0098, 0.0093, 0.0082][f]
			if f == 0 and trigger:
				_finger([Vector3(radius + 0.010, y, radius * 0.5), Vector3(radius + 0.013, y + 0.006, -0.018), Vector3(radius + 0.007, y + 0.011, -0.046), Vector3(radius - 0.006, y + 0.012, -0.062)], thick)
				continue
			var reach: float = [3.5, 3.75, 3.6, 3.2][f]
			var path: Array = []
			for k in 9:
				var a := 0.85 + reach * k / 8.0 * 0.82
				var r := radius + thick * lerpf(1.25, 0.82, k / 8.0)
				path.append(Vector3(sin(a) * r, y - 0.002 * k / 8.0, cos(a) * r))
			_finger(path, thick)
			# Reforço dos nós
			var knuckle := 1.12
			ball_like(Vector3(sin(knuckle) * (radius + 0.019), y, cos(knuckle) * (radius + 0.019)), Vector3(0.0062, 0.0092, 0.011), pad)
		# Polegar: deitado para a frente no guarda-mão, ou abraçando o punho
		if along:
			ball_like(Vector3(-radius * 0.75 - 0.006, 0.014, radius * 0.72 + 0.004), Vector3(0.014, 0.026, 0.016), cloth)
			_finger([Vector3(-radius * 0.72 - 0.006, 0.012, radius * 0.85), Vector3(-radius - 0.008, 0.038, radius * 0.50), Vector3(-radius - 0.009, 0.062, radius * 0.22), Vector3(-radius - 0.007, 0.082, radius * 0.05)], 0.0104)
		else: _finger([Vector3(-radius * 0.5 - 0.008, 0.022, radius + 0.010), Vector3(-radius - 0.014, 0.034, radius * 0.45), Vector3(-radius - 0.011, 0.041, -0.014), Vector3(-radius - 0.006, 0.043, -0.034)], 0.0108)
		# Punho da luva com a tira de velcro
		var wrist := Vector3(-0.004, -0.004, radius + 0.022)
		var cuff: Array = []
		for i in 7:
			var t := i / 6.0
			cuff.append(_oval(wrist + Vector3(0.002, -0.006, 0.058) * t, Vector3.RIGHT, Vector3.UP, lerpf(0.018, 0.028, t) + (0.0015 if i in [3, 4] else 0.0), lerpf(0.030, 0.034, t), 16))
		loft(cuff, cloth)
		box(Vector3(0.051, 0.012, 0.016), wrist + Vector3(0.001, 0.021, 0.032), pad, {"bevel": 0.003})

	func _oval(c: Vector3, u: Vector3, v: Vector3, a: float, b: float, n: int) -> Array:
		var ring: Array = []
		for i in n:
			var t := TAU * i / n
			ring.append(c + u * cos(t) * a + v * sin(t) * b)
		return ring

	func ball_like(c: Vector3, size: Vector3, color: String) -> void:
		var rings: Array = []
		for i in 9:
			var t := PI * (i + 0.02) / 8.04
			rings.append(_oval(c + Vector3(0, -cos(t) * size.y, 0), Vector3(0, 0, 1), Vector3(1, 0, 0), sin(t) * size.z, sin(t) * size.x, 12))
		loft(rings, color)

	func _finger(points: Array, thick: float) -> void:
		# Curva suave por interpolação, com vincos nas juntas e ponta arredondada.
		var curve := Curve3D.new()
		for i in points.size():
			var before: Vector3 = points[maxi(i - 1, 0)]
			var after: Vector3 = points[mini(i + 1, points.size() - 1)]
			var side := (after - before) * 0.17
			curve.add_point(points[i], -side, side)
		var length := curve.get_baked_length()
		var rings: Array = []
		var n := 18
		for i in n + 1:
			var t := float(i) / n
			var c := curve.sample_baked(length * t)
			var d := (curve.sample_baked(minf(length * t + 0.002, length)) - curve.sample_baked(maxf(length * t - 0.002, 0.0))).normalized()
			var u := d.cross(Vector3.BACK if along and absf(d.y) > 0.5 else Vector3.UP).normalized()
			if u.length() < 0.1:
				u = Vector3.RIGHT
			var v := u.cross(d)
			var joint := 1.0 - 0.09 * (exp(-pow((t - 0.42) * 16.0, 2.0)) + exp(-pow((t - 0.72) * 16.0, 2.0)))
			var tip := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, t - 0.84) / 0.165, 2.0)))
			var r := thick * lerpf(1.06, 0.86, t) * joint * tip
			rings.append(_oval(c, u, v, r, r, 12))
		loft(rings, cloth)


class Forearm extends ModelKit:
	var cloth := ""

	## Do punho (origem) ao cotovelo em +Z.
	func build() -> void:
		var rings: Array = []
		for i in 30:
			var t := i / 29.0
			var ring: Array = []
			var r := lerpf(0.033, 0.049, smoothstep(0.0, 0.75, t))
			# Dobras do tecido, mais fundas perto do punho
			r += 0.0024 * sin(t * 47.0) * (1.0 - t) + 0.0016 * sin(t * 83.0 + 1.0)
			if i <= 1:
				r = 0.030 + i * 0.004
			for k in 20:
				var a := TAU * k / 20.0
				var fold := 1.0 + 0.035 * sin(a * 3.0 + t * 15.0) + 0.02 * sin(a * 5.0 - t * 31.0)
				ring.append(Vector3(cos(a) * r * fold, sin(a) * r * 1.06 * fold - t * 0.006, t * 0.40))
			rings.append(ring)
		loft(rings, cloth)


static func hand(left: bool, radius: float, look: Dictionary, trigger := false, along := false) -> Node3D:
	var kit := Hand.new()
	var tone: Array = GLOVES[clampi(int(look.get("gloves", 0)), 0, GLOVES.size() - 1)]
	kit.cloth = "#%s|0.82|1.0" % tone[1]
	kit.pad = "#%s|0.6|1.0" % tone[2]
	kit.radius = radius
	kit.trigger = trigger
	kit.along = along
	var node: Node3D
	if left:
		kit._xf = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	node = kit.make()
	WeaponMaterials.dress(node, 0, true)
	return node


static func forearm(look: Dictionary) -> Node3D:
	var kit := Forearm.new()
	kit.cloth = "#%s|0.92|1.0" % SLEEVES[clampi(int(look.get("sleeves", 0)), 0, SLEEVES.size() - 1)][1]
	var node := kit.make()
	WeaponMaterials.dress(node, 0, true)
	return node
