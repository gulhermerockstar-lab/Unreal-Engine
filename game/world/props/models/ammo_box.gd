extends MeshKit


func build() -> void:
	box(Vector3(0.62, 0.26, 0.34), Vector3(0, 0, 0), "metal_painted:5a6345", {"bevel": 0.01})
	box(Vector3(0.64, 0.07, 0.36), Vector3(0, 0.255, 0), "metal_painted:5a6345", {"bevel": 0.012})
	for x in [-0.2, 0.2]:
		box(Vector3(0.05, 0.1, 0.016), Vector3(x, 0.2, 0.178), "steel", {"bevel": 0.004})
	for x in [-1.0, 1.0]:
		tube([Vector3(x * 0.315, 0.2, -0.07), Vector3(x * 0.35, 0.13, -0.07), Vector3(x * 0.35, 0.13, 0.07), Vector3(x * 0.315, 0.2, 0.07)], 0.008, "steel", {"sides": 5})
	box(Vector3(0.22, 0.05, 0.003), Vector3(0, 0.1, 0.172), "amber", {"bevel": 0.0})
