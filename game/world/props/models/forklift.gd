extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func wheel(x: float, z: float, r: float, w: float) -> void:
	at(Vector3(x, r, z), Vector3(0, 0, 90), func():
		lathe([Vector2(r * 0.55, -w * 0.5), Vector2(r * 0.94, -w * 0.5), Vector2(r, -w * 0.36), Vector2(r, w * 0.36), Vector2(r * 0.94, w * 0.5), Vector2(r * 0.55, w * 0.5), Vector2(r * 0.55, -w * 0.5)], Vector3.ZERO, "rubber", {"sides": 24})
		cylinder(Vector3(0, -w * 0.38, 0), Vector3(0, w * 0.38, 0), r * 0.57, "grey", {"sides": 20, "bevel": 0.01})
		cylinder(Vector3(0, -w * 0.46, 0), Vector3(0, w * 0.46, 0), r * 0.2, "dark", {"sides": 10, "bevel": 0.01})
		for i in 6:
			var a: float = TAU * i / 6.0
			cylinder(Vector3(cos(a) * r * 0.36, -w * 0.42, sin(a) * r * 0.36), Vector3(cos(a) * r * 0.36, w * 0.42, sin(a) * r * 0.36), 0.012, "steel", {"sides": 6}))

func build():
	# chassi e contrapeso
	box(Vector3(1.02, 0.42, 1.75), Vector3(0, 0.26, -0.05), "yellow", {"bevel": 0.03})
	prism([Vector2(-1.42, 0.34), Vector2(-0.55, 0.3), Vector2(-0.55, 1.02), Vector2(-1.2, 1.04), Vector2(-1.38, 0.92), Vector2(-1.46, 0.62)], 1.1, Vector3.ZERO, "yellow", {"axis": "x", "bevel": 0.05})
	box(Vector3(0.7, 0.16, 0.05), Vector3(0, 0.6, -1.46), "dark", {"bevel": 0.01})
	for i in 5:
		box(Vector3(0.56, 0.014, 0.03), Vector3(0, 0.625 + i * 0.026, -1.48), "steel", {"bevel": 0.002})
	cylinder(Vector3(0, 0.42, -1.42), Vector3(0, 0.42, -1.55), 0.04, "steel", {"sides": 10})
	box(Vector3(0.94, 0.05, 0.85), Vector3(0, 0.67, 0.42), "dark", {"bevel": 0.01})
	# banco
	box(Vector3(0.52, 0.12, 0.5), Vector3(0, 1.03, -0.68), "black", {"bevel": 0.04})
	box(Vector3(0.5, 0.56, 0.12), Vector3(0, 1.12, -0.95), "black", {"bevel": 0.05, "rot": Vector3(-10, 0, 0)})
	# painel, volante e alavancas
	prism([Vector2(0.5, 0.66), Vector2(0.86, 0.66), Vector2(0.86, 1.1), Vector2(0.72, 1.2), Vector2(0.56, 1.1)], 0.9, Vector3.ZERO, "dark", {"axis": "x", "bevel": 0.02})
	tube([Vector3(0, 1.1, 0.62), Vector3(0, 1.28, 0.42)], 0.022, "black", {"sides": 8})
	at(Vector3(0, 1.29, 0.41), Vector3(-48, 0, 0), func():
		lathe([Vector2(0.155, -0.012), Vector2(0.18, -0.012), Vector2(0.186, 0.0), Vector2(0.18, 0.012), Vector2(0.155, 0.012), Vector2(0.155, -0.012)], Vector3.ZERO, "black", {"sides": 24})
		for i in 3:
			box(Vector3(0.165, 0.012, 0.03), Vector3(cos(i * 2.094) * 0.08, -0.006, -sin(i * 2.094) * 0.08), "black", {"rot": Vector3(0, i * 120.0, 0), "bevel": 0.003}))
	for i in 3:
		tube([Vector3(0.24 + i * 0.07, 1.12, 0.66), Vector3(0.24 + i * 0.07, 1.3, 0.6)], 0.008, "steel", {"sides": 6})
		ball(0.035, Vector3(0.24 + i * 0.07, 1.31, 0.597), "black", {"detail": 1})
	# proteção do operador
	mirror(func():
		tube([Vector3(0.46, 0.66, 0.72), Vector3(0.44, 1.5, 0.6), Vector3(0.43, 2.06, 0.36)], 0.032, "dark", {"sides": 8})
		tube([Vector3(0.47, 0.95, -0.95), Vector3(0.45, 1.6, -0.82), Vector3(0.43, 2.06, -0.72)], 0.032, "dark", {"sides": 8})
		box(Vector3(0.06, 0.06, 1.24), Vector3(0.43, 2.05, -0.18), "dark", {"bevel": 0.012})
		cylinder(Vector3(0.38, 1.86, 0.5), Vector3(0.38, 1.86, 0.6), 0.07, "dark", {"sides": 14, "bevel": 0.012})
		cylinder(Vector3(0.38, 1.86, 0.595), Vector3(0.38, 1.86, 0.61), 0.058, "glass", {"sides": 14}))
	for i in 9:
		box(Vector3(0.84, 0.03, 0.035), Vector3(0, 2.065, -0.72 + i * 0.135), "dark", {"bevel": 0.006})
	# torre de elevação
	mirror(func():
		box(Vector3(0.07, 2.05, 0.13), Vector3(0.36, 0.12, 1.02), "dark", {"bevel": 0.01})
		box(Vector3(0.055, 1.95, 0.1), Vector3(0.28, 0.16, 1.05), "steel", {"bevel": 0.008})
		cylinder(Vector3(0.2, 0.2, 0.98), Vector3(0.2, 1.35, 0.98), 0.04, "dark", {"sides": 12})
		cylinder(Vector3(0.2, 1.33, 0.98), Vector3(0.2, 2.0, 0.98), 0.022, "steel", {"sides": 10})
		tube([Vector3(0.44, 0.5, 0.7), Vector3(0.4, 0.95, 1.0)], 0.03, "steel", {"sides": 8})
		for i in 14:
			box(Vector3(0.03, 0.05, 0.016), Vector3(0.1, 0.38 + i * 0.115, 1.0), "dark", {"bevel": 0.003}))
	for h in [0.14, 1.1, 2.05]:
		box(Vector3(0.78, 0.1, 0.05), Vector3(0, h, 0.965), "dark", {"bevel": 0.01})
	# porta-garfos e garfos
	box(Vector3(0.96, 0.09, 0.05), Vector3(0, 0.2, 1.13), "dark", {"bevel": 0.008})
	box(Vector3(0.96, 0.09, 0.05), Vector3(0, 0.56, 1.13), "dark", {"bevel": 0.008})
	for i in 6:
		box(Vector3(0.03, 0.7, 0.03), Vector3(-0.42 + i * 0.168, 0.6, 1.13), "dark", {"bevel": 0.006})
	box(Vector3(0.9, 0.04, 0.03), Vector3(0, 1.28, 1.13), "dark", {"bevel": 0.006})
	mirror(func():
		prism([Vector2(1.14, 0.06), Vector2(2.2, 0.06), Vector2(2.2, 0.075), Vector2(1.2, 0.11), Vector2(1.2, 0.68), Vector2(1.15, 0.68)], 0.12, Vector3(0.26, 0, 0), "steel", {"axis": "x", "bevel": 0.006})
		wheel(0.47, 0.62, 0.33, 0.22)
		wheel(0.43, -0.95, 0.27, 0.18)
		prism([Vector2(0.24, 0.62), Vector2(0.34, 0.74), Vector2(0.9, 0.74), Vector2(1.0, 0.62), Vector2(0.92, 0.62), Vector2(0.86, 0.69), Vector2(0.38, 0.69), Vector2(0.3, 0.62)], 0.26, Vector3(0.47, 0, 0), "yellow", {"axis": "x", "bevel": 0.008}))
	# botijão de gás e faixas
	cylinder(Vector3(-0.38, 1.24, -1.22), Vector3(0.38, 1.24, -1.22), 0.17, "grey", {"sides": 20, "bevel": 0.05})
	mirror(func(): box(Vector3(0.05, 0.1, 0.34), Vector3(0.22, 1.02, -1.22), "dark", {"bevel": 0.01}))
	cylinder(Vector3(0.36, 1.24, -1.22), Vector3(0.44, 1.24, -1.22), 0.05, "steel", {"sides": 10})
	tube([Vector3(0.43, 1.24, -1.22), Vector3(0.5, 1.1, -1.15), Vector3(0.45, 0.95, -0.95)], 0.012, "black", {"sides": 6})
