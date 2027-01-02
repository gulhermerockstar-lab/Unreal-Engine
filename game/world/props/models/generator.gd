extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	# base em perfil com pontos de içamento
	mirror(func():
		box(Vector3(0.12, 0.18, 3.2), Vector3(0.5, 0, 0), "dark", {"bevel": 0.012})
		for z in [-1.45, 1.45]:
			box(Vector3(0.06, 0.14, 0.16), Vector3(0.58, 0.18, z), "dark", {"bevel": 0.01}))
	for z in [-1.5, -0.5, 0.5, 1.5]:
		box(Vector3(0.95, 0.12, 0.12), Vector3(0, 0.03, z), "dark", {"bevel": 0.01})
	# motor em V
	box(Vector3(0.62, 0.3, 1.3), Vector3(0, 0.2, 0.35), "green", {"bevel": 0.03, "taper": 1.1})
	box(Vector3(0.7, 0.34, 1.34), Vector3(0, 0.48, 0.35), "green", {"bevel": 0.03})
	mirror(func():
		box(Vector3(0.32, 0.34, 1.26), Vector3(0.26, 0.78, 0.35), "green", {"bevel": 0.03, "rot": Vector3(0, 0, -32)})
		for i in 4:
			box(Vector3(0.26, 0.09, 0.25), Vector3(0.36, 1.07, -0.12 + i * 0.315), "grey", {"bevel": 0.02, "rot": Vector3(0, 0, -32)})
			cylinder(Vector3(0.36, 0.95, -0.12 + i * 0.315), Vector3(0.56, 0.86, -0.12 + i * 0.315), 0.045, "rust", {"sides": 10})
			tube([Vector3(0.16, 1.2, -0.05 + i * 0.315), Vector3(0.1, 1.27, -0.05 + i * 0.315), Vector3(0.05, 1.05, 0.0 + i * 0.3)], 0.008, "steel", {"sides": 6})
		cylinder(Vector3(0.56, 0.86, -0.25), Vector3(0.56, 0.86, 1.0), 0.06, "rust", {"sides": 12, "bevel": 0.01})
		cylinder(Vector3(0.42, 0.42, 0.0), Vector3(0.42, 0.7, 0.0), 0.06, "white", {"sides": 14, "bevel": 0.01})
		cylinder(Vector3(0.42, 0.42, 0.2), Vector3(0.42, 0.7, 0.2), 0.06, "white", {"sides": 14, "bevel": 0.01}))
	cylinder(Vector3(0, 1.1, -0.15), Vector3(0, 1.1, 0.85), 0.1, "grey", {"sides": 14, "bevel": 0.02})
	tube([Vector3(0.56, 0.86, -0.2), Vector3(0.45, 1.15, -0.3), Vector3(0.15, 1.35, -0.4), Vector3(0, 1.75, -0.4)], 0.06, "rust", {"sides": 12, "smooth": 4})
	cylinder(Vector3(0, 1.72, -0.95), Vector3(0, 1.72, 0.55), 0.16, "rust", {"sides": 20, "bevel": 0.03})
	tube([Vector3(0, 1.72, 0.5), Vector3(0, 1.72, 0.8), Vector3(0, 1.85, 0.92), Vector3(0, 2.25, 0.95)], 0.06, "rust", {"sides": 12})
	mirror(func(): box(Vector3(0.05, 0.72, 0.05), Vector3(0.12, 0.98, 0.35), "dark", {"bevel": 0.006}))
	# radiador e ventilador
	box(Vector3(1.05, 1.25, 0.2), Vector3(0, 0.2, 1.42), "dark", {"bevel": 0.02})
	for i in 22:
		box(Vector3(0.9, 0.012, 0.03), Vector3(0, 0.3 + i * 0.048, 1.525), "steel", {"bevel": 0.0})
	cylinder(Vector3(0, 0.82, 1.1), Vector3(0, 0.82, 1.34), 0.46, "dark", {"sides": 28, "bevel": 0.02})
	cylinder(Vector3(0, 0.82, 0.98), Vector3(0, 0.82, 1.12), 0.08, "steel", {"sides": 12})
	cylinder(Vector3(-0.2, 1.45, 1.42), Vector3(-0.2, 1.52, 1.42), 0.05, "steel", {"sides": 12})
	tube([Vector3(0.3, 1.38, 1.36), Vector3(0.3, 1.4, 1.1), Vector3(0.1, 1.2, 0.95), Vector3(0.0, 1.12, 0.8)], 0.035, "rubber", {"sides": 10, "smooth": 3})
	# alternador
	cylinder(Vector3(0, 0.66, -0.32), Vector3(0, 0.66, -0.46), 0.42, "green", {"sides": 28, "bevel": 0.02})
	cylinder(Vector3(0, 0.66, -0.46), Vector3(0, 0.66, -1.35), 0.38, "grey", {"sides": 28, "bevel": 0.04})
	for i in 14:
		var a: float = TAU * i / 14.0
		box(Vector3(0.03, 0.03, 0.72), Vector3(cos(a) * 0.385, 0.645 + sin(a) * 0.385, -0.92), "grey", {"bevel": 0.005, "rot": Vector3(0, 0, rad_to_deg(a))})
	mirror(func(): box(Vector3(0.14, 0.2, 0.5), Vector3(0.3, 0.17, -0.9), "dark", {"bevel": 0.012}))
	box(Vector3(0.5, 0.34, 0.5), Vector3(0, 1.0, -1.0), "grey", {"bevel": 0.015})
	# quadro de comando
	box(Vector3(0.7, 0.62, 0.24), Vector3(0, 1.3, -1.25), "grey", {"bevel": 0.015})
	box(Vector3(0.6, 0.5, 0.014), Vector3(0, 1.36, -1.372), "dark", {"bevel": 0.004})
	for i in 3:
		cylinder(Vector3(-0.19 + i * 0.19, 1.72, -1.375), Vector3(-0.19 + i * 0.19, 1.72, -1.4), 0.07, "steel", {"sides": 18, "bevel": 0.006})
		cylinder(Vector3(-0.19 + i * 0.19, 1.72, -1.398), Vector3(-0.19 + i * 0.19, 1.72, -1.404), 0.056, "white", {"sides": 18})
	for i in 5:
		cylinder(Vector3(-0.2 + i * 0.1, 1.54, -1.375), Vector3(-0.2 + i * 0.1, 1.54, -1.395), 0.02, "red" if i == 0 else "steel", {"sides": 10})
	box(Vector3(0.1, 0.1, 0.05), Vector3(0.14, 1.38, -1.4), "red", {"bevel": 0.01})
	tube([Vector3(-0.2, 1.3, -1.25), Vector3(-0.35, 1.0, -1.35), Vector3(-0.55, 0.3, -1.45), Vector3(-0.75, 0.03, -1.6), Vector3(-1.2, 0.03, -1.75)], 0.028, "rubber", {"sides": 8, "smooth": 4})
