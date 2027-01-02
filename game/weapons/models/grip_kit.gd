class_name GripKit
extends ModelKit
## Punho, gatilho e guarda-mato usados pela maioria das armas longas.

## Punho de pistola: seções arredondadas de cima (y 0,034) até embaixo, com ondas para os dedos.
func pistol_grip(color: String, lean := 0.34, bottom := -0.082, width := 0.029, deep := 0.046) -> void:
	var sections: Array = []
	var steps: int = 14
	for i in steps + 1:
		var t: float = float(i) / steps
		var y: float = lerpf(0.034, bottom, t)
		var z: float = (-0.02 - y) * lean
		var wave: float = sin((t - 0.12) * TAU * 2.6) * 0.0016 * smoothstep(0.1, 0.3, t)
		var d: float = deep * (1.0 + 0.16 * pow(1.0 - t, 3.0)) * 0.5
		var w: float = width * (0.92 + 0.14 * sin(t * PI)) * 0.5
		var ring: Array = []
		for s in 20:
			var a: float = TAU * s / 20.0
			var c: float = cos(a)
			var v: float = sin(a)
			var front: float = wave if v < 0.0 else 0.0
			ring.append(Vector3(signf(c) * pow(absf(c), 0.7) * w, y, z + signf(v) * pow(absf(v), 0.8) * (d + front)))
		sections.append(ring)
	loft(sections, color)
	# Base e painéis texturizados.
	box(Vector3(width * 0.8, 0.003, deep * 0.78), Vector3(0, bottom - 0.002, (-0.02 - bottom) * lean), "black")
	for i in 9:
		var y: float = -0.012 - i * 0.0062
		mirror(func() -> void:
			box(Vector3(0.0016, 0.0034, 0.024), Vector3(width * 0.497, y, (-0.02 - y) * lean + 0.001), "rubber", {"bevel": 0.0005}))


func trigger_group(z: float, top: float, color: String) -> void:
	tube([Vector3(0, top, z - 0.026), Vector3(0, top - 0.018, z - 0.0255), Vector3(0, top - 0.027, z - 0.02), Vector3(0, top - 0.030, z - 0.006), Vector3(0, top - 0.030, z + 0.014), Vector3(0, top - 0.025, z + 0.028)],
		0.0028, color, {"sides": 8})
	part("trigger", Vector3(0, top + 0.004, z), func() -> void:
		var outline: Array = []
		for i in 7:
			var t: float = i / 6.0
			outline.append(Vector2(-0.004 - sin(t * PI) * -0.0035 - t * 0.003, -t * 0.026))
		for i in 7:
			var t: float = 1.0 - i / 6.0
			outline.append(Vector2(0.0012 + sin(t * PI) * 0.0035 - t * 0.0045, -t * 0.026))
		prism(outline, 0.0068, Vector3.ZERO, "dark_steel", {"axis": "x", "bevel": 0.001}))


## Cano com bocal: anel oco na ponta, para a boca ter fundo.
func barrel(z0: float, z1: float, y: float, radius: float, tip := 0.0, color := "black") -> void:
	var end: float = tip if tip > 0.0 else radius
	cylinder(Vector3(0, y, z0), Vector3(0, y, z1 + 0.004), radius, color, {"top": end, "sides": 24})
	lathe([Vector2(0.0042, 0.0), Vector2(end - 0.001, 0.0), Vector2(end, 0.001), Vector2(end, 0.012), Vector2(0.0042, 0.012), Vector2(0.0042, 0.0)],
		Vector3(0, y, z1), color, {"rot": Vector3(90, 0, 0)})
	cylinder(Vector3(0, y, z1 + 0.0042), Vector3(0, y, z1 + 0.0036), 0.0043, "void")


## Carregador curvo: fatias inclinadas, com nervuras, e dois cartuchos no topo.
func curved_mag(length: float, deep: float, width: float, curve: float, color: String, steps := 16) -> void:
	var front: Array = []
	var back: Array = []
	for i in steps + 1:
		var t: float = float(i) / steps
		var z: float = -curve * t * t
		front.append(Vector2(z - deep * 0.5, 0.03 - (length + 0.03) * t - 0.01 * t))
		back.append(Vector2(z + deep * 0.5, 0.03 - (length + 0.03) * t))
	back.reverse()
	prism(front + back, width, Vector3.ZERO, color, {"axis": "x", "bevel": 0.002})
	for i in 5:
		var t: float = 0.42 + i * 0.11
		var y: float = 0.03 - (length + 0.035) * t
		box(Vector3(width + 0.0022, 0.0042, deep * 0.66), Vector3(0, y, -curve * t * t), color, {"bevel": 0.0009, "rot": Vector3(-rad_to_deg(2.0 * curve * t / length), 0, 0)})
	box(Vector3(width + 0.004, 0.010, deep + 0.007), Vector3(0, -length - 0.016, -curve - 0.001), color, {"bevel": 0.002, "rot": Vector3(-rad_to_deg(2.0 * curve / length), 0, 0)})
	for side: float in [-1.0, 1.0]:
		cartridge(Vector3(side * width * 0.16, 0.0315 + side * 0.002, deep * 0.42), 0.0046, deep * 0.62)


