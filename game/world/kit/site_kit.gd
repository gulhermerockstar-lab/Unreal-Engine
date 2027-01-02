class_name SiteKit
extends MeshKit
## Peças de construção sobre o MeshKit, e a lista do que ganha vida ao carregar.

## Objetos com comportamento: {kind, xf, ...}. O mapa os cria ao carregar.
var things: Array[Dictionary] = []
## Adereços repetidos: nome -> [Transform3D]
var props := {}
## Pontos: grupo -> [Transform3D]
var marks := {}
## Adereços que servem de cobertura contam pela caixa de colisão.
const PROP_COL := {
	"container": [[Vector3(2.44, 2.59, 6.06), Vector3.ZERO, "metal"]],
	"barrel": [[Vector3(0.5, 0.88, 0.5), Vector3.ZERO, "metal"]], "pallet": [[Vector3(1.2, 0.15, 0.8), Vector3.ZERO, "wood"]],
	"car": [[Vector3(1.75, 0.8, 4.3), Vector3(0, 0.15, 0), "metal"], [Vector3(1.3, 0.5, 1.6), Vector3(0, 0.9, 0.2), "metal"]],
	"truck": [[Vector3(2.25, 2.1, 2.0), Vector3(0, 0.45, -2.75), "metal"], [Vector3(2.4, 1.35, 5.2), Vector3(0, 0.45, 1.0), "wood"]],
	"forklift": [[Vector3(1.1, 1.05, 2.1), Vector3(0, 0, 0.1), "metal"]], "generator": [[Vector3(1.1, 1.35, 2.3), Vector3.ZERO, "metal"]],
	"lathe_machine": [[Vector3(2.5, 1.2, 0.8), Vector3.ZERO, "metal"]], "electric_panel": [[Vector3(0.9, 2.0, 0.4), Vector3.ZERO, "metal"]],
	"office_desk": [[Vector3(1.6, 0.75, 0.76), Vector3.ZERO, "wood"]], "office_chair": [], "filing_cabinet": [[Vector3(0.47, 1.33, 0.62), Vector3.ZERO, "metal"]],
	"cable_reel": [[Vector3(0.8, 1.35, 1.3), Vector3.ZERO, "wood"]], "workbench": [[Vector3(2.0, 0.92, 0.8), Vector3.ZERO, "wood"]],
	"shelf": [[Vector3(2.45, 2.9, 0.86), Vector3.ZERO, "metal"]], "locker": [[Vector3(0.9, 1.93, 0.5), Vector3.ZERO, "metal"]],
	"barrier": [[Vector3(2.4, 0.84, 0.5), Vector3.ZERO, "concrete"]], "sandbags": [[Vector3(2.5, 0.72, 0.4), Vector3.ZERO, "dirt"]],
	"wagon": [[Vector3(2.8, 2.95, 11.6), Vector3.ZERO, "metal"]], "crate": [[Vector3(1.0, 0.98, 1.0), Vector3.ZERO, "wood"]],
}


func here(pos: Vector3, yaw := 0.0) -> Transform3D:
	return xf * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos)


func prop(id: String, pos: Vector3, yaw := 0.0) -> void:
	if not props.has(id):
		props[id] = []
	props[id].append(here(pos, yaw))
	at(pos, Vector3(0, yaw, 0), func() -> void:
		for c: Array in PROP_COL.get(id.get_slice("#", 0), []):
			col_box(c[0], c[1], c[2]))


func thing(kind: String, pos: Vector3, yaw := 0.0, more := {}) -> void:
	things.append({"kind": kind, "xf": here(pos, yaw)}.merged(more))


func mark(group: String, pos: Vector3, yaw := 0.0) -> void:
	if not marks.has(group):
		marks[group] = []
	marks[group].append(here(pos, yaw))


## Parede ao longo de +X local, de a até b (planta), com vãos [centro, largura, base, topo].
func wall(a: Vector2, b: Vector2, y: float, height: float, thick: float, color: String, openings := [], o := {}) -> void:
	var length := a.distance_to(b)
	var yaw := -rad_to_deg((b - a).angle())
	at(Vector3(a.x, y, a.y), Vector3(0, yaw, 0), func() -> void:
		var list := openings.duplicate()
		list.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var x := 0.0
		for hole: Array in list:
			var left: float = hole[0] - hole[1] * 0.5
			var right: float = hole[0] + hole[1] * 0.5
			_piece(x, left, 0.0, height, thick, color, o)
			_piece(left, right, 0.0, hole[2], thick, color, o)
			_piece(left, right, hole[3], height, thick, color, o)
			x = right
		_piece(x, length, 0.0, height, thick, color, o))


