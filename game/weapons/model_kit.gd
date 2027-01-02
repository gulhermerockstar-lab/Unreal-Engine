class_name ModelKit
extends RefCounted
## Monta modelos de superfície dura em código: chanfros com normais de face, torneados e perfis.
## Usa o mesmo vocabulário dos roteiros do Pagespool (box, cylinder, prism, lathe, tube, part...),
## para um roteiro valer nos dois lugares. Metros, cano em -Z.
## Tudo opaco sai numa superfície só: cor, aspereza, metal, grão e desgaste vão nos vértices.

## [cor, aspereza, metal, grão (0 liso, 1 polímero, 2 escovado), aceita camuflagem]
const PALETTE := {
	"gunmetal": ["3a3d42", 0.44, 0.75, 0.25, 1.0],
	"black": ["26272a", 0.5, 0.6, 0.3, 0.0],
	"steel": ["8d9094", 0.3, 1.0, 2.0, 0.0],
	"dark_steel": ["4b4d51", 0.34, 1.0, 2.0, 0.0],
	"polymer": ["232427", 0.66, 0.0, 1.0, 1.0],
	"tan": ["6b5d47", 0.7, 0.0, 1.0, 1.0],
	"olive": ["3b3f31", 0.7, 0.0, 1.0, 1.0],
	"rubber": ["151516", 0.9, 0.0, 1.0, 0.0],
	"void": ["050505", 0.95, 0.0, 0.0, 0.0],
	"brass": ["b8924a", 0.28, 1.0, 0.0, 0.0],
	"copper": ["a8623f", 0.3, 1.0, 0.0, 0.0],
	"red": ["8e2a1c", 0.55, 0.0, 0.0, 0.0],
	"white": ["c9c9c2", 0.6, 0.0, 0.0, 0.0],
	"green": ["4a5236", 0.55, 0.1, 0.2, 0.0],
}
const SMOOTH := 0.77  # cosseno do maior ângulo que ainda vira curva

var root: Node3D
var _xf := Transform3D.IDENTITY
var _part: Dictionary
var _rng := RandomNumberGenerator.new()


## Devolve o modelo sem materiais; quem chama veste com WeaponMaterials.
func make() -> Node3D:
	root = Node3D.new()
	_rng.seed = 7
	_part = _new_part(root)
	build()
	_finish(_part)
	return root


func build() -> void:
	pass


# --- Grupos ---

func at(pos: Vector3, rot: Vector3, body: Callable) -> void:
	var before := _xf
	_xf = _xf * Transform3D(_basis(rot), pos)
	body.call()
	_xf = before


func mirror(body: Callable) -> void:
	body.call()
	var before := _xf
	_xf = _xf * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	body.call()
	_xf = before


func part(id: String, pivot: Vector3, body: Callable) -> void:
	var node := Node3D.new()
	node.name = id
	(_part.node as Node3D).add_child(node)
	node.transform = _xf * Transform3D(Basis.IDENTITY, pivot)
	var before := _part
	var before_xf := _xf
	_part = _new_part(node)
	_xf = Transform3D.IDENTITY
	body.call()
	_finish(_part)
	_part = before
	_xf = before_xf


func rand(from: float, to: float) -> float:
	return _rng.randf_range(from, to)


func _basis(rot: Vector3) -> Basis:
	return Basis.from_euler(rot * PI / 180.0)


func _new_part(node: Node3D) -> Dictionary:
	return {"node": node, "groups": {}}


# --- Formas ---

