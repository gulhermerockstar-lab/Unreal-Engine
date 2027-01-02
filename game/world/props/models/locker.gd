extends MeshKit


func build() -> void:
	box(Vector3(0.9, 1.85, 0.48), Vector3(0, 0.08, 0), "blue", {"bevel": 0.008})
	box(Vector3(0.86, 0.08, 0.44), Vector3(0, 0, 0), "dark", {"bevel": 0.004})
	for i in 3:
		var x: float = -0.295 + i * 0.295
		box(Vector3(0.275, 1.78, 0.018), Vector3(x, 0.115, 0.246), "blue", {"bevel": 0.006})
		for k in 5:
			box(Vector3(0.15, 0.011, 0.01), Vector3(x, 1.6 + k * 0.03, 0.256), "black", {"bevel": 0.002})
		box(Vector3(0.018, 0.1, 0.022), Vector3(x + 0.1, 0.95, 0.262), "steel", {"bevel": 0.005})
