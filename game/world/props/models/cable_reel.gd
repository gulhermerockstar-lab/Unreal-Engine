extends MeshKit


func build() -> void:
	for x in [-0.33, 0.33]:
		cylinder(Vector3(x - 0.03, 0.7, 0), Vector3(x + 0.03, 0.7, 0), 0.7, "planks", {"sides": 30, "bevel": 0.006})
		cylinder(Vector3(x + 0.032 * signf(x), 0.7, 0), Vector3(x + 0.045 * signf(x), 0.7, 0), 0.1, "rust", {"sides": 14, "bevel": 0.003})
		for k in 6:
			var a: float = k * TAU / 6.0
			ball(0.035, Vector3(x + 0.035 * signf(x), 0.7 + sin(a) * 0.28, cos(a) * 0.28), "steel", {"detail": 0})
	for i in 13:
		lathe([Vector2(0.45, -0.022), Vector2(0.475, 0), Vector2(0.45, 0.022), Vector2(0.4, 0.022), Vector2(0.4, -0.022), Vector2(0.45, -0.022)], Vector3(-0.28 + i * 0.046, 0.7, 0), "black", {"sides": 26, "rot": Vector3(0, 0, 90)})
