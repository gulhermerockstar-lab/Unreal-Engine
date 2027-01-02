extends MeshKit


func build() -> void:
	box(Vector3(1.1, 0.14, 2.3), Vector3(0, 0, 0), "dark", {"bevel": 0.015})
	box(Vector3(1.0, 1.15, 2.1), Vector3(0, 0.14, 0), "green", {"bevel": 0.035})
	box(Vector3(1.06, 0.05, 2.16), Vector3(0, 1.28, 0), "green", {"bevel": 0.015})
	for s in [-1.0, 1.0]:
		for z in [-0.62, 0.1]:
			box(Vector3(0.02, 0.85, 0.66), Vector3(s * 0.505, 0.28, z), "green", {"bevel": 0.008})
			for i in 9:
				box(Vector3(0.03, 0.022, 0.5), Vector3(s * 0.52, 0.42 + i * 0.065, z), "black", {"bevel": 0.004, "rot": Vector3(0, 0, s * 30)})
			box(Vector3(0.03, 0.1, 0.03), Vector3(s * 0.525, 0.72, z + 0.28), "steel", {"bevel": 0.006})
	box(Vector3(0.03, 0.5, 0.42), Vector3(0.515, 0.62, 0.74), "grey", {"bevel": 0.008})
	for i in 3:
		cylinder(Vector3(0.525, 0.98, 0.6 + i * 0.14), Vector3(0.545, 0.98, 0.6 + i * 0.14), 0.045, "white", {"sides": 16, "bevel": 0.004})
		cylinder(Vector3(0.525, 0.8, 0.6 + i * 0.14), Vector3(0.55, 0.8, 0.6 + i * 0.14), 0.018, ["red", "amber", "green"][i], {"sides": 10, "bevel": 0.004})
	tube([Vector3(0, 1.3, -0.7), Vector3(0, 1.62, -0.7), Vector3(0, 1.72, -0.82), Vector3(0, 1.72, -1.1)], 0.055, "rust", {"sides": 12, "smooth": 3})
	cylinder(Vector3(0, 1.32, 0.5), Vector3(0, 1.37, 0.5), 0.07, "red", {"sides": 14, "bevel": 0.01})
	for s in [-1.0, 1.0]:
		tube([Vector3(s * 0.3, 1.32, 0.9), Vector3(s * 0.3, 1.44, 0.9), Vector3(s * 0.3, 1.44, -0.3), Vector3(s * 0.3, 1.32, -0.3)], 0.016, "steel", {"sides": 6})
