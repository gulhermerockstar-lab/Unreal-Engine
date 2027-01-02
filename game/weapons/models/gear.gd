extends GripKit
## Acessórios, granada e faca. A origem de cada peça é o encaixe.

const EYE := {"holo": Vector3(0, 0.0386, 0.135), "scope": Vector3(0, 0.0378, 0.138), "scope_long": Vector3(0, 0.0378, 0.158)}
var piece := ""


func build() -> void:
	call(piece)


func holo() -> void:
	box(Vector3(0.030, 0.010, 0.074), Vector3(0, -0.006, 0.004), "black", {"bevel": 0.002})
	box(Vector3(0.036, 0.014, 0.060), Vector3(0, 0.003, 0.008), "black", {"bevel": 0.003})
	mirror(func() -> void:
		prism(rounded([Vector2(-0.026, 0.012), Vector2(0.036, 0.012), Vector2(0.034, 0.030), Vector2(0.006, 0.060), Vector2(-0.018, 0.060), Vector2(-0.024, 0.052)], 0.004), 0.0030, Vector3(0.0195, 0, 0), "black", {"axis": "x", "bevel": 0.001})
		screw(Vector3(0.0211, 0.020, 0.022), 1.0, 0.0034))
	prism(rounded([Vector2(-0.0205, 0.0575), Vector2(0.0205, 0.0575), Vector2(0.0190, 0.0620), Vector2(-0.0190, 0.0620)], 0.002), 0.026, Vector3(0, 0, -0.006), "black", {"bevel": 0.0012})
	box(Vector3(0.036, 0.0045, 0.020), Vector3(0, 0.0165, -0.012), "black")
	for i in 2:
		cylinder(Vector3(-0.007 + i * 0.014, 0.0135, 0.0375), Vector3(-0.007 + i * 0.014, 0.0135, 0.0392), 0.0042, "rubber")
	cylinder(Vector3(0.016, -0.001, 0.010), Vector3(0.0245, -0.001, 0.010), 0.0058, "dark_steel")
	box(Vector3(0.0035, 0.006, 0.026), Vector3(0.0245, -0.004, 0.018), "dark_steel")
	_pane(Vector3(0, 0.0390, -0.012), Vector2(0.0365, 0.0370), "holo_lens")


func scope() -> void:
	_scope_body(0.0140, 0.0195, -0.130)


func scope_long() -> void:
	_scope_body(0.0160, 0.0275, -0.235)