func box(size: Vector3, pos: Vector3, color: String, o := {}) -> void:
	var bevel: float = o.get("bevel", minf(0.0012, minf(size.x, minf(size.y, size.z)) * 0.18))
	var taper: Variant = o.get("taper", 1.0)
	var top := Vector2(taper, taper) if not taper is Vector2 else taper as Vector2
	var shift: Vector2 = o.get("shift", Vector2.ZERO)
	var half := size * 0.5
	var basis := _basis(o.get("rot", Vector3.ZERO))
	var center := pos + Vector3(0, half.y, 0)
	# Três vértices por canto, um por face; o chanfro liga os três.
	var place := func(s: Vector3, axis: int) -> Vector3:
		var p := half * s
		for k in 3:
			if k != axis:
				p[k] -= s[k] * bevel
		var t := (p.y / size.y) + 0.5
		p.x = p.x * lerpf(1.0, top.x, t) + shift.x * t
		p.z = p.z * lerpf(1.0, top.y, t) + shift.y * t
		return center + basis * p
	var normal := func(s: Vector3, axis: int) -> Vector3:
		var n := Vector3.ZERO
		n[axis] = s[axis]
		if axis != 1:  # a inclinação das laterais afiladas
			var slope: float = half[axis] * (1.0 - (top.x if axis == 0 else top.y)) / size.y
			n.y = slope - s[axis] * (shift.x if axis == 0 else shift.y) / size.y
		return (basis * n).normalized()
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var c: Array[Vector3] = []
			for uv: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var s := Vector3.ZERO
				s[axis] = side; s[u] = uv.x; s[v] = uv.y
				c.append(place.call(s, axis))
			var n: Vector3 = normal.call(Vector3.ONE * side, axis)
			_quad(c[0], c[1], c[2], c[3], n, n, n, n, color, 0.0)
	if bevel <= 0.0:
		return
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var a := Vector3.ZERO
				a[u] = su; a[v] = sv
				var b := a
				a[axis] = -1.0; b[axis] = 1.0
				var nu: Vector3 = normal.call(a, u)
				var nv: Vector3 = normal.call(a, v)
				_quad(place.call(a, u), place.call(b, u), place.call(b, v), place.call(a, v), nu, nu, nv, nv, color, 1.0)
	for i in 8:
		var s := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		_tri(place.call(s, 0), place.call(s, 1), place.call(s, 2), normal.call(s, 0), normal.call(s, 1), normal.call(s, 2), color, 1.0)


func cylinder(from: Vector3, to: Vector3, radius: float, color: String, o := {}) -> void:
	var top: float = o.get("top", radius)
	var height := from.distance_to(to)
	var bevel: float = o.get("bevel", minf(0.0008, minf(radius, height) * 0.2))
	var profile: Array[Vector2] = [Vector2(0, 0)]
	if radius > bevel:
		profile.append_array([Vector2(radius - bevel, 0), Vector2(radius, bevel)])
	if top > bevel:
		profile.append_array([Vector2(top, height - bevel), Vector2(top - bevel, height), Vector2(0, height)])
	else:
		profile.append(Vector2(0, height))
	_revolve(profile, _aim(from, to), o.get("sides", 24 if maxf(radius, top) > 0.006 else 14), color)


func lathe(profile: Array, pos: Vector3, color: String, o := {}) -> void:
	_revolve(profile, Transform3D(_basis(o.get("rot", Vector3.ZERO)), pos), o.get("sides", 28), color)


func ball(size: Variant, pos: Vector3, color: String, o := {}) -> void:
	var s: Vector3 = size if size is Vector3 else Vector3.ONE * (size as float)
	var profile: Array[Vector2] = []
	for i in 9:
		var a := lerpf(-PI / 2, PI / 2, i / 8.0)
		profile.append(Vector2(cos(a) * 0.5, sin(a) * 0.5))
	_revolve(profile, Transform3D(_basis(o.get("rot", Vector3.ZERO)) * Basis.from_scale(s), pos), 16, color)