## Cartucho deitado, ponta em -Z.
func cartridge(from: Vector3, radius: float, length: float) -> void:
	at(from, Vector3(-90, 0, 0), func() -> void:
		lathe([Vector2(0, 0), Vector2(radius, 0), Vector2(radius, length * 0.9), Vector2(radius * 0.62, length), Vector2(0, length)], Vector3.ZERO, "brass", {"sides": 14})
		lathe([Vector2(0, 0), Vector2(radius * 0.6, 0), Vector2(radius * 0.56, length * 0.16), Vector2(radius * 0.3, length * 0.32), Vector2(0, length * 0.38)], Vector3(0, length * 0.99, 0), "copper", {"sides": 14}))


## Miras abertas altas: alça com furo e massa com orelhas. y é o topo do trilho, h a linha de mira.
func iron_sights(rear: float, front: float, y: float, h: float) -> void:
	part("irons", Vector3.ZERO, func() -> void:
		box(Vector3(0.024, 0.009, 0.022), Vector3(0, y, rear), "black")
		mirror(func() -> void:
			box(Vector3(0.0035, h - 0.006, 0.010), Vector3(0.0085, y + 0.007, rear), "black", {"taper": Vector2(1.0, 0.7)}))
		lathe([Vector2(0.0056, -0.0012), Vector2(0.0073, -0.0012), Vector2(0.0078, -0.0006), Vector2(0.0078, 0.0006), Vector2(0.0073, 0.0012), Vector2(0.0056, 0.0012), Vector2(0.0056, -0.0012)],
			Vector3(0, y + h, rear), "black", {"rot": Vector3(90, 0, 0), "sides": 28})
		cylinder(Vector3(0.010, y + 0.013, rear), Vector3(0.0165, y + 0.013, rear), 0.005, "black", {"sides": 16})
		box(Vector3(0.022, 0.009, 0.020), Vector3(0, y, front), "black")
		box(Vector3(0.012, h - 0.014, 0.008), Vector3(0, y + 0.007, front), "black")
		cylinder(Vector3(0, y + h - 0.010, front), Vector3(0, y + h - 0.0002, front), 0.00085, "black", {"sides": 10, "bevel": 0.0})
		mirror(func() -> void:
			tube([Vector3(0.0045, y + h - 0.009, front), Vector3(0.0092, y + h - 0.004, front), Vector3(0.0105, y + h + 0.003, front), Vector3(0.0088, y + h + 0.009, front)], [0.0022, 0.0022, 0.002, 0.0016], "black", {"sides": 8})))
	part("irons_folded", Vector3.ZERO, func() -> void:
		for z: float in [rear, front]:
			box(Vector3(0.024, 0.008, 0.024), Vector3(0, y, z), "black")
			box(Vector3(0.018, 0.005, 0.034), Vector3(0, y + 0.0075, z + 0.008), "black")
			cylinder(Vector3(-0.013, y + 0.010, z - 0.006), Vector3(0.013, y + 0.010, z - 0.006), 0.0028, "dark_steel"))


## Coronha vazada com chapa de borracha. z0 é o começo, z1 a soleira.
func open_stock(z0: float, z1: float, y: float, color: String) -> void:
	prism(rounded([Vector2(z0, y - 0.021), Vector2(z0, y + 0.018), Vector2(z1 - 0.01, y + 0.022), Vector2(z1, y + 0.016), Vector2(z1, y - 0.022)], 0.005), 0.040, Vector3.ZERO, color, {"axis": "x", "bevel": 0.006})
	prism(rounded([Vector2(z1 - 0.034, y - 0.012), Vector2(z1, y - 0.012), Vector2(z1, y - 0.106), Vector2(z1 - 0.020, y - 0.108), Vector2(z1 - 0.036, y - 0.088)], 0.005), 0.032, Vector3.ZERO, color, {"axis": "x", "bevel": 0.005})
	prism(rounded([Vector2(z0 + 0.012, y - 0.014), Vector2(z1 - 0.02, y - 0.060), Vector2(z1 - 0.02, y - 0.088), Vector2(z0 + 0.004, y - 0.034)], 0.004), 0.026, Vector3.ZERO, color, {"axis": "x", "bevel": 0.004})
	prism(rounded([Vector2(z1, y + 0.020), Vector2(z1 + 0.014, y + 0.014), Vector2(z1 + 0.016, y - 0.050), Vector2(z1 + 0.012, y - 0.110), Vector2(z1, y - 0.108)], 0.004), 0.036, Vector3.ZERO, "rubber", {"axis": "x", "bevel": 0.004})
	box(Vector3(0.018, 0.007, 0.045), Vector3(0, y - 0.029, z0 + 0.045), "black", {"bevel": 0.002})
	for side: float in [-1.0, 1.0]:
		cylinder(Vector3(side * 0.016, y - 0.075, z1 - 0.018), Vector3(side * 0.0178, y - 0.075, z1 - 0.018), 0.007, "dark_steel")
