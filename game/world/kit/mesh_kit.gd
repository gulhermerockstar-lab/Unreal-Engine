class_name MeshKit
extends RefCounted
## Oficina de malhas: formas com chanfro que se acumulam em blocos por material.
## As formas têm a mesma assinatura do make_game_models do Pagespool, então o mesmo
## roteiro de adereço serve aos dois. Só roda na hora de gerar os mapas (bake).
##
## Cor: "material" ou "material:rrggbb". O tom vai na cor do vértice, assim peças
## de cores diferentes dividem o mesmo material e a mesma chamada de desenho.

class Bucket:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

const SURFACE_OF := {
	"concrete": "concrete", "concrete_floor": "concrete", "asphalt_wet": "concrete", "brick": "concrete",
	"plaster": "plaster", "metal_painted": "metal", "metal_rust": "metal", "corrugated": "metal",
	"wood": "wood", "planks": "wood", "tiles": "concrete", "dirt": "dirt", "grass": "grass",
	"gravel": "gravel", "glass": "glass", "rubber": "concrete", "roof": "metal", "cloth": "wood",
}

static var _box_polys: Array[PackedInt32Array] = []

var xf := Transform3D.IDENTITY
## Camada de detalhe: decide distância de visão e sombra ("main", "detail", "tiny", "part:x").
var layer := "main"
## Lado do bloco de agrupamento em metros; 0 junta tudo.
var chunk := 0.0
var bevel := 0.008
var palette := {}
var buckets := {}
var parts := {}          # nome -> posição do eixo, com keep_parts
var keep_parts := false
var colliders: Array[Dictionary] = []
var occluders: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()


func rand(from: float, to: float) -> float:
	return rng.randf_range(from, to)


func at(pos: Vector3, rot: Vector3, fn: Callable) -> void:
	var before := xf
	xf = xf * Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos)
	fn.call()
	xf = before


func scaled(pos: Vector3, rot: Vector3, size: Vector3, fn: Callable) -> void:
	var before := xf
	xf = xf * Transform3D(Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(size), pos)
	fn.call()
	xf = before


func mirror(fn: Callable) -> void:
	fn.call()
	var before := xf
	xf = xf * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	fn.call()
	xf = before


func part(id: String, pivot: Vector3, fn: Callable) -> void:
	if not keep_parts:
		at(pivot, Vector3.ZERO, fn)
		return
	var before := xf
	var layer_before := layer
	parts[id] = xf * pivot
	xf = Transform3D(xf.basis, Vector3.ZERO)
	layer = "part:" + id
	fn.call()
	xf = before
	layer = layer_before


func on_layer(id: String, fn: Callable) -> void:
	var before := layer
	layer = id
	fn.call()
	layer = before


# --- formas -----------------------------------------------------------------

## Fica em pé sobre pos (meio da face de baixo).
func box(size: Vector3, pos: Vector3, color: String, o := {}) -> void:
	var half := size * 0.5
	var b: float = minf(o.get("bevel", bevel), minf(half.x, minf(half.y, half.z)) * 0.8)
	var top: Vector2 = Vector2.ONE
	if o.has("taper"):
		top = o.taper if o.taper is Vector2 else Vector2.ONE * float(o.taper)
	var shift: Vector2 = o.get("shift", Vector2.ZERO)
	var basis := Basis.from_euler((o.get("rot", Vector3.ZERO) as Vector3) * (PI / 180.0))
	var centre := pos + Vector3.UP * half.y
	if _box_polys.is_empty():
		_make_box_polys()
	var points := PackedVector3Array()
	points.resize(24)
	for axis in 3:
		for bits in 8:
			var s := Vector3(1 if bits & 1 else -1, 1 if bits & 2 else -1, 1 if bits & 4 else -1)
			var p := s * (half - Vector3.ONE * b)
			p[axis] = s[axis] * half[axis]
			if s.y > 0:
				p.x = p.x * top.x + shift.x
				p.z = p.z * top.y + shift.y
			points[axis * 8 + bits] = centre + basis * p
	# Normais das faces nos vértices: o chanfro fica liso e a face, plana.
	var normals := PackedVector3Array()
	normals.resize(24)
	for f in 6:
		var poly := _box_polys[f]
		var normal := (points[poly[1]] - points[poly[0]]).cross(points[poly[2]] - points[poly[0]]).normalized()
		for id in poly:
			normals[id] = normal
	_emit(points, normals, _box_polys if b > 0.0005 else _box_polys.slice(0, 6), color, o)


