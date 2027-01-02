extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func wheel(x: float, z: float, wide: float) -> void:
	at(Vector3(x, 0.5, z), Vector3(0, 0, -90), func():
		lathe([Vector2(0.3, -wide * 0.5), Vector2(0.46, -wide * 0.5), Vector2(0.5, -wide * 0.38), Vector2(0.5, wide * 0.38), Vector2(0.46, wide * 0.5), Vector2(0.3, wide * 0.5), Vector2(0.3, -wide * 0.5)], Vector3.ZERO, "rubber", {"sides": 28})
		lathe([Vector2(0.0, wide * 0.2), Vector2(0.14, wide * 0.24), Vector2(0.17, wide * 0.1), Vector2(0.27, wide * 0.05), Vector2(0.31, wide * 0.42), Vector2(0.31, -wide * 0.42), Vector2(0.0, -wide * 0.42)], Vector3.ZERO, "rust", {"sides": 24})
		for i in 8:
			var a: float = TAU * i / 8.0
			cylinder(Vector3(cos(a) * 0.2, wide * 0.05, sin(a) * 0.2), Vector3(cos(a) * 0.2, wide * 0.16, sin(a) * 0.2), 0.014, "steel", {"sides": 6}))

func build():
	# longarinas, travessas e eixos
	mirror(func(): box(Vector3(0.09, 0.24, 7.0), Vector3(0.4, 0.66, -0.35), "dark", {"bevel": 0.01}))
	for i in 7:
		box(Vector3(0.78, 0.16, 0.08), Vector3(0, 0.7, -3.6 + i * 0.95), "dark", {"bevel": 0.008})
	cylinder(Vector3(-0.95, 0.5, 2.1), Vector3(0.95, 0.5, 2.1), 0.07, "dark", {"sides": 10})
	cylinder(Vector3(-0.95, 0.5, -2.2), Vector3(0.95, 0.5, -2.2), 0.09, "dark", {"sides": 10})
	ball(Vector3(0.42, 0.4, 0.42), Vector3(0, 0.5, -2.2), "dark", {"detail": 1})
	cylinder(Vector3(0, 0.55, -2.1), Vector3(0, 0.66, 1.1), 0.05, "dark", {"sides": 10})
	mirror(func():
		wheel(1.0, 2.1, 0.28)
		wheel(0.72, -2.2, 0.26)
		wheel(1.02, -2.2, 0.26)
		for i in 4:
			box(Vector3(0.09, 0.022, 1.1 - i * 0.2), Vector3(0.52, 0.56 - i * 0.026, -2.2), "rust", {"bevel": 0.004}))
	# tanque, bateria, para-lama e lameira
	cylinder(Vector3(0.82, 0.68, 0.2), Vector3(0.82, 0.68, 1.15), 0.27, "grey", {"sides": 22, "bevel": 0.05})
	mirror(func():
		box(Vector3(0.05, 0.5, 0.04), Vector3(0.55, 0.5, -0.9), "dark", {"bevel": 0.006})
		prism([Vector2(-2.85, 0.75), Vector2(-2.6, 1.02), Vector2(-1.8, 1.02), Vector2(-1.55, 0.75), Vector2(-1.5, 0.78), Vector2(-1.77, 1.06), Vector2(-2.63, 1.06), Vector2(-2.9, 0.78)], 0.62, Vector3(0.88, 0, 0), "black", {"axis": "x", "bevel": 0.004})
		box(Vector3(0.58, 0.5, 0.02), Vector3(0.88, 0.3, -2.95), "rubber", {"bevel": 0.003}))
	box(Vector3(0.5, 0.36, 0.6), Vector3(-0.78, 0.5, 0.75), "dark", {"bevel": 0.02})
	tube([Vector3(-0.6, 0.5, 1.4), Vector3(-1.0, 0.45, 1.3), Vector3(-1.05, 0.5, 1.15), Vector3(-1.05, 2.7, 1.12)], 0.055, "rust", {"sides": 10})
	# cabine avançada
	var side: Array = [Vector2(1.5, 0.72), Vector2(1.62, 0.72), Vector2(1.66, 0.98), Vector2(1.82, 1.14), Vector2(2.38, 1.14), Vector2(2.54, 0.98), Vector2(2.6, 0.62), Vector2(3.1, 0.58), Vector2(3.16, 0.9), Vector2(3.1, 1.62), Vector2(1.5, 1.62)]
	prism(side, 2.2, Vector3.ZERO, "blue", {"axis": "x", "bevel": 0.05})
	mirror(func():
		box(Vector3(0.1, 0.98, 0.1), Vector3(1.02, 1.6, 2.98), "blue", {"bevel": 0.02, "shift": Vector2(-0.05, -0.16)})
		box(Vector3(0.1, 0.98, 0.12), Vector3(1.02, 1.6, 2.12), "blue", {"bevel": 0.02, "shift": Vector2(-0.05, 0)})
		box(Vector3(0.1, 0.98, 0.14), Vector3(1.02, 1.6, 1.57), "blue", {"bevel": 0.02, "shift": Vector2(-0.05, 0)})
		box(Vector3(0.012, 0.9, 0.84), Vector3(1.01, 1.62, 2.52), "glass", {"bevel": 0.0, "shift": Vector2(-0.05, -0.07)})
		box(Vector3(0.02, 0.05, 0.16), Vector3(1.105, 1.38, 2.22), "black", {"bevel": 0.008})
		box(Vector3(0.014, 0.86, 0.014), Vector3(1.1, 0.74, 2.1), "dark", {"bevel": 0.0})
		tube([Vector3(1.05, 2.3, 2.95), Vector3(1.28, 2.25, 3.05), Vector3(1.28, 1.75, 3.05), Vector3(1.08, 1.7, 3.0)], 0.014, "black", {"sides": 6})
		box(Vector3(0.2, 0.36, 0.05), Vector3(1.3, 1.8, 3.07), "black", {"bevel": 0.015})
		box(Vector3(0.3, 0.05, 0.3), Vector3(0.98, 0.42, 2.95), "dark", {"bevel": 0.01})
		box(Vector3(0.05, 0.2, 0.28), Vector3(0.98, 0.44, 2.95), "dark", {"bevel": 0.01})
		cylinder(Vector3(0.82, 0.86, 3.1), Vector3(0.82, 0.86, 3.2), 0.12, "grey", {"sides": 20, "bevel": 0.012})
		cylinder(Vector3(0.82, 0.86, 3.19), Vector3(0.82, 0.86, 3.215), 0.1, "glass", {"sides": 20})
		box(Vector3(0.1, 0.08, 0.05), Vector3(0.98, 1.1, 3.1), "amber", {"bevel": 0.01}))
	box(Vector3(2.1, 0.16, 1.5), Vector3(0, 2.56, 2.24), "blue", {"bevel": 0.06, "taper": 0.92})
	box(Vector3(2.1, 1.0, 0.06), Vector3(0, 1.6, 1.53), "blue", {"bevel": 0.01})
	box(Vector3(1.94, 0.94, 0.012), Vector3(0, 1.64, 3.04), "glass", {"bevel": 0.0, "shift": Vector2(0, -0.15)})
	tube([Vector3(0.1, 1.66, 3.1), Vector3(0.55, 2.0, 3.06)], 0.009, "black", {"sides": 6})
	tube([Vector3(-0.75, 1.66, 3.1), Vector3(-0.3, 2.0, 3.06)], 0.009, "black", {"sides": 6})
	# interior: banco, painel e volante
	box(Vector3(1.9, 0.3, 0.55), Vector3(0, 1.3, 1.95), "black", {"bevel": 0.05})
	box(Vector3(1.9, 0.62, 0.14), Vector3(0, 1.6, 1.68), "black", {"bevel": 0.05})
	box(Vector3(1.96, 0.24, 0.34), Vector3(0, 1.5, 2.86), "black", {"bevel": 0.05})
	at(Vector3(0.48, 1.84, 2.6), Vector3(-62, 0, 0), func(): lathe([Vector2(0.2, -0.014), Vector2(0.228, -0.014), Vector2(0.228, 0.014), Vector2(0.2, 0.014), Vector2(0.2, -0.014)], Vector3.ZERO, "black", {"sides": 22}))
	# grade e para-choque
	box(Vector3(1.3, 0.34, 0.03), Vector3(0, 1.08, 3.13), "black", {"bevel": 0.01})
	for i in 5:
		box(Vector3(1.26, 0.02, 0.03), Vector3(0, 1.12 + i * 0.062, 3.15), "grey", {"bevel": 0.004})
	box(Vector3(2.3, 0.26, 0.14), Vector3(0, 0.46, 3.18), "grey", {"bevel": 0.03})
	box(Vector3(0.44, 0.12, 0.012), Vector3(0, 0.53, 3.252), "white", {"bevel": 0.002})
	# carroceria de madeira com fueiros
	for i in 7:
		box(Vector3(2.36, 0.1, 0.08), Vector3(0, 0.9, -3.75 + i * 0.83), "dark", {"bevel": 0.008})
	for i in 12:
		box(Vector3(0.192, 0.045, 5.2), Vector3(-1.1 + i * 0.2, 1.0, -1.27), "planks", {"bevel": 0.006, "vary": 0.35})
	mirror(func():
		box(Vector3(0.05, 0.12, 5.24), Vector3(1.21, 0.96, -1.27), "rust", {"bevel": 0.01})
		for i in 3:
			box(Vector3(0.03, 0.16, 5.18), Vector3(1.19, 1.1 + i * 0.19, -1.27), "planks", {"bevel": 0.006, "vary": 0.35})
		for i in 6:
			box(Vector3(0.04, 0.62, 0.07), Vector3(1.226, 1.06, -3.8 + i * 1.01), "rust", {"bevel": 0.006}))
	for i in 3:
		box(Vector3(2.34, 0.16, 0.03), Vector3(0, 1.1 + i * 0.19, -3.87), "planks", {"bevel": 0.006, "vary": 0.35})
	for i in 5:
		box(Vector3(2.34, 0.16, 0.03), Vector3(0, 1.1 + i * 0.19, 1.34), "planks", {"bevel": 0.006, "vary": 0.35})
	mirror(func():
		box(Vector3(0.06, 1.0, 0.06), Vector3(0.9, 1.04, 1.385), "rust", {"bevel": 0.006})
		box(Vector3(0.07, 0.6, 0.04), Vector3(0.7, 1.06, -3.9), "rust", {"bevel": 0.006})
		box(Vector3(0.3, 0.1, 0.05), Vector3(0.95, 0.72, -3.93), "red", {"bevel": 0.01}))
	box(Vector3(2.2, 0.1, 0.08), Vector3(0, 0.55, -3.9), "rust", {"bevel": 0.01})
	mirror(func(): box(Vector3(0.06, 0.4, 0.06), Vector3(0.4, 0.56, -3.84), "dark", {"bevel": 0.006}))
