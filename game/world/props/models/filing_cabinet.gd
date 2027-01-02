extends MeshKit


func build() -> void:
	box(Vector3(0.47, 1.33, 0.62), Vector3(0, 0, 0), "grey", {"bevel": 0.008})
	for i in 4:
		box(Vector3(0.43, 0.3, 0.02), Vector3(0, 0.05 + i * 0.318, 0.315), "grey", {"bevel": 0.007})
		box(Vector3(0.12, 0.02, 0.03), Vector3(0, 0.25 + i * 0.318, 0.335), "steel", {"bevel": 0.006})
		box(Vector3(0.09, 0.045, 0.006), Vector3(0, 0.285 + i * 0.318, 0.327), "paper", {"bevel": 0.001})
