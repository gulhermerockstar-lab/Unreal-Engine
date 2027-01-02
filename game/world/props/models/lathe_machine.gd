extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	# pés e barramento
	box(Vector3(0.9, 0.62, 0.62), Vector3(-0.95, 0, 0), "green", {"bevel": 0.03})
	box(Vector3(0.6, 0.62, 0.56), Vector3(1.05, 0, 0), "green", {"bevel": 0.03})
	box(Vector3(2.7, 0.07, 0.78), Vector3(0.05, 0.56, 0.02), "steel", {"bevel": 0.015})
	box(Vector3(2.4, 0.2, 0.42), Vector3(0.2, 0.63, -0.02), "green", {"bevel": 0.02})
	for z in [-0.2, -0.08, 0.06, 0.16]:
		box(Vector3(2.0, 0.05, 0.05), Vector3(0.4, 0.82, z), "steel", {"bevel": 0.012})
	# cabeçote, placa e alavancas
	box(Vector3(0.78, 0.56, 0.56), Vector3(-0.98, 0.64, -0.04), "green", {"bevel": 0.04})
	box(Vector3(0.7, 0.05, 0.5), Vector3(-0.98, 1.19, -0.04), "green", {"bevel": 0.02})
	cylinder(Vector3(-0.6, 1.04, -0.04), Vector3(-0.5, 1.04, -0.04), 0.1, "steel", {"sides": 20, "bevel": 0.008})
	cylinder(Vector3(-0.51, 1.04, -0.04), Vector3(-0.4, 1.04, -0.04), 0.17, "steel", {"sides": 28, "bevel": 0.015})
	for i in 3:
		at(Vector3(-0.38, 1.04, -0.04), Vector3(i * 120.0, 0, 0), func(): box(Vector3(0.07, 0.1, 0.045), Vector3(0, 0.03, 0), "dark", {"bevel": 0.006}))
	cylinder(Vector3(-0.42, 1.04, -0.04), Vector3(0.75, 1.04, -0.04), 0.032, "steel", {"sides": 16})
	for i in 3:
		cylinder(Vector3(-1.22 + i * 0.22, 1.05, 0.23), Vector3(-1.22 + i * 0.22, 1.05, 0.28), 0.05, "steel", {"sides": 18, "bevel": 0.006})
		tube([Vector3(-1.22 + i * 0.22, 1.05, 0.28), Vector3(-1.17 + i * 0.22, 1.13, 0.33)], 0.01, "steel", {"sides": 6})
		ball(0.035, Vector3(-1.165 + i * 0.22, 1.14, 0.335), "black", {"detail": 1})
	box(Vector3(0.34, 0.18, 0.012), Vector3(-1.05, 0.76, 0.243), "dark", {"bevel": 0.003})
	cylinder(Vector3(-0.78, 0.84, 0.235), Vector3(-0.78, 0.84, 0.27), 0.035, "red", {"sides": 14, "bevel": 0.008})
	# carro, avental e porta-ferramenta
	box(Vector3(0.5, 0.07, 0.52), Vector3(0.18, 0.86, 0.02), "green", {"bevel": 0.012})
	box(Vector3(0.46, 0.32, 0.12), Vector3(0.18, 0.58, 0.28), "green", {"bevel": 0.02})
	box(Vector3(0.2, 0.06, 0.42), Vector3(0.16, 0.93, 0.03), "steel", {"bevel": 0.01})
	box(Vector3(0.13, 0.1, 0.13), Vector3(0.16, 0.985, 0.1), "dark", {"bevel": 0.008})
	box(Vector3(0.02, 0.02, 0.16), Vector3(0.14, 1.03, 0.0), "steel", {"bevel": 0.003})
	tube([Vector3(0.16, 1.08, 0.1), Vector3(0.16, 1.16, 0.1), Vector3(0.26, 1.21, 0.14)], 0.011, "steel", {"sides": 6})
	at(Vector3(0.04, 0.74, 0.35), Vector3(90, 0, 0), func():
		lathe([Vector2(0.075, -0.01), Vector2(0.092, -0.01), Vector2(0.092, 0.012), Vector2(0.075, 0.012), Vector2(0.075, -0.01)], Vector3.ZERO, "steel", {"sides": 20})
		box(Vector3(0.155, 0.012, 0.02), Vector3(0, -0.006, 0), "steel", {"bevel": 0.002})
		cylinder(Vector3(0, -0.03, 0), Vector3(0, 0.02, 0), 0.02, "steel", {"sides": 10}))
	cylinder(Vector3(-0.6, 0.7, 0.3), Vector3(1.3, 0.7, 0.3), 0.017, "steel", {"sides": 10})
	cylinder(Vector3(-0.6, 0.64, 0.3), Vector3(1.3, 0.64, 0.3), 0.012, "steel", {"sides": 10})
	box(Vector3(0.09, 0.18, 0.12), Vector3(1.3, 0.58, 0.28), "green", {"bevel": 0.01})
	# contraponto
	box(Vector3(0.34, 0.12, 0.34), Vector3(1.05, 0.86, -0.02), "green", {"bevel": 0.012})
	box(Vector3(0.28, 0.2, 0.2), Vector3(1.05, 0.96, -0.04), "green", {"bevel": 0.05})
	cylinder(Vector3(0.74, 1.04, -0.04), Vector3(1.25, 1.04, -0.04), 0.045, "steel", {"sides": 16, "bevel": 0.008})
	at(Vector3(1.27, 1.04, -0.04), Vector3(0, 0, 90), func(): lathe([Vector2(0.08, -0.01), Vector2(0.1, -0.01), Vector2(0.1, 0.012), Vector2(0.08, 0.012), Vector2(0.08, -0.01)], Vector3.ZERO, "steel", {"sides": 20}))
	box(Vector3(0.02, 0.17, 0.02), Vector3(1.27, 0.955, -0.04), "steel", {"bevel": 0.002})
	# respingador, luminária e cavacos
	box(Vector3(2.2, 0.62, 0.025), Vector3(0.25, 0.63, -0.36), "green", {"bevel": 0.006})
	tube([Vector3(-0.7, 1.22, -0.2), Vector3(-0.7, 1.62, -0.2), Vector3(-0.35, 1.72, 0.05)], 0.014, "steel", {"sides": 8})
	lathe([Vector2(0.03, 0.1), Vector2(0.085, 0.0), Vector2(0.078, 0.0), Vector2(0.026, 0.09), Vector2(0.03, 0.1)], Vector3(-0.32, 1.63, 0.07), "dark", {"sides": 16})
	for i in 10:
		box(Vector3(rand(0.03, 0.09), 0.012, 0.02), Vector3(rand(-0.25, 0.6), 0.626, rand(0.24, 0.38)), "steel", {"bevel": 0.0, "rot": Vector3(rand(-20, 20), rand(0, 180), 0)})
