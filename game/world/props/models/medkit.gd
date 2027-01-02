extends MeshKit


func build() -> void:
	box(Vector3(0.42, 0.3, 0.16), Vector3(0, 0, 0), "metal_painted:d8d6cf", {"bevel": 0.02})
	box(Vector3(0.424, 0.012, 0.164), Vector3(0, 0.16, 0), "dark", {"bevel": 0.002})
	box(Vector3(0.05, 0.16, 0.006), Vector3(0, 0.07, 0.081), "metal_painted:3f8a52", {"bevel": 0.0})
	box(Vector3(0.16, 0.05, 0.006), Vector3(0, 0.125, 0.081), "metal_painted:3f8a52", {"bevel": 0.0})
	tube([Vector3(-0.07, 0.3, 0), Vector3(-0.07, 0.34, 0), Vector3(0.07, 0.34, 0), Vector3(0.07, 0.3, 0)], 0.01, "dark", {"sides": 6})
