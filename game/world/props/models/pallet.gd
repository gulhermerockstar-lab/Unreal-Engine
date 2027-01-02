extends MeshKit


func build() -> void:
	for x in [-0.55, 0.0, 0.55]:
		for z in [-0.35, 0.0, 0.35]:
			box(Vector3(0.1, 0.09, 0.13), Vector3(x, 0.022, z), "planks", {"vary": 0.5, "bevel": 0.004})
	for z in [-0.35, 0.0, 0.35]:
		box(Vector3(1.2, 0.022, 0.1), Vector3(0, 0, z), "planks", {"vary": 0.5, "bevel": 0.003})
	for x in [-0.55, 0.0, 0.55]:
		box(Vector3(0.1, 0.022, 0.8), Vector3(x, 0.112, 0), "planks", {"vary": 0.5, "bevel": 0.003})
	for i in 9:
		if i == 6:
			continue
		box(Vector3(0.1, 0.02, 0.8), Vector3(-0.55 + i * 0.1375, 0.134, rand(-0.008, 0.008)), "planks", {"vary": 0.7, "bevel": 0.003, "rot": Vector3(0, rand(-1.2, 1.2), 0)})
