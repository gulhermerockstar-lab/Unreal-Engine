extends MeshKit


func build() -> void:
	# Caminhão de carga: chassi, cabine e carroceria de madeira.
	for x in [-0.42, 0.42]:
		box(Vector3(0.1, 0.22, 7.2), Vector3(x, 0.72, 0.2), "dark")
	for z in [-2.4, 1.7, 2.9]:
		cylinder(Vector3(-0.95, 0.52, z), Vector3(0.95, 0.52, z), 0.07, "rust", {"sides": 12})
		for x in [-1.0, 1.0]:
			lathe([Vector2(0.27, 0.0), Vector2(0.47, 0.0), Vector2(0.515, 0.04), Vector2(0.52, 0.24), Vector2(0.48, 0.28), Vector2(0.27, 0.28), Vector2(0.27, 0.0)], Vector3(x * 0.84, 0.52, z), "rubber", {"sides": 30, "rot": Vector3(0, 0, -90 * x)})
			lathe([Vector2(0, 0.14), Vector2(0.1, 0.17), Vector2(0.12, 0.08), Vector2(0.24, 0.05), Vector2(0.28, 0.22), Vector2(0.28, 0.02), Vector2(0, 0.02)], Vector3(x * 0.84, 0.52, z), "white", {"sides": 20, "rot": Vector3(0, 0, -90 * x)})
			for k in 8:
				var a: float = k * TAU / 8.0
				ball(0.035, Vector3(x * 0.945, 0.52 + sin(a) * 0.17, z + cos(a) * 0.17), "steel", {"detail": 0})
	# Cabine
	box(Vector3(2.2, 0.95, 1.9), Vector3(0, 0.82, -2.75), "body", {"bevel": 0.07})
	var low: Array = [Vector3(-1.07, 1.72, -3.68), Vector3(1.07, 1.72, -3.68), Vector3(1.07, 1.72, -1.84), Vector3(-1.07, 1.72, -1.84)]
	var high: Array = [Vector3(-0.96, 2.5, -3.32), Vector3(0.96, 2.5, -3.32), Vector3(0.96, 2.5, -1.86), Vector3(-0.96, 2.5, -1.86)]
	var inner_low: Array = []
	var inner_high: Array = []
	for i in 4:
		inner_low.append((low[i] as Vector3) + Vector3(0, 0, 0.02) - Vector3(signf(low[i].x) * 0.03, 0, 0))
		inner_high.append((high[i] as Vector3) + Vector3(0, 0, 0.02) - Vector3(signf(high[i].x) * 0.03, 0, 0))
		tube([low[i], high[i]], 0.055, "body", {"sides": 8})
		tube([high[i], high[(i + 1) % 4]], 0.05, "body", {"sides": 8})
	loft([inner_low, inner_high], "screen", {"crease": 20.0})
	box(Vector3(1.96, 0.07, 1.55), Vector3(0, 2.48, -2.58), "body", {"bevel": 0.03})
	box(Vector3(1.9, 0.9, 0.06), Vector3(0, 1.7, -1.83), "body", {"bevel": 0.02})
	box(Vector3(2.3, 0.3, 0.16), Vector3(0, 0.6, -3.78), "dark", {"bevel": 0.04})
	for i in 7:
		box(Vector3(1.15, 0.045, 0.03), Vector3(0, 0.98 + i * 0.085, -3.71), "black", {"bevel": 0.008})
	for x in [-1.0, 1.0]:
		cylinder(Vector3(x * 0.84, 1.16, -3.66), Vector3(x * 0.84, 1.16, -3.735), 0.13, "steel", {"sides": 20, "bevel": 0.01})
		cylinder(Vector3(x * 0.84, 1.16, -3.72), Vector3(x * 0.84, 1.16, -3.745), 0.11, "glass", {"sides": 20})
		box(Vector3(0.05, 0.36, 0.2), Vector3(x * 1.3, 1.72, -3.35), "black", {"bevel": 0.02})
		tube([Vector3(x * 1.08, 1.75, -3.4), Vector3(x * 1.28, 1.8, -3.36)], 0.014, "black", {"sides": 6})
		box(Vector3(0.03, 0.04, 0.16), Vector3(x * 1.11, 1.5, -2.2), "steel", {"bevel": 0.008})
		box(Vector3(0.3, 0.05, 0.5), Vector3(x * 1.0, 0.55, -1.9), "dark")
		box(Vector3(0.008, 0.85, 0.012), Vector3(x * 1.1, 0.86, -3.05), "black", {"bevel": 0.0})
		box(Vector3(0.008, 0.85, 0.012), Vector3(x * 1.1, 0.86, -2.0), "black", {"bevel": 0.0})
	cylinder(Vector3(0.75, 0.62, -0.6), Vector3(0.75, 0.62, 0.5), 0.27, "steel", {"sides": 20, "bevel": 0.03})
	# Carroceria
	for i in 12:
		box(Vector3(2.3, 0.045, 0.41), Vector3(0, 1.0, -1.35 + i * 0.425), "planks", {"vary": 0.5, "bevel": 0.004})
	for x in [-1.0, 1.0]:
		for i in 3:
			box(Vector3(0.035, 0.2, 5.1), Vector3(x * 1.17, 1.06 + i * 0.235, 1.0), "planks", {"vary": 0.5, "bevel": 0.006})
		for i in 6:
			box(Vector3(0.05, 0.86, 0.08), Vector3(x * 1.2, 0.95, -1.4 + i * 0.96), "rust", {"bevel": 0.008})
	for z in [-1.56, 3.56]:
		for i in 3:
			box(Vector3(2.3, 0.2, 0.035), Vector3(0, 1.06 + i * 0.235, z), "planks", {"vary": 0.5, "bevel": 0.006})
	box(Vector3(2.2, 0.1, 0.1), Vector3(0, 0.62, 3.62), "rust")
	for x in [-0.9, 0.9]:
		box(Vector3(0.3, 0.12, 0.05), Vector3(x, 0.74, 3.64), "red", {"bevel": 0.01})
