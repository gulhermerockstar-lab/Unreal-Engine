extends MeshKit


func build() -> void:
	box(Vector3(1.05, 0.42, 1.75), Vector3(0, 0.26, 0.25), "yellow", {"bevel": 0.05})
	box(Vector3(1.0, 0.5, 0.62), Vector3(0, 0.62, 0.82), "yellow", {"bevel": 0.09, "taper": Vector2(0.94, 0.82)})
	box(Vector3(1.04, 0.42, 0.2), Vector3(0, 0.3, 1.16), "dark", {"bevel": 0.07})
	box(Vector3(0.95, 0.28, 0.34), Vector3(0, 0.64, -0.52), "yellow", {"bevel": 0.04})
	box(Vector3(0.52, 0.13, 0.5), Vector3(0, 0.86, 0.32), "black", {"bevel": 0.04})
	box(Vector3(0.5, 0.5, 0.11), Vector3(0, 0.98, 0.6), "black", {"bevel": 0.04, "rot": Vector3(9, 0, 0)})
	tube([Vector3(0, 0.88, -0.42), Vector3(0, 1.18, -0.24)], 0.025, "dark", {"sides": 8})
	lathe([Vector2(0.135, -0.012), Vector2(0.155, 0), Vector2(0.135, 0.012), Vector2(0.12, 0), Vector2(0.135, -0.012)], Vector3(0, 1.2, -0.22), "black", {"sides": 22, "rot": Vector3(32, 0, 0)})
	for x in [-1.0, 1.0]:
		for z in [-0.58, 0.72]:
			var r: float = 0.31 if z < 0 else 0.25
			lathe([Vector2(r * 0.55, 0), Vector2(r * 0.93, 0), Vector2(r, 0.03), Vector2(r, 0.17), Vector2(r * 0.93, 0.2), Vector2(r * 0.55, 0.2), Vector2(r * 0.55, 0)], Vector3(x * 0.36, r, z), "rubber", {"sides": 24, "rot": Vector3(0, 0, -90 * x)})
			cylinder(Vector3(x * 0.4, r, z), Vector3(x * 0.54, r, z), r * 0.56, "white", {"sides": 16, "bevel": 0.02})
		tube([Vector3(x * 0.44, 0.9, -0.62), Vector3(x * 0.42, 2.06, -0.3), Vector3(x * 0.42, 2.1, 0.7), Vector3(x * 0.46, 1.08, 0.98)], 0.032, "dark", {"sides": 8})
		box(Vector3(0.09, 2.15, 0.12), Vector3(x * 0.33, 0.1, -0.98), "dark", {"bevel": 0.01})
		box(Vector3(0.06, 2.05, 0.08), Vector3(x * 0.25, 0.12, -1.02), "steel", {"bevel": 0.008})
		cylinder(Vector3(x * 0.16, 0.2, -0.95), Vector3(x * 0.16, 1.7, -0.95), 0.03, "steel", {"sides": 10})
		box(Vector3(0.12, 0.04, 1.1), Vector3(x * 0.27, 0.06, -1.66), "steel", {"bevel": 0.008, "taper": Vector2(0.9, 1.0)})
		box(Vector3(0.12, 0.52, 0.045), Vector3(x * 0.27, 0.06, -1.13), "steel", {"bevel": 0.008})
		cylinder(Vector3(x * 0.42, 1.9, -0.36), Vector3(x * 0.42, 1.9, -0.45), 0.07, "glass", {"sides": 14, "bevel": 0.01})
	for i in 7:
		box(Vector3(0.84, 0.03, 0.035), Vector3(0, 2.08, -0.28 + i * 0.16), "dark", {"bevel": 0.006})
	for y in [0.3, 1.2, 2.18]:
		box(Vector3(0.74, 0.1, 0.06), Vector3(0, y, -0.94), "dark", {"bevel": 0.01})
	for y in [0.16, 0.48]:
		box(Vector3(0.95, 0.09, 0.04), Vector3(0, y, -1.09), "dark", {"bevel": 0.008})
	cylinder(Vector3(-0.35, 1.28, 0.9), Vector3(0.35, 1.28, 0.9), 0.15, "steel", {"sides": 18, "bevel": 0.04})
	ball(0.1, Vector3(0.3, 2.18, 0.6), "amber", {"detail": 1})