func _scope_body(tube_r: float, front_r: float, front: float) -> void:
	var y: float = 0.0378
	var end: float = 0.082 if front > -0.2 else 0.102
	var start: float = front * 0.55
	cylinder(Vector3(0, y, end - 0.05), Vector3(0, y, start), tube_r, "black", {"sides": 32})
	lathe([Vector2(0, 0), Vector2(front_r - 0.001, 0), Vector2(front_r, 0.001), Vector2(front_r, -front * 0.30), Vector2(tube_r, -front * 0.48), Vector2(0, -front * 0.48)], Vector3(0, y, front), "black", {"rot": Vector3(90, 0, 0), "sides": 36})
	lathe([Vector2(front_r - 0.0025, 0.0), Vector2(front_r + 0.0006, 0.0), Vector2(front_r + 0.0014, 0.001), Vector2(front_r + 0.0014, 0.010), Vector2(front_r - 0.0025, 0.010), Vector2(front_r - 0.0025, 0.0)], Vector3(0, y, front - 0.008), "black", {"rot": Vector3(90, 0, 0), "sides": 36})
	_disc(Vector3(0, y, front - 0.0015), front_r - 0.002, "coated", -1.0)
	# Torres de regulagem com serrilha
	for turn: float in [0.0, -90.0]:
		at(Vector3(0, y, end - 0.100), Vector3(0, 0, turn), func() -> void:
			cylinder(Vector3(0, tube_r - 0.003, 0), Vector3(0, tube_r + 0.005, 0), 0.0105, "black")
			cylinder(Vector3(0, tube_r + 0.005, 0), Vector3(0, tube_r + 0.017, 0), 0.0092, "black", {"bevel": 0.0014})
			for i in 18:
				var a: float = TAU * i / 18.0
				box(Vector3(0.0013, 0.0085, 0.0013), Vector3(cos(a) * 0.0092, tube_r + 0.0062, sin(a) * 0.0092), "dark_steel", {"bevel": 0.0004, "rot": Vector3(0, -rad_to_deg(a), 0)})
			cylinder(Vector3(0, tube_r + 0.0168, 0), Vector3(0, tube_r + 0.0174, 0), 0.0040, "white"))
	cylinder(Vector3(-tube_r + 0.003, y, end - 0.100), Vector3(-tube_r - 0.010, y, end - 0.100), 0.0095, "black", {"bevel": 0.0014})
	for z: float in [end - 0.062, start + 0.012]:
		lathe([Vector2(tube_r - 0.001, -0.008), Vector2(tube_r + 0.0032, -0.008), Vector2(tube_r + 0.0042, -0.007), Vector2(tube_r + 0.0042, 0.007), Vector2(tube_r + 0.0032, 0.008), Vector2(tube_r - 0.001, 0.008), Vector2(tube_r - 0.001, -0.008)], Vector3(0, y, z), "gunmetal", {"rot": Vector3(90, 0, 0), "sides": 32})
		box(Vector3(0.020, y - tube_r + 0.002, 0.016), Vector3(0, -0.002, z), "gunmetal", {"bevel": 0.002})
		box(Vector3(0.033, 0.010, 0.018), Vector3(0, -0.006, z), "gunmetal", {"bevel": 0.002})
		mirror(func() -> void:
			box(Vector3(0.007, 0.010, 0.014), Vector3(tube_r + 0.0050, y - 0.005, z), "gunmetal")
			cylinder(Vector3(tube_r + 0.0050, y + 0.004, z), Vector3(tube_r + 0.0050, y + 0.0062, z), 0.0026, "dark_steel"))
	# A ocular é um nó à parte: no zoom, só ela fica visível em volta da lente
	part("ocular", Vector3(0, y, end), func() -> void:
		lathe([Vector2(0.0185, 0.0), Vector2(0.0205, 0.0), Vector2(0.0215, -0.001), Vector2(0.0215, -0.030), Vector2(tube_r, -0.052), Vector2(tube_r - 0.002, -0.052), Vector2(0.0185, -0.028), Vector2(0.0185, 0.0)], Vector3.ZERO, "black", {"rot": Vector3(90, 0, 0), "sides": 48})
		for i in 30:
			at(Vector3.ZERO, Vector3(0, 0, 12.0 * i), func() -> void:
				box(Vector3(0.0016, 0.0009, 0.012), Vector3(0, 0.0212, -0.020), "rubber", {"bevel": 0.0003}))
		_disc(Vector3(0, 0, -0.003), 0.0188, "scope_lens", 1.0))


func suppressor() -> void:
	lathe([Vector2(0.0055, 0.0), Vector2(0.0165, 0.0), Vector2(0.0185, 0.002), Vector2(0.0185, 0.150), Vector2(0.0170, 0.1535), Vector2(0.0125, 0.158), Vector2(0.0125, 0.172), Vector2(0.0055, 0.172), Vector2(0.0055, 0.0)], Vector3(0, 0, -0.172), "black", {"rot": Vector3(90, 0, 0), "sides": 36})
	cylinder(Vector3(0, 0, -0.166), Vector3(0, 0, -0.168), 0.0057, "void")
	for z: float in [-0.022, -0.030, -0.158]:
		lathe([Vector2(0.0180, -0.0012), Vector2(0.0190, -0.0005), Vector2(0.0190, 0.0005), Vector2(0.0180, 0.0012), Vector2(0.0180, -0.0012)], Vector3(0, 0, z), "dark_steel", {"rot": Vector3(90, 0, 0), "sides": 36})