func _piece(x0: float, x1: float, y0: float, y1: float, thick: float, color: String, o: Dictionary) -> void:
	if x1 - x0 < 0.02 or y1 - y0 < 0.02:
		return
	# Parede comprida vira trechos: a luz e a oclusão trabalham melhor.
	var big: bool = x1 - x0 > 3.0 and y1 - y0 > 2.5
	solid(Vector3(x1 - x0, y1 - y0, thick), Vector3((x0 + x1) * 0.5, y0, 0), color, {"bevel": 0.006, "occ": big}.merged(o))


## Batente metálico em volta de um vão de parede (coordenadas locais da parede).
func frame(width: float, height: float, pos: Vector3, yaw: float, color: String, deep := 0.34, bar := 0.07) -> void:
	at(pos, Vector3(0, yaw, 0), func() -> void:
		for s: float in [-1.0, 1.0]:
			box(Vector3(bar, height + bar, deep), Vector3(s * (width + bar) * 0.5 - s * 0.01, 0, 0), color)
		box(Vector3(width + bar * 2, bar, deep), Vector3(0, height - 0.01, 0), color))


## Janela: caixilho, montantes e vidros; alguns já caíram.
func window(width: float, height: float, pos: Vector3, yaw: float, cols: int, rows: int, broken := 0.3) -> void:
	at(pos, Vector3(0, yaw, 0), func() -> void:
		for i in cols + 1:
			box(Vector3(0.05, height, 0.06), Vector3(-width * 0.5 + i * width / cols, 0, 0), "metal_rust", {"bevel": 0.004})
		for i in rows + 1:
			box(Vector3(width, 0.05, 0.06), Vector3(0, minf(i * height / rows, height - 0.05), 0), "metal_rust", {"bevel": 0.004})
		for c in cols:
			for r in rows:
				if rng.randf() >= broken:
					var size := Vector2(width / cols - 0.05, height / rows - 0.05)
					thing("glass", Vector3(-width * 0.5 + (c + 0.5) * width / cols, (r + 0.5) * height / rows, 0), 0, {"size": size}))


## Escada reta subindo para +X local; a colisão é uma rampa lisa.
func stairs(pos: Vector3, yaw: float, run: float, rise: float, width: float, color: String, open := true) -> void:
	at(pos, Vector3(0, yaw, 0), func() -> void:
		var count := ceili(rise / 0.19)
		for i in count:
			var y := rise * (i + 1) / count
			var x := run * (i + 0.5) / count
			if open:
				box(Vector3(run / count + 0.03, 0.04, width), Vector3(x, y - 0.04, 0), color, {"bevel": 0.005})
				box(Vector3(0.03, 0.05, width), Vector3(x - run / count * 0.5, y - 0.055, 0), "metal_painted:c0a04a", {"bevel": 0.004})
			else:
				box(Vector3(run / count, y, width), Vector3(x, 0, 0), color, {"bevel": 0.012})
		var angle := rad_to_deg(atan2(rise, run))
		var length := Vector2(run, rise).length()
		var middle := Vector3(run * 0.5, rise * 0.5, 0)
		if open:
			for s: float in [-1.0, 1.0]:
				at(middle + Vector3(0, 0, s * width * 0.5), Vector3(0, 0, angle), func() -> void:
					box(Vector3(length + 0.1, 0.24, 0.05), Vector3(0, -0.14, 0), "metal_rust"))
				railing(Vector3(0, 0, s * width * 0.5), Vector3(run, rise, s * width * 0.5), false)
		at(middle, Vector3(0, 0, angle), func() -> void:
			col_box(Vector3(length, 0.16, width), Vector3(0, -0.13, 0), "metal" if open else "concrete")))


