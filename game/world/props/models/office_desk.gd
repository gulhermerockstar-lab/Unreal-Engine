extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	box(Vector3(1.6, 0.035, 0.78), Vector3(0, 0.715, 0), "plywood", {"bevel": 0.006})
	box(Vector3(1.5, 0.4, 0.02), Vector3(0, 0.32, -0.33), "grey", {"bevel": 0.004})
	mirror(func():
		box(Vector3(0.05, 0.69, 0.05), Vector3(0.74, 0.03, 0.3), "dark", {"bevel": 0.006})
		box(Vector3(0.05, 0.69, 0.05), Vector3(0.74, 0.03, -0.32), "dark", {"bevel": 0.006})
		box(Vector3(0.06, 0.03, 0.74), Vector3(0.74, 0, 0), "dark", {"bevel": 0.008}))
	# gaveteiro
	box(Vector3(0.42, 0.56, 0.6), Vector3(0.48, 0.155, 0.0), "grey", {"bevel": 0.008})
	for i in 3:
		box(Vector3(0.4, 0.17, 0.02), Vector3(0.48, 0.17 + i * 0.18, 0.302), "grey", {"bevel": 0.005})
		box(Vector3(0.12, 0.014, 0.022), Vector3(0.48, 0.25 + i * 0.18, 0.32), "steel", {"bevel": 0.004})
	# monitor de tubo, gabinete, teclado e mouse
	at(Vector3(-0.12, 0.75, -0.08), Vector3(0, 14, 0), func():
		cylinder(Vector3(0, 0, -0.02), Vector3(0, 0.025, -0.02), 0.13, "white", {"sides": 20, "bevel": 0.006})
		cylinder(Vector3(0, 0.02, -0.02), Vector3(0, 0.07, -0.02), 0.05, "white", {"sides": 14})
		box(Vector3(0.4, 0.34, 0.1), Vector3(0, 0.06, 0.1), "white", {"bevel": 0.02})
		loft([[Vector3(-0.185, 0.08, 0.06), Vector3(0.185, 0.08, 0.06), Vector3(0.185, 0.385, 0.06), Vector3(-0.185, 0.385, 0.06)], [Vector3(-0.15, 0.1, -0.12), Vector3(0.15, 0.1, -0.12), Vector3(0.15, 0.34, -0.12), Vector3(-0.15, 0.34, -0.12)], [Vector3(-0.1, 0.12, -0.26), Vector3(0.1, 0.12, -0.26), Vector3(0.1, 0.27, -0.26), Vector3(-0.1, 0.27, -0.26)]], "white")
		box(Vector3(0.32, 0.25, 0.008), Vector3(0, 0.115, 0.148), "screen", {"bevel": 0.002}))
	box(Vector3(0.44, 0.022, 0.16), Vector3(-0.1, 0.75, 0.26), "white", {"bevel": 0.005, "rot": Vector3(3, 4, 0)})
	for r in 4:
		for k in 13:
			box(Vector3(0.024, 0.01, 0.024), Vector3(-0.28 + k * 0.03, 0.77, 0.215 + r * 0.03), "white", {"bevel": 0.003, "rot": Vector3(0, 4, 0)})
	ball(Vector3(0.06, 0.04, 0.1), Vector3(0.22, 0.765, 0.27), "white", {"detail": 1, "flat": 0.4})
	box(Vector3(0.19, 0.42, 0.44), Vector3(-0.56, 0.0, -0.06), "white", {"bevel": 0.008})
	box(Vector3(0.15, 0.04, 0.01), Vector3(-0.56, 0.34, 0.163), "grey", {"bevel": 0.002})
	box(Vector3(0.15, 0.04, 0.01), Vector3(-0.56, 0.28, 0.163), "grey", {"bevel": 0.002})
	# luminária, papéis e caneca
	cylinder(Vector3(0.62, 0.75, -0.22), Vector3(0.62, 0.772, -0.22), 0.085, "black", {"sides": 18, "bevel": 0.005})
	tube([Vector3(0.62, 0.77, -0.22), Vector3(0.7, 1.05, -0.26), Vector3(0.5, 1.2, -0.12)], 0.011, "black", {"sides": 8})
	at(Vector3(0.48, 1.16, -0.1), Vector3(25, 0, 30), func(): lathe([Vector2(0.025, 0.08), Vector2(0.08, 0.0), Vector2(0.074, 0.0), Vector2(0.02, 0.072), Vector2(0.025, 0.08)], Vector3.ZERO, "black", {"sides": 18}))
	for i in 5:
		box(Vector3(0.21, 0.004, 0.297), Vector3(0.42 + rand(-0.03, 0.03), 0.7495 + i * 0.0042, 0.1 + rand(-0.03, 0.03)), "paper", {"bevel": 0.0, "rot": Vector3(0, rand(-14, 14), 0)})
	lathe([Vector2(0.0, 0.0), Vector2(0.038, 0.0), Vector2(0.04, 0.095), Vector2(0.035, 0.095), Vector2(0.034, 0.01), Vector2(0.0, 0.01)], Vector3(-0.6, 0.75, 0.2), "red", {"sides": 18})