func cylinder(from: Vector3, to: Vector3, radius: float, color: String, o := {}) -> void:
	var axis := to - from
	var h := axis.length()
	if h < 0.0001:
		return
	var top: float = o.get("top", radius)
	var b: float = minf(o.get("bevel", 0.0), minf(radius, h * 0.4) * 0.8)
	var profile: Array = []
	if b > 0.0:
		profile.append_array([Vector2(radius - b, 0), Vector2(radius, b), Vector2(top, h - b), Vector2(maxf(top - b, 0), h)])
	else:
		profile.append_array([Vector2(radius, 0), Vector2(top, h)])
	var y := axis / h
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK)
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	var before := xf
	xf = xf * Transform3D(Basis(x, y, z), from)
	var options := {"sides": o.get("sides", 12)}
	options.merge(o)
	options.erase("rot")
	lathe(profile, Vector3.ZERO, color, options)
	xf = before


func ball(size: Variant, pos: Vector3, color: String, o := {}) -> void:
	var dims: Vector3 = size if size is Vector3 else Vector3.ONE * float(size)
	var detail: int = o.get("detail", 1)
	var rough: float = o.get("rough", 0.0)
	var flat: float = o.get("flat", 0.0)
	var basis := Basis.from_euler((o.get("rot", Vector3.ZERO) as Vector3) * (PI / 180.0))
	var sides := 6 + detail * 6
	var rings := 3 + detail * 3
	var points := PackedVector3Array()
	var polys: Array[PackedInt32Array] = []
	for r in rings + 1:
		for s in (1 if r == 0 or r == rings else sides):
			var a := PI * r / rings
			var t := TAU * (s + 0.5 * (r % 2)) / sides
			var p := Vector3(sin(a) * cos(t), cos(a), sin(a) * sin(t)) * (1.0 + (rand(-rough, rough) if rough > 0 else 0.0))
			p.y = maxf(p.y, -1.0 + flat)
			points.append(pos + basis * (p * dims * 0.5))
	for r in rings:
		for s in sides:
			var s2 := (s + 1) % sides
			var a0 := 0 if r == 0 else 1 + (r - 1) * sides
			var b0 := 1 + r * sides
			if r == 0:
				polys.append(PackedInt32Array([0, b0 + s2, b0 + s]))
			elif r == rings - 1:
				polys.append(PackedInt32Array([a0 + s, a0 + s2, b0]))
			elif r % 2 == 0:
				polys.append(PackedInt32Array([a0 + s, a0 + s2, b0 + s]))
				polys.append(PackedInt32Array([a0 + s2, b0 + s2, b0 + s]))
			else:
				polys.append(PackedInt32Array([a0 + s, a0 + s2, b0 + s2]))
				polys.append(PackedInt32Array([a0 + s, b0 + s2, b0 + s]))
	_poly(points, polys, color, o, 25.0 if rough > 0.12 else 180.0)


