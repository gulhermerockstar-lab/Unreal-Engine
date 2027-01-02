extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	# carretel deitado de lado, eixo em X
	for x in [-0.42, 0.42]:
		for i in 7:
			var y: float = -0.6 + i * 0.172
			var half: float = sqrt(maxf(0.64 - pow(absf(y + 0.084), 2.0), 0.02))
			box(Vector3(0.045, 0.165, half * 2.0), Vector3(x, 0.8 + y, 0), "planks", {"bevel": 0.005, "vary": 0.4})
		box(Vector3(0.03, 1.3, 0.14), Vector3(x + signf(x) * 0.036, 0.15, 0.3), "planks", {"bevel": 0.005, "vary": 0.4})
		box(Vector3(0.03, 1.3, 0.14), Vector3(x + signf(x) * 0.036, 0.15, -0.3), "planks", {"bevel": 0.005, "vary": 0.4})
		at(Vector3(x, 0.8, 0), Vector3(0, 0, 90), func(): lathe([Vector2(0.775, -0.03), Vector2(0.8, -0.03), Vector2(0.8, 0.03), Vector2(0.775, 0.03), Vector2(0.775, -0.03)], Vector3.ZERO, "rust", {"sides": 36}))
		for i in 6:
			var a: float = TAU * i / 6.0
			cylinder(Vector3(x - 0.05, 0.8 + cos(a) * 0.2, sin(a) * 0.2), Vector3(x + 0.05, 0.8 + cos(a) * 0.2, sin(a) * 0.2), 0.016, "rust", {"sides": 6})
	cylinder(Vector3(-0.41, 0.8, 0), Vector3(0.41, 0.8, 0), 0.36, "planks", {"sides": 24})
	at(Vector3(0, 0.8, 0), Vector3(0, 0, 90), func():
		for i in 13:
			lathe([Vector2(0.36, -0.03), Vector2(0.46, -0.03), Vector2(0.487, 0.0), Vector2(0.46, 0.03), Vector2(0.36, 0.03), Vector2(0.36, -0.03)], Vector3(0, -0.36 + i * 0.06, 0), "rubber", {"sides": 28, "vary": 0.3}))
	tube([Vector3(0.3, 0.33, 0.1), Vector3(0.3, 0.3, 0.35), Vector3(0.33, 0.05, 0.75), Vector3(0.45, 0.03, 1.1), Vector3(0.2, 0.03, 1.4)], 0.028, "rubber", {"sides": 8, "smooth": 4})
