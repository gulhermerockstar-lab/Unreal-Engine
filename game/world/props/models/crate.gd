extends MeshKit


func build() -> void:
	for s in [-1.0, 1.0]:
		for i in 5:
			var y: float = 0.05 + i * 0.18
			box(Vector3(0.98, 0.172, 0.022), Vector3(0, y, s * 0.46), "planks", {"vary": 0.6, "bevel": 0.004})
			box(Vector3(0.022, 0.172, 0.9), Vector3(s * 0.48, y, 0), "planks", {"vary": 0.6, "bevel": 0.004})
		for x in [-0.44, 0.44]:
			box(Vector3(0.1, 0.96, 0.026), Vector3(x, 0.01, s * 0.484), "planks", {"vary": 0.4, "bevel": 0.005})
		box(Vector3(0.1, 1.12, 0.024), Vector3(0, -0.07, s * 0.483), "planks", {"rot": Vector3(0, 0, 41), "bevel": 0.005})
		for z in [-0.41, 0.41]:
			box(Vector3(0.026, 0.96, 0.1), Vector3(s * 0.503, 0.01, z), "planks", {"vary": 0.4, "bevel": 0.005})
	for i in 6:
		box(Vector3(0.16, 0.024, 1.0), Vector3(-0.41 + i * 0.164, 0.95, 0), "planks", {"vary": 0.6, "bevel": 0.004})
		box(Vector3(0.16, 0.024, 0.96), Vector3(-0.41 + i * 0.164, 0.03, 0), "planks", {"bevel": 0.0})
