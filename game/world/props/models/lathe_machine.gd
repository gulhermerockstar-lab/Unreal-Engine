extends MeshKit


func build() -> void:
	box(Vector3(2.5, 0.16, 0.8), Vector3(0, 0, 0), "dark", {"bevel": 0.02})
	box(Vector3(0.75, 0.66, 0.66), Vector3(-0.85, 0.14, 0), "green", {"bevel": 0.03})
	box(Vector3(0.5, 0.66, 0.6), Vector3(0.95, 0.14, 0), "green", {"bevel": 0.03})
	box(Vector3(1.3, 0.2, 0.5), Vector3(0.05, 0.14, 0), "green", {"bevel": 0.02})
	box(Vector3(2.4, 0.16, 0.44), Vector3(0.0, 0.78, 0), "steel", {"bevel": 0.015})
	for z in [-0.14, 0.14]:
		prism([Vector2(z - 0.03, 0.94), Vector2(z, 0.965), Vector2(z + 0.03, 0.94)], 1.7, Vector3(0.35, 0, 0), "steel", {"axis": "x", "bevel": 0.0})
	box(Vector3(0.72, 0.56, 0.6), Vector3(-0.84, 0.9, 0), "green", {"bevel": 0.04})
	lathe([Vector2(0, 0), Vector2(0.17, 0), Vector2(0.18, 0.01), Vector2(0.18, 0.09), Vector2(0.17, 0.1), Vector2(0.05, 0.1), Vector2(0, 0.06)], Vector3(-0.48, 1.18, 0), "steel", {"sides": 26, "rot": Vector3(0, 0, -90)})
	for i in 3:
		var a: float = i * TAU / 3.0
		box(Vector3(0.07, 0.05, 0.045), Vector3(-0.35, 1.155 + sin(a) * 0.09, cos(a) * 0.09), "dark", {"bevel": 0.005})
	cylinder(Vector3(-0.35, 1.18, 0), Vector3(0.5, 1.18, 0), 0.035, "steel", {"sides": 16})
	box(Vector3(0.42, 0.13, 0.56), Vector3(0.12, 0.93, 0.02), "grey", {"bevel": 0.015})
	box(Vector3(0.18, 0.13, 0.26), Vector3(0.12, 1.05, 0.12), "steel", {"bevel": 0.01})
	box(Vector3(0.03, 0.035, 0.2), Vector3(0.12, 1.16, 0.06), "dark", {"bevel": 0.004})
	box(Vector3(0.4, 0.32, 0.05), Vector3(0.12, 0.62, 0.33), "green", {"bevel": 0.015})
	for p in [Vector3(0.05, 0.82, 0.38), Vector3(0.25, 1.0, 0.33), Vector3(-0.66, 1.1, 0.33), Vector3(-1.0, 1.1, 0.33)]:
		cylinder(p - Vector3(0, 0, 0.04), p + Vector3(0, 0, 0.03), 0.06, "steel", {"sides": 16, "bevel": 0.006})
		cylinder(p + Vector3(0.04, 0, 0.03), p + Vector3(0.04, 0, 0.1), 0.01, "black", {"sides": 8})
	box(Vector3(0.34, 0.3, 0.3), Vector3(0.92, 0.95, 0), "green", {"bevel": 0.05})
	cylinder(Vector3(0.76, 1.18, 0), Vector3(0.56, 1.18, 0), 0.04, "steel", {"sides": 14, "top": 0.005})
	lathe([Vector2(0.09, -0.01), Vector2(0.11, 0), Vector2(0.09, 0.01), Vector2(0.08, 0), Vector2(0.09, -0.01)], Vector3(1.13, 1.18, 0), "steel", {"sides": 18, "rot": Vector3(0, 0, 90)})
	for y in [0.5, 0.56]:
		cylinder(Vector3(-0.5, y, 0.3), Vector3(0.75, y, 0.3), 0.012, "steel", {"sides": 8})
	box(Vector3(2.2, 0.5, 0.02), Vector3(0.1, 0.95, -0.36), "grey", {"bevel": 0.004})