func lathe(profile: Array, pos: Vector3, color: String, o := {}) -> void:
	var sides: int = o.get("sides", 16)
	var closed: bool = profile[0].is_equal_approx(profile[-1]) and profile.size() > 3
	var count := profile.size() - (1 if closed else 0)
	var basis := Basis.from_euler((o.get("rot", Vector3.ZERO) as Vector3) * (PI / 180.0))
	var points := PackedVector3Array()
	for i in count:
		for s in sides:
			var a := TAU * s / sides
			points.append(pos + basis * Vector3(cos(a) * profile[i].x, profile[i].y, sin(a) * profile[i].x))
	var polys: Array[PackedInt32Array] = []
	for i in (count if closed else count - 1):
		var j := (i + 1) % count
		for s in sides:
			var t := (s + 1) % sides
			if profile[i].x < 0.0005:
				polys.append(PackedInt32Array([i * sides, j * sides + s, j * sides + t]))
			elif profile[j].x < 0.0005:
				polys.append(PackedInt32Array([i * sides + s, j * sides, i * sides + t]))
			else:
				polys.append(PackedInt32Array([i * sides + s, j * sides + s, j * sides + t, i * sides + t]))
	if not closed:
		for end in [0, count - 1]:
			if profile[end].x > 0.0005 and not o.get("open", false):
				var cap := PackedInt32Array()
				for s in sides:
					cap.append(end * sides + (s if end == 0 else sides - 1 - s))
				polys.append(cap)
	_poly(points, polys, color, o, o.get("crease", 32.0))


func prism(outline: Array, depth: float, pos: Vector3, color: String, o := {}) -> void:
	var axis: String = o.get("axis", "z")
	var flat := PackedVector2Array(outline)
	if Geometry2D.is_polygon_clockwise(flat):
		flat.reverse()
	var n := flat.size()
	var b: float = o.get("bevel", minf(bevel, depth * 0.3))
	var inset := PackedVector2Array()
	for i in n:
		var d0 := (flat[i] - flat[i - 1]).normalized()
		var d1 := (flat[(i + 1) % n] - flat[i]).normalized()
		var m := (Vector2(-d0.y, d0.x) + Vector2(-d1.y, d1.x))
		inset.append(flat[i] + m * (b / maxf(0.35, 1.0 + d0.dot(d1))))
	var half := depth * 0.5
	var basis := Basis.from_euler((o.get("rot", Vector3.ZERO) as Vector3) * (PI / 180.0))
	var levels: Array = [[inset, -half], [flat, -half + b], [flat, half - b], [inset, half]] if b > 0.0 else [[flat, -half], [flat, half]]
	var points := PackedVector3Array()
	for level: Array in levels:
		for p: Vector2 in level[0]:
			var q: Vector3
			match axis:
				"x": q = Vector3(level[1], p.y, p.x)
				"y": q = Vector3(p.x, level[1] + half, p.y)
				_: q = Vector3(p.x, p.y, level[1])
			points.append(pos + basis * q)
	var polys: Array[PackedInt32Array] = []
	for l in levels.size() - 1:
		for i in n:
			var j := (i + 1) % n
			polys.append(PackedInt32Array([l * n + i, l * n + j, (l + 1) * n + j, (l + 1) * n + i]))
	var tris := Geometry2D.triangulate_polygon(levels[0][0])
	var last := (levels.size() - 1) * n
	for t in range(0, tris.size(), 3):
		var c := tris[t + 2]
		var a := tris[t]
		var m := tris[t + 1]
		if (flat[m] - flat[a]).cross(flat[c] - flat[a]) < 0:
			var s := m
			m = c
			c = s
		polys.append(PackedInt32Array([a, c, m]))
		polys.append(PackedInt32Array([last + a, last + m, last + c]))
	_poly(points, polys, color, o, 20.0)


func loft(sections: Array, color: String, o := {}) -> void:
	var n: int = sections[0].size()
	var points := PackedVector3Array()
	for section: Array in sections:
		for p: Vector3 in section:
			points.append(p)
	var polys: Array[PackedInt32Array] = []
	for l in sections.size() - 1:
		for i in n:
			var j := (i + 1) % n
			polys.append(PackedInt32Array([l * n + i, l * n + j, (l + 1) * n + j, (l + 1) * n + i]))
	if not o.get("open", false):
		var first := PackedInt32Array()
		var last := PackedInt32Array()
		for i in n:
			first.append(n - 1 - i)
			last.append((sections.size() - 1) * n + i)
		polys.append(first)
		polys.append(last)
	_poly(points, polys, color, o, o.get("crease", 38.0))


