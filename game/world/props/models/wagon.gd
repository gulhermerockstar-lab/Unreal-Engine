extends MeshKit


func build() -> void:
	box(Vector3(2.7, 0.22, 11.6), Vector3(0, 0.95, 0), "dark", {"bevel": 0.02})
	for z in [-4.0, 4.0]:
		for dz in [-0.9, 0.9]:
			cylinder(Vector3(-0.85, 0.47, z + dz), Vector3(0.85, 0.47, z + dz), 0.07, "rust", {"sides": 10})
			for x in [-1.0, 1.0]:
				cylinder(Vector3(x * 0.68, 0.47, z + dz), Vector3(x * 0.82, 0.47, z + dz), 0.47, "rust", {"sides": 26, "bevel": 0.02})
		for x in [-1.0, 1.0]:
			box(Vector3(0.14, 0.3, 2.3), Vector3(x * 0.95, 0.42, z), "dark", {"bevel": 0.03, "taper": Vector2(1, 0.7)})
	for x in [-1.0, 1.0]:
		corrugated(Vector3(x * 1.32, 1.17, -5.7 * x), Vector3(0, 0, 11.4 * x), Vector3(0, 1.75, 0), "rust", 0.4, 0.03)
		box(Vector3(0.14, 0.14, 11.6), Vector3(x * 1.34, 2.86, 0), "rust", {"bevel": 0.015})
		for i in 9:
			box(Vector3(0.12, 1.75, 0.14), Vector3(x * 1.41, 1.15, -5.6 + i * 1.4), "rust", {"bevel": 0.012})
	for z in [-5.72, 5.72]:
		box(Vector3(2.64, 1.75, 0.06), Vector3(0, 1.15, z), "rust", {"bevel": 0.01})
		for x in [-0.75, 0.75]:
			cylinder(Vector3(x, 1.05, z), Vector3(x, 1.05, z + signf(z) * 0.42), 0.09, "dark", {"sides": 12})
			cylinder(Vector3(x, 1.05, z + signf(z) * 0.42), Vector3(x, 1.05, z + signf(z) * 0.46), 0.2, "steel", {"sides": 18, "bevel": 0.01})
	ball(Vector3(2.4, 1.3, 10.8), Vector3(0, 2.5, 0), "gravel", {"detail": 3, "rough": 0.07, "flat": 0.3})
