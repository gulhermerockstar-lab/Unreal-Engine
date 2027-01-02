extends MeshKit


func build() -> void:
	var w: float = 2.44
	var h: float = 2.59
	var l: float = 6.06
	for x in [-1.0, 1.0]:
		corrugated(Vector3(x * 1.16, 0.18, -2.95 * x), Vector3(0, 0, 5.9 * x), Vector3(0, 2.28, 0), "body", 0.27, 0.036)
		for z in [-1.0, 1.0]:
			box(Vector3(0.14, h, 0.14), Vector3(x * (w * 0.5 - 0.07), 0, z * (l * 0.5 - 0.07)), "body", {"bevel": 0.015})
			for y in [0.0, h - 0.12]:
				box(Vector3(0.18, 0.12, 0.18), Vector3(x * (w * 0.5 - 0.085), y, z * (l * 0.5 - 0.085)), "dark", {"bevel": 0.012})
		box(Vector3(0.1, 0.17, l - 0.2), Vector3(x * (w * 0.5 - 0.06), 0.02, 0), "body")
		box(Vector3(0.08, 0.1, l - 0.2), Vector3(x * (w * 0.5 - 0.05), h - 0.11, 0), "body")
	corrugated(Vector3(-1.15, 0.18, -2.96), Vector3(2.3, 0, 0), Vector3(0, 2.28, 0), "body", 0.27, 0.036)
	box(Vector3(w - 0.1, 0.03, l - 0.1), Vector3(0, h - 0.05, 0), "body", {"bevel": 0.0})
	box(Vector3(w - 0.1, 0.05, l - 0.1), Vector3(0, 0.12, 0), "rust", {"bevel": 0.0})
	for z in [-2.98, 2.98]:
		box(Vector3(w - 0.2, 0.15, 0.1), Vector3(0, 0.02, z), "body")
		box(Vector3(w - 0.2, 0.12, 0.1), Vector3(0, h - 0.13, z), "body")
	for x in [-0.555, 0.555]:
		box(Vector3(1.09, 2.26, 0.05), Vector3(x, 0.18, 2.93), "body", {"bevel": 0.01})
		for y in [0.45, 1.05, 1.65]:
			box(Vector3(0.9, 0.42, 0.03), Vector3(x, y, 2.965), "body", {"bevel": 0.012})
		for dx in [-0.3, 0.22]:
			cylinder(Vector3(x + dx, 0.14, 3.02), Vector3(x + dx, 2.46, 3.02), 0.017, "steel", {"sides": 8})
			for y in [0.24, 0.9, 1.6, 2.32]:
				box(Vector3(0.09, 0.05, 0.05), Vector3(x + dx, y, 3.0), "dark", {"bevel": 0.006})
			box(Vector3(0.24, 0.035, 0.018), Vector3(x + dx - 0.09, 1.08, 3.045), "steel", {"bevel": 0.005})
	sheet([Vector3(0.62, 1.95, 3.0), Vector3(1.0, 1.95, 3.0), Vector3(1.0, 2.2, 3.0), Vector3(0.62, 2.2, 3.0)], "paper", false)
