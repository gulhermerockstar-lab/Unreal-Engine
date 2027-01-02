extends MeshKit


func build() -> void:
	box(Vector3(0.9, 1.9, 0.38), Vector3(0, 0.1, 0), "grey", {"bevel": 0.015})
	box(Vector3(0.94, 0.1, 0.42), Vector3(0, 0, 0), "dark", {"bevel": 0.01})
	for x in [-0.222, 0.222]:
		box(Vector3(0.43, 1.78, 0.025), Vector3(x, 0.16, 0.2), "grey", {"bevel": 0.008})
		box(Vector3(0.02, 0.13, 0.03), Vector3(x * 0.25, 0.98, 0.222), "black", {"bevel": 0.006})
		for i in 6:
			box(Vector3(0.25, 0.014, 0.012), Vector3(x, 0.3 + i * 0.035, 0.216), "black", {"bevel": 0.002})
	for i in 4:
		cylinder(Vector3(-0.34 + i * 0.075, 1.68, 0.21), Vector3(-0.34 + i * 0.075, 1.68, 0.232), 0.019, ["red", "green", "amber", "white"][i], {"sides": 12, "bevel": 0.004})
	box(Vector3(0.15, 0.13, 0.014), Vector3(0.22, 1.56, 0.217), "black", {"bevel": 0.003})
	sheet([Vector3(-0.3, 1.25, 0.2145), Vector3(-0.14, 1.25, 0.2145), Vector3(-0.22, 1.39, 0.2145)], "amber", false)
	for x in [-0.25, -0.08, 0.1, 0.28]:
		cylinder(Vector3(x, 1.98, 0), Vector3(x, 3.1, 0), 0.026, "steel", {"sides": 10})
		cylinder(Vector3(x, 1.99, 0), Vector3(x, 2.03, 0), 0.036, "dark", {"sides": 8})
