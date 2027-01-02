extends MeshKit


func build() -> void:
	for i in 4:
		box(Vector3(2.0, 0.05, 0.185), Vector3(0, 0.85, -0.29 + i * 0.19), "planks", {"vary": 0.4, "bevel": 0.005})
	for x in [-0.9, 0.9]:
		for z in [-0.3, 0.3]:
			box(Vector3(0.07, 0.85, 0.07), Vector3(x, 0, z), "green", {"bevel": 0.006})
		box(Vector3(0.05, 0.06, 0.6), Vector3(x, 0.2, 0), "green", {"bevel": 0.005})
	box(Vector3(1.8, 0.03, 0.6), Vector3(0, 0.24, 0), "metal_rust", {"bevel": 0.004})
	box(Vector3(2.0, 0.75, 0.025), Vector3(0, 0.92, -0.38), "plywood", {"bevel": 0.004})
	at(Vector3(0.72, 0.9, 0.2), Vector3(0, 0, 0), func():
		box(Vector3(0.17, 0.05, 0.2), Vector3.ZERO, "blue", {"bevel": 0.01})
		box(Vector3(0.13, 0.13, 0.09), Vector3(0, 0.05, -0.04), "blue", {"bevel": 0.014})
		box(Vector3(0.13, 0.12, 0.05), Vector3(0, 0.06, 0.09), "blue", {"bevel": 0.012})
		cylinder(Vector3(0, 0.1, 0.1), Vector3(0, 0.1, 0.24), 0.014, "steel", {"sides": 10})
		cylinder(Vector3(-0.1, 0.1, 0.225), Vector3(0.1, 0.1, 0.225), 0.008, "steel", {"sides": 8}))
	at(Vector3(-0.55, 0.9, 0.05), Vector3(0, 12, 0), func():
		box(Vector3(0.48, 0.2, 0.22), Vector3.ZERO, "red", {"bevel": 0.012})
		box(Vector3(0.49, 0.03, 0.23), Vector3(0, 0.15, 0), "red", {"bevel": 0.008})
		tube([Vector3(-0.1, 0.2, 0), Vector3(-0.1, 0.25, 0), Vector3(0.1, 0.25, 0), Vector3(0.1, 0.2, 0)], 0.01, "steel", {"sides": 6}))
	for i in 7:
		var x: float = -0.8 + i * 0.14
		box(Vector3(0.018, 0.2 + 0.02 * (i % 3), 0.008), Vector3(x, 1.28, -0.36), "steel", {"bevel": 0.002})
		box(Vector3(0.045, 0.035, 0.01), Vector3(x, 1.46 + 0.02 * (i % 3), -0.36), "steel", {"bevel": 0.003})