func tube(path: Array, radius: Variant, color: String, o := {}) -> void:
	var sides: int = o.get("sides", 8)
	var line: Array = path
	if o.get("smooth", 0) > 0:
		line = smooth_path(path, o.smooth)
	var sections: Array = []
	var side := Vector3.ZERO
	for i in line.size():
		var forward: Vector3 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = forward.cross(Vector3.UP if absf(forward.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - forward * side.dot(forward)).normalized()
		var up := side.cross(forward)
		var r: float
		if radius is Array:
			r = lerpf(radius[int(float(i) / line.size() * radius.size())], radius[-1], 0.0)
		else:
			r = radius
		var ring: Array = []
		for s in sides:
			var a := TAU * s / sides
			ring.append(line[i] + (side * cos(a) + up * sin(a)) * r)
		sections.append(ring)
	var options := o.duplicate()
	options["crease"] = 75.0 if sides > 4 else 30.0
	loft(sections, color, options)


static func smooth_path(path: Array, steps: int) -> Array:
	var out: Array = []
	for i in path.size() - 1:
		var p0: Vector3 = path[maxi(i - 1, 0)]
		var p3: Vector3 = path[mini(i + 2, path.size() - 1)]
		for s in steps:
			out.append((path[i] as Vector3).cubic_interpolate(path[i + 1], p0, p3, float(s) / steps))
	out.append(path[-1])
	return out


## Folha com dois lados, sem espessura (vidro, papel, cartaz). Pontos no sentido anti-horário.
func sheet(points: Array, color: String, double_sided := true) -> void:
	var v := PackedVector3Array(points)
	var ids := PackedInt32Array(range(points.size()))
	var normal := (v[1] - v[0]).cross(v[2] - v[0]).normalized()
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(normal)
	_emit(v, n, [ids], color, {})
	if double_sided:
		ids.reverse()
		n.fill(-normal)
		_emit(v, n, [ids], color, {})


## Chapa ondulada de verdade: trapézios ao longo de `along`, altura em `up`.
func corrugated(origin: Vector3, along: Vector3, up: Vector3, color: String, pitch := 0.28, depth := 0.04, o := {}) -> void:
	var length := along.length()
	var dir := along / length
	var normal := dir.cross(up.normalized()).normalized()
	var waves := maxi(1, roundi(length / pitch))
	var step := length / waves
	var line: Array[Vector3] = []
	for w in waves:
		var x := w * step
		for k: Vector2 in [Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.5, 1.0), Vector2(0.88, 1.0)]:
			line.append(origin + dir * (x + k.x * step) + normal * depth * k.y)
	line.append(origin + along)
	var v := PackedVector3Array()
	for p in line:
		v.append(p)
		v.append(p + up)
	var polys: Array[PackedInt32Array] = []
	for i in line.size() - 1:
		polys.append(PackedInt32Array([i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1]))
	_poly(v, polys, color, {"sheet": true}.merged(o), 20.0)
	if o.get("double", true):
		var back: Array[PackedInt32Array] = []
		for poly in polys:
			var r := poly.duplicate()
			r.reverse()
			back.append(r)
		_poly(v, back, color, {"sheet": true}.merged(o), 20.0)


# --- colisão e oclusão --------------------------------------------------------

func solid(size: Vector3, pos: Vector3, color: String, o := {}) -> void:
	box(size, pos, color, o)
	col_box(size, pos, o.get("surface", surface_of(color)), o.get("rot", Vector3.ZERO))
	if o.get("occ", false):
		occ_box(size, pos)


func col_box(size: Vector3, pos: Vector3, surface := "concrete", rot := Vector3.ZERO) -> void:
	var local := Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos + Vector3.UP * size.y * 0.5)
	colliders.append({"kind": "box", "size": size, "xf": xf * local, "surface": surface})


func col_cylinder(radius: float, height: float, pos: Vector3, surface := "metal", rot := Vector3.ZERO) -> void:
	var local := Transform3D(Basis.from_euler(rot * (PI / 180.0)), pos + Vector3.UP * height * 0.5)
	colliders.append({"kind": "cylinder", "size": Vector3(radius, height, radius), "xf": xf * local, "surface": surface})


