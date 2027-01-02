extends MeshKit


func build() -> void:
	for x in [-1.2, 1.2]:
		for z in [-0.4, 0.4]:
			box(Vector3(0.07, 2.9, 0.07), Vector3(x, 0, z), "blue", {"bevel": 0.006})
		for i in 5:
			tube([Vector3(x, 0.15 + i * 0.55, -0.4), Vector3(x, 0.15 + i * 0.55 + 0.5, 0.4)], 0.012, "blue", {"sides": 5})
	for y in [0.15, 1.1, 2.05]:
		for z in [-0.4, 0.4]:
			box(Vector3(2.4, 0.11, 0.05), Vector3(0, y, z), "amber", {"bevel": 0.006})
		for i in 6:
			box(Vector3(0.36, 0.025, 0.86), Vector3(-0.97 + i * 0.39, y + 0.11, 0), "planks", {"vary": 0.5, "bevel": 0.003})
		for i in 4:
			if rand(0, 1) < 0.75:
				var s: float = rand(0.3, 0.5)
				box(Vector3(s, s * rand(0.6, 1.0), s), Vector3(-0.9 + i * 0.6, y + 0.137, rand(-0.12, 0.12)), ["cardboard", "cardboard", "planks", "dark"][int(rand(0, 3.99))], {"rot": Vector3(0, rand(-14, 14), 0), "vary": 0.4})