func compensator() -> void:
	lathe([Vector2(0.0058, 0.0), Vector2(0.0122, 0.0), Vector2(0.0134, 0.0012), Vector2(0.0134, 0.052), Vector2(0.0110, 0.056), Vector2(0.0058, 0.056), Vector2(0.0058, 0.0)], Vector3(0, 0, -0.056), "dark_steel", {"rot": Vector3(90, 0, 0), "sides": 32})
	cylinder(Vector3(0, 0, -0.050), Vector3(0, 0, -0.052), 0.0060, "void")
	for i in 3:
		for turn: float in [-52.0, 0.0, 52.0]:
			at(Vector3(0, 0, -0.014 - i * 0.013), Vector3(0, 0, turn), func() -> void:
				box(Vector3(0.0090, 0.0012, 0.0066), Vector3(0, 0.0126, 0), "void", {"bevel": 0.0}))


func foregrip() -> void:
	box(Vector3(0.026, 0.012, 0.050), Vector3(0, -0.012, 0), "black", {"bevel": 0.002})
	var sections: Array = []
	for i in 13:
		var t: float = i / 12.0
		var r: float = 0.0150 + 0.0014 * sin(t * TAU * 2.0) + (0.002 if t > 0.92 else 0.0)
		var ring: Array = []
		for s in 20:
			var a: float = TAU * s / 20.0
			ring.append(Vector3(cos(a) * r, -0.008 - t * 0.078, sin(a) * r * 1.15 + t * 0.006))
		sections.append(ring)
	loft(sections, "polymer")
	for i in 7:
		lathe([Vector2(0.0150, -0.0012), Vector2(0.0170, 0.0), Vector2(0.0150, 0.0012), Vector2(0.0150, -0.0012)], Vector3(0, -0.026 - i * 0.0075, 0.0015 + i * 0.0006), "rubber", {"sides": 22})


func light() -> void:
	box(Vector3(0.016, 0.010, 0.036), Vector3(0, -0.006, 0.0), "black", {"bevel": 0.002})
	at(Vector3(0.012, -0.006, 0), Vector3.ZERO, _light_body)


## Na pistola a lanterna vai por baixo do cano.
func light_under() -> void:
	box(Vector3(0.022, 0.008, 0.034), Vector3(0, -0.008, 0.004), "black", {"bevel": 0.002})
	at(Vector3(0, -0.018, 0.012), Vector3.ZERO, _light_body)


func _light_body() -> void:
	cylinder(Vector3(0, 0, 0.034), Vector3(0, 0, -0.030), 0.0105, "black", {"bevel": 0.0015})
	lathe([Vector2(0.0102, 0.0), Vector2(0.0130, 0.0), Vector2(0.0138, 0.001), Vector2(0.0138, 0.016), Vector2(0.0108, 0.026), Vector2(0.0102, 0.026), Vector2(0.0102, 0.0)], Vector3(0, 0, -0.052), "black", {"rot": Vector3(90, 0, 0)})
	_disc(Vector3(0, 0, -0.048), 0.0106, "lamp", -1.0)
	cylinder(Vector3(0, 0, 0.034), Vector3(0, 0, 0.040), 0.0080, "rubber")