func occ_box(size: Vector3, pos: Vector3) -> void:
	occluders.append({"size": size, "xf": xf * Transform3D(Basis.IDENTITY, pos + Vector3.UP * size.y * 0.5)})


func spec_of(color: String) -> String:
	return palette.get(color, color)


func surface_of(color: String) -> String:
	return SURFACE_OF.get(spec_of(color).get_slice(":", 0), "concrete")


# --- saída -------------------------------------------------------------------

func triangle_count() -> int:
	var total := 0
	for key in buckets:
		total += (buckets[key] as Bucket).i.size() / 3
	return total


static func bucket_mesh(b: Bucket, lods := true) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = b.v
	arrays[Mesh.ARRAY_NORMAL] = b.n
	arrays[Mesh.ARRAY_COLOR] = b.c
	arrays[Mesh.ARRAY_INDEX] = b.i
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	if lods and b.i.size() > 600:
		importer.generate_lods(60.0, 25.0, [])
	return importer.get_mesh()


## Uma malha com uma superfície por material: para adereços e objetos físicos.
## Devolve {mesh, mats} do conjunto de blocos de uma camada ("" = todas as que não são partes).
func to_mesh(of_layer := "", lods := true) -> Dictionary:
	var merged := {}
	for key: String in buckets:
		var bits := key.split("|")
		if (of_layer == "" and bits[1].begins_with("part:")) or (of_layer != "" and bits[1] != of_layer):
			continue
		if not merged.has(bits[0]):
			merged[bits[0]] = Bucket.new()
		var into: Bucket = merged[bits[0]]
		var from: Bucket = buckets[key]
		var base := into.v.size()
		into.v.append_array(from.v)
		into.n.append_array(from.n)
		into.c.append_array(from.c)
		for id in from.i:
			into.i.append(id + base)
	var importer := ImporterMesh.new()
	var mats := PackedStringArray()
	for id: String in merged:
		var b: Bucket = merged[id]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		arrays[Mesh.ARRAY_NORMAL] = b.n
		arrays[Mesh.ARRAY_COLOR] = b.c
		arrays[Mesh.ARRAY_INDEX] = b.i
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, id, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		mats.append(id)
	if lods:
		importer.generate_lods(60.0, 25.0, [])
	return {"mesh": importer.get_mesh(), "mats": mats}


func bounds() -> AABB:
	var box_out := AABB()
	var first := true
	for key in buckets:
		for p in (buckets[key] as Bucket).v:
			if first:
				box_out = AABB(p, Vector3.ZERO)
				first = false
			else:
				box_out = box_out.expand(p)
	return box_out


# --- miolo -------------------------------------------------------------------

static func _make_box_polys() -> void:
	var p := PackedVector3Array()
	for axis in 3:
		for bits in 8:
			var q := Vector3(1 if bits & 1 else -1, 1 if bits & 2 else -1, 1 if bits & 4 else -1)
			q *= 0.8
			q[axis] = signf(q[axis])
			p.append(q)
	var add := func(ids: PackedInt32Array) -> void:
		var centre := Vector3.ZERO
		for id in ids:
			centre += p[id]
		if (p[ids[1]] - p[ids[0]]).cross(p[ids[2]] - p[ids[0]]).dot(centre) < 0:
			ids.reverse()
		_box_polys.append(ids)
	for axis in 3:
		var a := 1 << ((axis + 1) % 3)
		var b := 1 << ((axis + 2) % 3)
		for side in 2:
			var s := axis * 8 + (side << axis)
			add.call(PackedInt32Array([s, s + a, s + a + b, s + b]))
	for axis in 3:          # arestas paralelas a cada eixo
		var u := (axis + 1) % 3
		var w := (axis + 2) % 3
		for corner in 4:
			var bits := ((corner & 1) << u) | ((corner >> 1) << w)
			var along := 1 << axis
			add.call(PackedInt32Array([u * 8 + bits, u * 8 + bits + along, w * 8 + bits + along, w * 8 + bits]))
	for bits in 8:
		add.call(PackedInt32Array([bits, 8 + bits, 16 + bits]))