func prism(outline: Array, depth: float, pos: Vector3, color: String, o := {}) -> void:
	var points := PackedVector2Array(outline)
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	var n := points.size()
	var bevel: float = o.get("bevel", minf(0.0012, depth * 0.2))
	var axis: String = o.get("axis", "z")
	var frame: Basis
	match axis:
		"x": frame = Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(1, 0, 0))
		"y": frame = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
		_: frame = Basis.IDENTITY
	var xf := Transform3D(_basis(o.get("rot", Vector3.ZERO)) * frame, pos)
	if axis == "y":
		xf = xf.translated_local(Vector3(0, 0, depth * 0.5))
	var edge: Array[Vector2] = []  # normal para fora de cada aresta
	for i in n:
		edge.append((points[(i + 1) % n] - points[i]).normalized().rotated(-PI / 2))
	var inner := PackedVector2Array()
	var smooth: Array[bool] = []
	for i in n:
		var a := edge[(i - 1 + n) % n]
		var b := edge[i]
		inner.append(points[i] - (a + b) * bevel / maxf(0.35, 1.0 + a.dot(b)))
		smooth.append(a.dot(b) > SMOOTH)
	var half := depth * 0.5
	var triangles := Geometry2D.triangulate_polygon(inner)
	if triangles.is_empty():  # chanfro maior que um dente do perfil: a tampa usa o contorno inteiro
		triangles = Geometry2D.triangulate_polygon(points)
		inner = points
	if triangles.is_empty():
		push_warning("perfil inválido no modelo")
	for side: float in [-1.0, 1.0]:
		var cap := (xf.basis * Vector3(0, 0, side)).normalized()
		for i in range(0, triangles.size(), 3):
			_tri(xf * _v3(inner[triangles[i]], half * side), xf * _v3(inner[triangles[i + 1]], half * side),
				xf * _v3(inner[triangles[i + 2]], half * side), cap, cap, cap, color, 0.0)
	for i in n:
		var j := (i + 1) % n
		var na := edge[i] if not smooth[i] else (edge[i] + edge[(i - 1 + n) % n]).normalized()
		var nb := edge[i] if not smooth[j] else (edge[i] + edge[j]).normalized()
		var wa := (xf.basis * _v3(na, 0)).normalized()
		var wb := (xf.basis * _v3(nb, 0)).normalized()
		var h := half - bevel
		_quad(xf * _v3(points[i], -h), xf * _v3(points[j], -h), xf * _v3(points[j], h), xf * _v3(points[i], h), wa, wb, wb, wa, color, 0.0)
		if bevel <= 0.0:
			continue
		for side: float in [-1.0, 1.0]:
			var cap := (xf.basis * Vector3(0, 0, side)).normalized()
			_quad(xf * _v3(points[i], h * side), xf * _v3(points[j], h * side), xf * _v3(inner[j], half * side),
				xf * _v3(inner[i], half * side), wa, wb, cap, cap, color, 1.0)


func loft(sections: Array, color: String, _o := {}) -> void:
	var rings := sections.size()
	var n: int = sections[0].size()
	var middle := Vector3.ZERO
	for p: Vector3 in sections[0]:
		middle += p / n
	var normals: Array = []
	for r in rings:
		var row: Array[Vector3] = []
		var center := Vector3.ZERO
		for p: Vector3 in sections[r]:
			center += p / n
		for i in n:
			var along: Vector3 = sections[mini(r + 1, rings - 1)][i] - sections[maxi(r - 1, 0)][i]
			var around: Vector3 = sections[r][(i + 1) % n] - sections[r][(i - 1 + n) % n]
			var normal := along.cross(around).normalized()
			row.append(normal if normal.dot(sections[r][i] - center) > 0.0 else -normal)
		normals.append(row)
	for r in rings - 1:
		for i in n:
			var j := (i + 1) % n
			_quad(sections[r][i], sections[r][j], sections[r + 1][j], sections[r + 1][i],
				normals[r][i], normals[r][j], normals[r + 1][j], normals[r + 1][i], color, 0.0)
	for r: int in [0, rings - 1]:
		var ring: Array = sections[r]
		var other: Array = sections[1 if r == 0 else rings - 2]
		var center := Vector3.ZERO
		var away := Vector3.ZERO
		for i in n:
			center += ring[i] / n
			away += ring[i] - other[i]
		var cap: Vector3 = (ring[1] - ring[0]).cross(ring[n / 2] - ring[0]).normalized()
		cap = cap if cap.dot(away) > 0.0 else -cap
		for i in n:
			_tri(center, ring[i], ring[(i + 1) % n], cap, cap, cap, color, 0.0)


