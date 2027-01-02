extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	for i in 5:
		at(Vector3.ZERO, Vector3(0, i * 72.0 + 10.0, 0), func():
			loft([[Vector3(-0.03, 0.07, 0.03), Vector3(0.03, 0.07, 0.03), Vector3(0.03, 0.13, 0.03), Vector3(-0.03, 0.13, 0.03)], [Vector3(-0.018, 0.055, 0.3), Vector3(0.018, 0.055, 0.3), Vector3(0.018, 0.085, 0.3), Vector3(-0.018, 0.085, 0.3)]], "black")
			cylinder(Vector3(-0.022, 0.028, 0.29), Vector3(0.022, 0.028, 0.29), 0.028, "black", {"sides": 14, "bevel": 0.005}))
	cylinder(Vector3(0, 0.07, 0), Vector3(0, 0.26, 0), 0.036, "black", {"sides": 14, "bevel": 0.006})
	cylinder(Vector3(0, 0.25, 0), Vector3(0, 0.42, 0), 0.017, "steel", {"sides": 12})
	box(Vector3(0.2, 0.04, 0.24), Vector3(0, 0.405, 0), "black", {"bevel": 0.008})
	box(Vector3(0.48, 0.085, 0.46), Vector3(0, 0.44, 0.02), "cloth", {"bevel": 0.035})
	tube([Vector3(0, 0.42, -0.1), Vector3(0, 0.44, -0.26), Vector3(0, 0.6, -0.29), Vector3(0, 0.78, -0.27)], 0.018, "black", {"sides": 8, "smooth": 3})
	box(Vector3(0.42, 0.44, 0.07), Vector3(0, 0.6, -0.24), "cloth", {"bevel": 0.03, "rot": Vector3(-7, 0, 0), "taper": 0.9})
	mirror(func():
		tube([Vector3(0.1, 0.425, 0.0), Vector3(0.28, 0.43, 0.0), Vector3(0.29, 0.62, 0.0)], 0.014, "black", {"sides": 8})
		box(Vector3(0.055, 0.03, 0.25), Vector3(0.29, 0.62, 0.02), "black", {"bevel": 0.012}))