## Polígonos com índices em comum; normais suavizadas por ângulo.
func _poly(points: PackedVector3Array, polys: Array[PackedInt32Array], color: String, o: Dictionary, crease: float) -> void:
	var face := PackedVector3Array()
	var volume := 0.0
	var origin := points[0]
	for poly in polys:
		var normal := Vector3.ZERO
		for k in range(1, poly.size() - 1):
			normal += (points[poly[k]] - points[poly[0]]).cross(points[poly[k + 1]] - points[poly[0]])
		volume += normal.dot(points[poly[0]] - origin)
		face.append(normal)
	if volume < 0.0 and not o.get("sheet", false):
		for i in polys.size():
			polys[i].reverse()
			face[i] = -face[i]
	var around: Array[PackedInt32Array] = []
	around.resize(points.size())
	for i in polys.size():
		for id in polys[i]:
			around[id].append(i)
	var limit := cos(deg_to_rad(crease))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ids := {}
	var out: Array[PackedInt32Array] = []
	for i in polys.size():
		var mine := face[i].normalized()
		if mine == Vector3.ZERO:
			continue
		var poly := PackedInt32Array()
		for id in polys[i]:
			var sum := Vector3.ZERO
			for other in around[id]:
				if face[other].normalized().dot(mine) >= limit:
					sum += face[other]
			var normal := sum.normalized()
			var key := [id, (normal * 50.0).round()]
			if not ids.has(key):
				ids[key] = v.size()
				v.append(points[id])
				n.append(normal)
			poly.append(ids[key])
		out.append(poly)
	_emit(v, n, out, color, o)


func _emit(points: PackedVector3Array, normals: PackedVector3Array, polys: Array, color: String, o: Dictionary) -> void:
	var spec := spec_of(color)
	var tint := Color.WHITE
	var id := spec
	if ":" in spec:
		id = spec.get_slice(":", 0)
		tint = Color(spec.get_slice(":", 1))
	var vary: float = o.get("vary", 0.0)
	if vary > 0.0:
		var k := 1.0 - rng.randf() * vary * 0.5
		tint = Color(tint.r * k, tint.g * k, tint.b * k)
	var fade: float = o.get("fade", 0.0)
	var low := INF
	var high := -INF
	var centre := Vector3.ZERO
	var moved := PackedVector3Array()
	moved.resize(points.size())
	for i in points.size():
		moved[i] = xf * points[i]
		centre += moved[i]
		low = minf(low, moved[i].y)
		high = maxf(high, moved[i].y)
	centre /= points.size()
	var key := id + "|" + layer
	if chunk > 0.0:
		var side := chunk if layer == "main" else chunk * 0.5
		key += "|%d|%d|%d" % [floori(centre.x / side), floori(centre.z / side), 0 if centre.y > -0.3 else 1]
	if not buckets.has(key):
		buckets[key] = Bucket.new()
	var b: Bucket = buckets[key]
	var base := b.v.size()
	b.v.append_array(moved)
	var normal_basis := xf.basis.inverse().transposed()
	var flipped := xf.basis.determinant() < 0.0
	for i in points.size():
		b.n.append((normal_basis * normals[i]).normalized())
		var shade := tint
		if fade > 0.0:
			var k := 1.0 - fade * (1.0 - (moved[i].y - low) / maxf(high - low, 0.001))
			shade = Color(tint.r * k, tint.g * k, tint.b * k)
		b.c.append(shade)
	# A Godot considera frente o sentido horário: inverte aqui, uma vez só.
	for poly: PackedInt32Array in polys:
		for k in range(1, poly.size() - 1):
			b.i.append(base + poly[0])
			if flipped:
				b.i.append(base + poly[k])
				b.i.append(base + poly[k + 1])
			else:
				b.i.append(base + poly[k + 1])
				b.i.append(base + poly[k])