func railing(a: Vector3, b: Vector3, collide := true) -> void:
	var count := maxi(1, roundi(a.distance_to(b) / 1.5))
	on_layer("detail", func() -> void:
		for i in count + 1:
			var p := a.lerp(b, float(i) / count)
			box(Vector3(0.045, 1.08, 0.045), p, "metal_painted:b08a30", {"bevel": 0.005})
		for h: float in [0.55, 1.08]:
			tube([a + Vector3.UP * h, b + Vector3.UP * h], 0.022, "metal_painted:b08a30", {"sides": 6})
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		if absf(b.y - a.y) < 0.01:
			var side := flat.normalized().cross(Vector3.UP) * 0.01
			at((a + b) * 0.5, Vector3(0, -rad_to_deg(atan2(flat.z, flat.x)), 0), func() -> void:
				box(Vector3(flat.length(), 0.11, 0.012), side, "metal_painted:b08a30", {"bevel": 0.002})))
	if collide:
		var d := b - a
		at((a + b) * 0.5, Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 0), func() -> void:
			col_box(Vector3(Vector2(d.x, d.z).length(), 1.08, 0.05), Vector3.ZERO, "metal"))


## Passarela de grade entre dois pontos, com vigas e guarda-corpo nos lados pedidos.
func catwalk(a: Vector3, b: Vector3, width: float, rails := "lr", supports := 4.0) -> void:
	var d := b - a
	var length := d.length()
	at(a, Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 0), func() -> void:
		solid(Vector3(length, 0.05, width), Vector3(length * 0.5, -0.05, 0), "metal_floor", {"bevel": 0.004})
		for s: float in [-1.0, 1.0]:
			box(Vector3(length, 0.2, 0.08), Vector3(length * 0.5, -0.25, s * (width * 0.5 - 0.04)), "metal_rust")
		var n := maxi(1, roundi(length / 1.5))
		for i in n + 1:
			box(Vector3(0.06, 0.12, width - 0.1), Vector3(i * length / n, -0.17, 0), "metal_rust", {"bevel": 0.0})
		if "l" in rails:
			railing(Vector3(0, 0, -width * 0.5 + 0.05), Vector3(length, 0, -width * 0.5 + 0.05))
		if "r" in rails:
			railing(Vector3(0, 0, width * 0.5 - 0.05), Vector3(length, 0, width * 0.5 - 0.05))
		if supports > 0.0:
			for i in maxi(1, int(length / supports)) + 1:
				var x := minf(i * supports, length - 0.1)
				for s: float in [-1.0, 1.0]:
					beam(Vector3(x, -a.y, s * (width * 0.5 - 0.1)), Vector3(x, -0.25, s * (width * 0.5 - 0.1)), 0.12, "metal_rust", true))


## Perfil I entre dois pontos.
func beam(a: Vector3, b: Vector3, size: float, color: String, collide := false) -> void:
	var d := b - a
	var up := absf(d.normalized().y) > 0.9
	var basis := Basis.looking_at(d.normalized(), Vector3.RIGHT if up else Vector3.UP)
	var before := xf
	xf = xf * Transform3D(basis, a)
	var l := d.length()
	var t := size * 0.1
	for s: float in [-1.0, 1.0]:
		box(Vector3(size, t, l), Vector3(0, s * (size - t) * 0.5 - t * 0.5, -l * 0.5), color, {"bevel": 0.003})
	box(Vector3(t, size - t, l), Vector3(0, -(size - t) * 0.5, -l * 0.5), color, {"bevel": 0.0})
	if collide:
		col_box(Vector3(size, size, l), Vector3(0, -size * 0.5, -l * 0.5), "metal")
	xf = before


func pipe(points: Array, radius: float, color: String, flanges := 3.0, collide := false) -> void:
	tube(points, radius, color, {"sides": 12 if radius > 0.1 else 8})
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		ball(radius * 2.06, b, color, {"detail": 1})
		var n := int(a.distance_to(b) / flanges)
		for k in range(1, n + 1):
			var p := a.lerp(b, float(k) / (n + 1))
			var dir := (b - a).normalized()
			cylinder(p - dir * 0.03, p + dir * 0.03, radius * 1.45, "metal_rust", {"sides": 12})
		if collide:
			var d := b - a
			var mid := (a + b) * 0.5
			var size := Vector3(absf(d.x), absf(d.y), absf(d.z)) + Vector3.ONE * radius * 1.8
			col_box(size, mid - Vector3.UP * size.y * 0.5, "metal")


