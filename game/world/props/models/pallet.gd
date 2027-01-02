extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	for z in [-0.35, 0.0, 0.35]:
		box(Vector3(1.2, 0.022, 0.1), Vector3(0, 0, z * 1.0), "planks", {"bevel": 0.004, "vary": 0.4})
		for x in [-0.55, 0.0, 0.55]:
			box(Vector3(0.1, 0.085, 0.1), Vector3(x, 0.02, z), "planks", {"bevel": 0.006, "vary": 0.5})
	for x in [-0.55, 0.0, 0.55]:
		box(Vector3(0.1, 0.022, 0.8), Vector3(x, 0.102, 0), "planks", {"bevel": 0.004, "vary": 0.4})
	for i in 7:
		box(Vector3(1.2, 0.022, 0.096), Vector3(rand(-0.008, 0.008), 0.121, -0.352 + i * 0.1173), "planks", {"bevel": 0.004, "vary": 0.5, "rot": Vector3(0, rand(-0.6, 0.6), rand(-0.3, 0.3))})
		for x in [-0.55, 0.0, 0.55]:
			cylinder(Vector3(x + 0.02, 0.138, -0.352 + i * 0.1173), Vector3(x + 0.02, 0.1445, -0.352 + i * 0.1173), 0.005, "rust", {"sides": 6})
