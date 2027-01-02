extends MeshKit


func build() -> void:
	# Sedã antigo sobre os aros, com a carroceria por seções.
	var pts: Array = []
	var prof: Array = [[-2.18, 0.42, 0.74, 0.72], [-2.1, 0.3, 0.86, 0.79], [-1.5, 0.22, 0.95, 0.83], [-0.75, 0.2, 0.98, 0.85], [0.2, 0.2, 0.97, 0.86], [1.0, 0.2, 0.93, 0.85], [1.6, 0.22, 0.87, 0.82], [2.08, 0.3, 0.76, 0.76], [2.2, 0.4, 0.64, 0.68]]
	for s: Array in prof:
		var z: float = s[0]
		var w: float = s[3]
		pts.append([Vector3(-w * 0.9, s[1], z), Vector3(-w, s[1] + 0.12, z), Vector3(-w * 1.0, s[2] - 0.22, z), Vector3(-w * 0.94, s[2] - 0.05, z), Vector3(-w * 0.78, s[2], z), Vector3(0, s[2] + 0.02, z), Vector3(w * 0.78, s[2], z), Vector3(w * 0.94, s[2] - 0.05, z), Vector3(w, s[2] - 0.22, z), Vector3(w, s[1] + 0.12, z), Vector3(w * 0.9, s[1], z)])
	for p: Array in pts:
		p.reverse()
	loft(pts, "body")
	# Cabine: vidros escuros, colunas e teto.
	hull_cabin()
	for x in [-1.0, 1.0]:
		for z in [-1.32, 1.36]:
			# Caixa de roda e roda
			cylinder(Vector3(x * 0.62, 0.33, z), Vector3(x * 0.872, 0.33, z), 0.385, "black", {"sides": 26})
			lathe([Vector2(0.2, 0.0), Vector2(0.285, 0.0), Vector2(0.315, 0.025), Vector2(0.318, 0.15), Vector2(0.29, 0.18), Vector2(0.2, 0.18), Vector2(0.2, 0.0)], Vector3(x * 0.79 - 0.0, 0.315, z), "rubber", {"sides": 26, "rot": Vector3(0, 0, -90 * x)})
			lathe([Vector2(0, 0.10), Vector2(0.05, 0.11), Vector2(0.09, 0.07), Vector2(0.17, 0.09), Vector2(0.21, 0.15), Vector2(0.21, 0.02), Vector2(0, 0.02)], Vector3(x * 0.80, 0.315, z), "rust", {"sides": 20, "rot": Vector3(0, 0, -90 * x)})
		box(Vector3(0.03, 0.05, 3.9), Vector3(x * 0.868, 0.5, 0), "black", {"bevel": 0.01})
		for z in [-0.52, 0.42]:
			box(Vector3(0.022, 0.026, 0.13), Vector3(x * 0.868, 0.78, z), "steel", {"bevel": 0.006})
		for z in [-0.98, -0.03, 0.86]:
			box(Vector3(0.006, 0.6, 0.008), Vector3(x * 0.863, 0.3, z), "black", {"bevel": 0.0})
		box(Vector3(0.16, 0.1, 0.08), Vector3(x * 0.95, 0.9, -0.72), "black", {"bevel": 0.025})
		box(Vector3(0.36, 0.15, 0.05), Vector3(x * 0.5, 0.56, -2.155), "glass", {"bevel": 0.015})
		box(Vector3(0.34, 0.13, 0.03), Vector3(x * 0.5, 0.57, -2.135), "steel", {"bevel": 0.01})
		box(Vector3(0.34, 0.14, 0.05), Vector3(x * 0.48, 0.48, 2.17), "red", {"bevel": 0.015})
	box(Vector3(1.55, 0.15, 0.13), Vector3(0, 0.32, -2.19), "black", {"bevel": 0.03})
	box(Vector3(1.48, 0.15, 0.13), Vector3(0, 0.3, 2.2), "black", {"bevel": 0.03})
	for i in 6:
		box(Vector3(0.6, 0.012, 0.02), Vector3(0, 0.55 + i * 0.027, -2.17), "black", {"bevel": 0.0})
	box(Vector3(0.52, 0.11, 0.01), Vector3(0, 0.34, -2.262), "white", {"bevel": 0.003})
	cylinder(Vector3(0.4, 0.24, 1.9), Vector3(0.4, 0.24, 2.3), 0.025, "rust", {"sides": 10})


func hull_cabin() -> void:
	var low: Array = [Vector3(-0.78, 0.93, -0.95), Vector3(0.78, 0.93, -0.95), Vector3(0.79, 0.92, 1.32), Vector3(-0.79, 0.92, 1.32)]
	var high: Array = [Vector3(-0.56, 1.4, -0.22), Vector3(0.56, 1.4, -0.22), Vector3(0.56, 1.38, 0.78), Vector3(-0.56, 1.38, 0.78)]
	var glass_low: Array = []
	var glass_high: Array = []
	for i in 4:
		glass_low.append((low[i] as Vector3) * Vector3(0.975, 1, 0.985))
		glass_high.append((high[i] as Vector3) * Vector3(0.97, 0.995, 0.97))
	loft([glass_low, glass_high], "screen", {"crease": 20.0})
	for i in 4:
		tube([low[i], high[i]], 0.04, "body", {"sides": 6})
		tube([high[i], high[(i + 1) % 4]], 0.038, "body", {"sides": 6})
	for x in [-1.0, 1.0]:
		tube([Vector3(x * 0.785, 0.93, 0.12), Vector3(x * 0.56, 1.39, 0.2)], 0.035, "black", {"sides": 6})
	box(Vector3(1.14, 0.045, 1.02), Vector3(0, 1.385, 0.28), "body", {"bevel": 0.02})