## Chão em células: cada retângulo [x0, z0, x1, z1, material, superfície]; o último que contém a célula vence.
func ground(rects: Array, holes: Array, thick := 0.6) -> void:
	var xs: Array[float] = []
	var zs: Array[float] = []
	for r: Array in rects + holes:
		for x: float in [r[0], r[2]]:
			if not xs.has(x): xs.append(x)
		for z: float in [r[1], r[3]]:
			if not zs.has(z): zs.append(z)
	xs.sort()
	zs.sort()
	for i in xs.size() - 1:
		for k in zs.size() - 1:
			var c := Vector2((xs[i] + xs[i + 1]) * 0.5, (zs[k] + zs[k + 1]) * 0.5)
			var found: Array = []
			for r: Array in rects:
				if c.x > r[0] and c.x < r[2] and c.y > r[1] and c.y < r[3]:
					found = r
			for h: Array in holes:
				if c.x > h[0] and c.x < h[2] and c.y > h[1] and c.y < h[3]:
					found = []
			if not found.is_empty():
				solid(Vector3(xs[i + 1] - xs[i], thick, zs[k + 1] - zs[k]), Vector3(c.x, -thick, c.y), found[4], {"bevel": 0.0, "surface": found[5]})


## Monte de entulho: pedaços de concreto, tijolo e vergalhão.
func rubble(pos: Vector3, radius: float, height: float, color := "concrete") -> void:
	at(pos, Vector3.ZERO, func() -> void:
		ball(Vector3(radius * 1.8, height * 1.5, radius * 1.7), Vector3(0, 0, 0), "gravel", {"detail": 2, "rough": 0.12, "flat": 0.5})
		for i in int(radius * 20):
			var a := rand(0, TAU)
			var d := radius * sqrt(rand(0, 1.3))
			var s := rand(0.08, 0.42)
			var y := maxf(0.0, height * 0.72 * (1.0 - d / radius)) - 0.05
			box(Vector3(s * rand(0.7, 1.7), s * rand(0.25, 0.7), s), Vector3(cos(a) * d, y, sin(a) * d), color if rand(0, 1) < 0.6 else "brick", {"rot": Vector3(rand(-35, 35), rand(0, 360), rand(-35, 35)), "vary": 0.4, "bevel": 0.012})
		for i in int(radius * 3):
			var a := rand(0, TAU)
			var from := Vector3(cos(a) * radius * 0.5, height * 0.3, sin(a) * radius * 0.5)
			tube([from, from + Vector3(rand(-0.3, 0.3), rand(0.4, 0.9), rand(-0.3, 0.3)), from + Vector3(rand(-0.8, 0.8), rand(0.7, 1.2), rand(-0.8, 0.8))], 0.009, "metal_rust", {"sides": 5})
		if height > 0.5:
			col_cylinder(radius * 0.72, height * 0.7, Vector3.ZERO, "gravel"))


## Lixo miúdo espalhado no chão.
func litter(x0: float, z0: float, x1: float, z1: float, count: int, y := 0.0) -> void:
	var before := layer
	layer = "tiny"
	for i in count:
		var p := Vector3(rand(x0, x1), y, rand(z0, z1))
		match int(rand(0, 5)):
			0: box(Vector3(0.21, 0.003, 0.297), p, "paper", {"rot": Vector3(0, rand(0, 360), 0), "bevel": 0.0, "vary": 0.6})
			1: box(Vector3(rand(0.1, 0.25), rand(0.05, 0.11), 0.11), p, "brick", {"rot": Vector3(0, rand(0, 360), 0), "vary": 0.4})
			2: box(Vector3(rand(0.3, 1.3), 0.03, 0.1), p, "planks", {"rot": Vector3(0, rand(0, 360), 0), "vary": 0.6})
			3: ball(rand(0.05, 0.17), p + Vector3.UP * 0.02, "concrete", {"detail": 0, "rough": 0.25, "vary": 0.4})
			_: cylinder(p + Vector3(0, 0.033, 0), p + Vector3(0.12, 0.033, rand(-0.05, 0.05)), 0.033, "metal_rust", {"sides": 8})
	layer = before