func tube(points: Array, radius: Variant, color: String, o := {}) -> void:
	var sides: int = o.get("sides", 12)
	var rings: Array = []
	var up := Vector3.UP
	for i in points.size():
		var along: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if absf(along.dot(up)) > 0.98:
			up = Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.FORWARD
		var side := along.cross(up).normalized()
		up = side.cross(along).normalized()
		var r: float = radius[i] if radius is Array else radius
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(points[i] + (side * cos(a) + up * sin(a)) * r)
		rings.append(ring)
	loft(rings, color)


# --- Peças recorrentes (também coladas nos roteiros enviados ao Pagespool) ---

## Trilho picatinny: base e dentes de 5,2 mm a cada 10 mm.
func rail(z0: float, z1: float, y: float, width := 0.021, color := "gunmetal") -> void:
	var w: float = width * 0.5
	var long: float = absf(z1 - z0)
	var mid: float = (z0 + z1) * 0.5
	prism([Vector2(-w * 0.72, 0), Vector2(w * 0.72, 0), Vector2(w * 0.72, 0.0035), Vector2(-w * 0.72, 0.0035)], long, Vector3(0, y, mid), color, {"bevel": 0.0004})
	var count: int = int(long / 0.01)
	for i in count:
		var z: float = minf(z0, z1) + 0.005 + i * 0.01
		prism([Vector2(-w * 0.72, 0.003), Vector2(-w, 0.0052), Vector2(-w, 0.0066), Vector2(-w * 0.78, 0.0092), Vector2(w * 0.78, 0.0092), Vector2(w, 0.0066), Vector2(w, 0.0052), Vector2(w * 0.72, 0.003)],
			0.0054, Vector3(0, y, z), color, {"bevel": 0.0005})


## Parafuso sextavado embutido, com a cabeça virada para +X ou -X.
func screw(pos: Vector3, side: float, radius := 0.003, color := "dark_steel") -> void:
	var out: Vector3 = Vector3(side, 0, 0)
	lathe([Vector2(0.0, 0.0), Vector2(radius, 0.0), Vector2(radius, 0.0011), Vector2(radius * 0.86, 0.0016), Vector2(radius * 0.5, 0.0016), Vector2(radius * 0.5, 0.0006), Vector2(0.0, 0.0006)],
		pos, color, {"rot": Vector3(0, 0, -90 * side), "sides": 16})
	cylinder(pos + out * 0.0005, pos + out * 0.0008, radius * 0.5, "void", {"sides": 6})


## Contorno com os cantos arredondados.
func rounded(outline: Array, radius: float, steps := 4) -> Array:
	var result: Array = []
	var n: int = outline.size()
	for i in n:
		var p: Vector2 = outline[i]
		var a: Vector2 = outline[(i - 1 + n) % n] - p
		var b: Vector2 = outline[(i + 1) % n] - p
		var r: float = minf(radius, minf(a.length(), b.length()) * 0.45)
		for s in steps + 1:
			var t: float = float(s) / steps
			var from: Vector2 = p + a.normalized() * r * (1.0 - t)
			var to: Vector2 = p + b.normalized() * r * t
			result.append(from.lerp(to, t))
	return result


# --- Malha ---

func _v3(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


func _aim(from: Vector3, to: Vector3) -> Transform3D:
	var y := (to - from).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), from)