func grenade() -> void:
	lathe([Vector2(0, -0.038), Vector2(0.014, -0.0375), Vector2(0.024, -0.031), Vector2(0.0295, -0.018), Vector2(0.031, -0.002), Vector2(0.029, 0.014), Vector2(0.022, 0.027), Vector2(0.013, 0.033), Vector2(0, 0.0335)], Vector3.ZERO, "green", {"sides": 36})
	for y: float in [-0.019, -0.002, 0.014]:
		var r: float = 0.0300 - absf(y) * 0.06
		lathe([Vector2(r, -0.0012), Vector2(r + 0.0013, 0), Vector2(r, 0.0012), Vector2(r, -0.0012)], Vector3(0, y, 0), "green", {"sides": 36})
	lathe([Vector2(0.0301, 0), Vector2(0.0303, 0.0045), Vector2(0.0285, 0.0045), Vector2(0.0285, 0), Vector2(0.0301, 0)], Vector3(0, 0.0055, 0), "brass", {"sides": 36})
	cylinder(Vector3(0, 0.030, 0), Vector3(0, 0.044, 0), 0.0115, "dark_steel")
	box(Vector3(0.016, 0.012, 0.018), Vector3(0, 0.043, 0), "dark_steel", {"bevel": 0.002})
	part("spoon", Vector3(0, 0.054, 0.006), func() -> void:
		prism([Vector2(-0.016, 0.002), Vector2(0.010, 0.002), Vector2(0.022, -0.006), Vector2(0.030, -0.028), Vector2(0.032, -0.062), Vector2(0.029, -0.062), Vector2(0.027, -0.028), Vector2(0.020, -0.008), Vector2(0.009, 0.0), Vector2(-0.016, 0.0)], 0.011, Vector3.ZERO, "steel", {"axis": "x", "bevel": 0.0005}))
	part("pin", Vector3(-0.009, 0.049, 0), func() -> void:
		cylinder(Vector3(0.022, 0, 0), Vector3(-0.003, 0, 0), 0.0012, "steel")
		var ring: Array = []
		for i in 21:
			var a: float = TAU * i / 20.0
			ring.append(Vector3(-0.004, -0.0125 + cos(a) * 0.0125, sin(a) * 0.0125))
		tube(ring, 0.0011, "steel", {"sides": 8}))


func knife() -> void:
	# Lâmina: losango que afina até a ponta; o fio fica claro
	var blade: Array = []
	for i in 13:
		var t: float = i / 12.0
		var z: float = -0.062 - t * 0.160
		var high: float = 0.0125 * (1.0 - smoothstep(0.55, 1.0, t) * 0.95)
		var low: float = -0.0145 * (1.0 - pow(t, 5.0) * 0.98)
		var w: float = 0.0024 * (1.0 - t * t * 0.9)
		blade.append([Vector3(0, high, z), Vector3(w, high * 0.55, z), Vector3(w, lerpf(low, high, 0.42), z), Vector3(0.0002, low, z), Vector3(-0.0002, low, z), Vector3(-w, lerpf(low, high, 0.42), z), Vector3(-w, high * 0.55, z)])
	loft(blade, "steel")
	mirror(func() -> void:
		box(Vector3(0.0006, 0.0030, 0.080), Vector3(0.0022, 0.0020, -0.110), "dark_steel", {"bevel": 0.0002}))
	prism(rounded([Vector2(-0.0055, -0.026), Vector2(0.0055, -0.026), Vector2(0.0065, 0.0), Vector2(0.0055, 0.022), Vector2(-0.0055, 0.022), Vector2(-0.0065, 0.0)], 0.003), 0.006, Vector3(0, 0, -0.060), "black", {"bevel": 0.0014})
	var handle: Array = []
	for i in 17:
		var t: float = i / 16.0
		var swell: float = 1.0 + 0.10 * sin(t * PI * 5.0) + (0.15 if i == 16 else 0.0)
		var ring: Array = []
		for s in 18:
			var a: float = TAU * s / 18.0
			ring.append(Vector3(cos(a) * 0.0105 * swell, sin(a) * 0.0155 * swell, -0.057 + t * 0.118))
		handle.append(ring)
	loft(handle, "rubber")
	cylinder(Vector3(0, 0, 0.060), Vector3(0, 0, 0.068), 0.011, "dark_steel", {"bevel": 0.002})


## Vidro plano de dois lados, virado para o olho.
func _pane(center: Vector3, size: Vector2, color: String) -> void:
	var h := size * 0.5
	var n := Vector3(0, 0, 1)
	_quad(center + Vector3(-h.x, -h.y, 0), center + Vector3(h.x, -h.y, 0), center + Vector3(h.x, h.y, 0), center + Vector3(-h.x, h.y, 0), n, n, n, n, color, 0.0)


func _disc(center: Vector3, radius: float, color: String, side: float) -> void:
	var n := Vector3(0, 0, side)
	for i in 32:
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		_tri(center, center + Vector3(cos(a), sin(a), 0) * radius, center + Vector3(cos(b), sin(b), 0) * radius, n, n, n, color, 0.0)
