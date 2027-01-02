extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	for i in 4:
		box(Vector3(2.2, 0.06, 0.19), Vector3(0, 0.84, -0.3 + i * 0.196), "planks", {"bevel": 0.007, "vary": 0.35})
	mirror(func():
		for z in [-0.3, 0.3]:
			box(Vector3(0.08, 0.84, 0.08), Vector3(0.98, 0, z), "green", {"bevel": 0.008})
		box(Vector3(0.05, 0.08, 0.6), Vector3(0.98, 0.72, 0), "green", {"bevel": 0.006})
		box(Vector3(0.05, 0.06, 0.6), Vector3(0.98, 0.18, 0), "green", {"bevel": 0.006}))
	box(Vector3(1.96, 0.08, 0.05), Vector3(0, 0.74, 0.31), "green", {"bevel": 0.006})
	box(Vector3(1.96, 0.03, 0.62), Vector3(0, 0.22, 0), "plywood", {"bevel": 0.005})
	# painel de ferramentas
	box(Vector3(2.2, 0.8, 0.03), Vector3(0, 0.88, -0.4), "plywood", {"bevel": 0.005})
	for i in 7:
		var x: float = -0.9 + i * 0.2
		box(Vector3(0.022, 0.22 - i * 0.012, 0.01), Vector3(x, 1.28, -0.374), "steel", {"bevel": 0.003})
		cylinder(Vector3(x, 1.28, -0.374), Vector3(x, 1.265, -0.374), 0.022, "steel", {"sides": 8})
		cylinder(Vector3(x, 1.52 - i * 0.012, -0.39), Vector3(x, 1.52 - i * 0.012, -0.36), 0.006, "rust", {"sides": 6})
	box(Vector3(0.1, 0.045, 0.045), Vector3(0.7, 1.5, -0.36), "dark", {"bevel": 0.008})
	box(Vector3(0.028, 0.3, 0.028), Vector3(0.7, 1.22, -0.36), "planks", {"bevel": 0.008})
	# morsa
	at(Vector3(0.72, 0.9, 0.2), Vector3.ZERO, func():
		cylinder(Vector3(0, 0, 0), Vector3(0, 0.05, 0), 0.1, "blue", {"sides": 18, "bevel": 0.008})
		box(Vector3(0.13, 0.09, 0.2), Vector3(0, 0.04, 0), "blue", {"bevel": 0.02})
		box(Vector3(0.17, 0.08, 0.05), Vector3(0, 0.12, 0.04), "blue", {"bevel": 0.012})
		box(Vector3(0.17, 0.08, 0.05), Vector3(0, 0.12, 0.13), "blue", {"bevel": 0.012})
		box(Vector3(0.06, 0.05, 0.16), Vector3(0, 0.07, 0.12), "steel", {"bevel": 0.006})
		cylinder(Vector3(0, 0.095, 0.18), Vector3(0, 0.095, 0.27), 0.016, "steel", {"sides": 10})
		cylinder(Vector3(-0.11, 0.095, 0.255), Vector3(0.11, 0.095, 0.255), 0.008, "steel", {"sides": 8}))
	# caixa de ferramentas, latas e peças
	box(Vector3(0.46, 0.2, 0.22), Vector3(-0.6, 0.9, 0.02), "red", {"bevel": 0.012})
	box(Vector3(0.47, 0.04, 0.23), Vector3(-0.6, 1.095, 0.02), "red", {"bevel": 0.012})
	tube([Vector3(-0.72, 1.13, 0.02), Vector3(-0.72, 1.18, 0.02), Vector3(-0.48, 1.18, 0.02), Vector3(-0.48, 1.13, 0.02)], 0.009, "steel", {"sides": 6})
	for i in 4:
		cylinder(Vector3(-0.15 + i * 0.13, 0.9, -0.22), Vector3(-0.15 + i * 0.13, 1.02 + i % 2 * 0.04, -0.22), 0.05, ["steel", "rust", "white", "green"][i], {"sides": 16, "bevel": 0.005})
	for i in 5:
		cylinder(Vector3(rand(-0.3, 0.4), 0.91, rand(0.0, 0.28)), Vector3(rand(-0.3, 0.4), 0.91, rand(0.0, 0.28)), 0.011, "steel", {"sides": 6})
	box(Vector3(0.5, 0.3, 0.4), Vector3(-0.55, 0.25, 0.02), "cardboard", {"bevel": 0.006, "rot": Vector3(0, 8, 0)})
	cylinder(Vector3(0.35, 0.25, 0.0), Vector3(0.35, 0.55, 0.0), 0.15, "grey", {"sides": 20, "bevel": 0.01})