func _revolve(raw: Array, xf: Transform3D, sides: int, color: String) -> void:
	var profile := raw.duplicate()
	var closed: bool = (profile[0] as Vector2).is_equal_approx(profile[-1]) and (profile[0] as Vector2).x > 0.0
	if closed:
		var area := 0.0
		for i in profile.size() - 1:
			area += (profile[i] as Vector2).cross(profile[i + 1])
		if area < 0.0:
			profile.reverse()
	var count := profile.size() - 1
	var normal: Array[Vector2] = []
	for i in count:
		normal.append((profile[i + 1] - profile[i]).normalized().rotated(-PI / 2))
	# Um segmento curto e inclinado em relação aos dois vizinhos é chanfro: gasta e arredonda.
	var chamfer: Array[bool] = []
	for i in count:
		var has_both := closed or (i > 0 and i < count - 1)
		var a := normal[(i - 1 + count) % count].dot(normal[i])
		var b := normal[(i + 1) % count].dot(normal[i])
		chamfer.append(has_both and profile[i].distance_to(profile[i + 1]) < 0.0026 and maxf(a, b) < 0.95 and minf(a, b) > 0.2)
	var normal_matrix := xf.basis.inverse().transposed()
	for i in count:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		if p0.is_equal_approx(p1):
			continue
		var n0 := normal[i]
		var n1 := normal[i]
		var before := normal[(i - 1 + count) % count] if closed or i > 0 else normal[i]
		var after := normal[(i + 1) % count] if closed or i < count - 1 else normal[i]
		if chamfer[i]:
			n0 = before
			n1 = after
		else:
			var before_chamfer := (closed or i > 0) and chamfer[(i - 1 + count) % count]
			var after_chamfer := (closed or i < count - 1) and chamfer[(i + 1) % count]
			if not before_chamfer and before.dot(normal[i]) > SMOOTH:
				n0 = (before + normal[i]).normalized()
			if not after_chamfer and after.dot(normal[i]) > SMOOTH:
				n1 = (after + normal[i]).normalized()
		for s in sides:
			var a0 := TAU * s / sides
			var a1 := TAU * (s + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var up0 := Vector3(0, p0.y, 0)
			var up1 := Vector3(0, p1.y, 0)
			_quad(xf * (d0 * p0.x + up0), xf * (d1 * p0.x + up0), xf * (d1 * p1.x + up1), xf * (d0 * p1.x + up1),
				(normal_matrix * (d0 * n0.x + Vector3(0, n0.y, 0))).normalized(), (normal_matrix * (d1 * n0.x + Vector3(0, n0.y, 0))).normalized(),
				(normal_matrix * (d1 * n1.x + Vector3(0, n1.y, 0))).normalized(), (normal_matrix * (d0 * n1.x + Vector3(0, n1.y, 0))).normalized(),
				color, 1.0 if chamfer[i] else 0.0)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, color: String, wear: float) -> void:
	_tri(a, b, c, na, nb, nc, color, wear)
	_tri(a, c, d, na, nc, nd, color, wear)


func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: String, wear: float) -> void:
	var cross := (b - a).cross(c - a)
	if cross.length_squared() < 1e-18:
		return
	if cross.dot(na + nb + nc) > 0.0:  # a face da frente do Godot gira no sentido horário
		var p := b; b = c; c = p
		var q := nb; nb = nc; nc = q
	var flips := _xf.basis.determinant() < 0.0
	# "#rrggbb|aspereza|grão|camuflagem" é uma cor fora da paleta.
	var custom := color.begins_with("#")
	var key := "solid" if custom or PALETTE.has(color) else color
	if not _part.groups.has(key):
		_part.groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array(), "uv2": PackedVector2Array()}
	var g: Dictionary = _part.groups[key]
	var look: Array = PALETTE.get(color, ["ffffff", 0.1, 0.0, 0.0, 0.0])
	if custom:
		var bits := color.split("|")
		look = [bits[0], float(bits[1]), 0.0, float(bits[2]), float(bits[3]) if bits.size() > 3 else 0.0]
	var tint := Color(look[0] as String)
	tint.a = wear
	var vertices: Array = [[a, na], [c, nc], [b, nb]] if flips else [[a, na], [b, nb], [c, nc]]
	for v: Array in vertices:
		g.v.append(_xf * (v[0] as Vector3))
		g.n.append((_xf.basis * (v[1] as Vector3)).normalized())
		g.c.append(tint)
		g.uv.append(Vector2(look[1], look[2]))
		g.uv2.append(Vector2(look[3], look[4]))


func _finish(p: Dictionary) -> void:
	if p.groups.is_empty():
		return
	var mesh := ArrayMesh.new()
	for key: String in p.groups:
		var g: Dictionary = p.groups[key]
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in (g.v as PackedVector3Array).size():
			tool.set_normal(g.n[i])
			tool.set_color(g.c[i])
			tool.set_uv(g.uv[i])
			tool.set_uv2(g.uv2[i])
			tool.add_vertex(g.v[i])
		tool.index()
		tool.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, key)
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	(p.node as Node3D).add_child(instance)
