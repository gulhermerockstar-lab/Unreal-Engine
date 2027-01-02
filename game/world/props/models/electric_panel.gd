extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	box(Vector3(1.6, 0.1, 0.5), Vector3(0, 0, 0), "dark", {"bevel": 0.01})
	box(Vector3(1.6, 1.95, 0.48), Vector3(0, 0.1, -0.01), "grey", {"bevel": 0.012})
	box(Vector3(1.66, 0.05, 0.56), Vector3(0, 2.04, 0), "grey", {"bevel": 0.012})
	for x in [-0.4, 0.4]:
		at(Vector3(x, 0, 0.23), Vector3.ZERO, func():
			box(Vector3(0.77, 1.86, 0.03), Vector3(0, 0.14, 0.012), "grey", {"bevel": 0.008})
			for i in 7:
				box(Vector3(0.44, 0.016, 0.02), Vector3(0, 0.26 + i * 0.034, 0.028), "dark", {"bevel": 0.003, "rot": Vector3(25, 0, 0)})
			box(Vector3(0.035, 0.16, 0.03), Vector3(-0.32, 1.0, 0.03), "steel", {"bevel": 0.008})
			box(Vector3(0.03, 0.11, 0.04), Vector3(-0.32, 1.025, 0.05), "black", {"bevel": 0.008})
			for y in [0.34, 1.02, 1.72]:
				cylinder(Vector3(0.382, y, 0.03), Vector3(0.382, y + 0.1, 0.03), 0.012, "steel", {"sides": 8})
			for i in 3:
				box(Vector3(0.13, 0.13, 0.02), Vector3(-0.2 + i * 0.2, 1.62, 0.022), "black", {"bevel": 0.005})
				box(Vector3(0.1, 0.08, 0.006), Vector3(-0.2 + i * 0.2, 1.65, 0.041), "white", {"bevel": 0.0})
			for i in 4:
				cylinder(Vector3(-0.22 + i * 0.14, 1.5, 0.024), Vector3(-0.22 + i * 0.14, 1.5, 0.05), 0.02, ["red", "amber", "green", "steel"][i], {"sides": 12, "bevel": 0.005})
			at(Vector3(0.05, 1.3, 0.03), Vector3.ZERO, func():
				box(Vector3(0.14, 0.14, 0.014), Vector3(0, -0.07, 0), "dark", {"bevel": 0.004})
				box(Vector3(0.03, 0.1, 0.04), Vector3(0, -0.05, 0.02), "red", {"bevel": 0.008, "rot": Vector3(0, 0, 35)})))
	prism([Vector2(-0.1, 0), Vector2(0.1, 0), Vector2(0, 0.175)], 0.008, Vector3(0.4, 0.78, 0.262), "amber", {"bevel": 0.001})
	prism([Vector2(0.012, 0.13), Vector2(-0.03, 0.075), Vector2(-0.004, 0.075), Vector2(-0.014, 0.025), Vector2(0.03, 0.085), Vector2(0.006, 0.085)], 0.006, Vector3(0.4, 0.78, 0.268), "black", {"bevel": 0.0})
	for i in 4:
		cylinder(Vector3(-0.55 + i * 0.32, 2.08, -0.08), Vector3(-0.55 + i * 0.32, 2.16, -0.08), 0.045, "steel", {"sides": 14, "bevel": 0.006})
		cylinder(Vector3(-0.55 + i * 0.32, 2.14, -0.08), Vector3(-0.55 + i * 0.32, 2.75, -0.08), 0.03, "steel", {"sides": 12})
