extends MeshKit


func build() -> void:
	prism([Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0.3, 0.08), Vector2(0.15, 0.32), Vector2(0.1, 0.82), Vector2(-0.1, 0.82), Vector2(-0.15, 0.32), Vector2(-0.3, 0.08)], 2.4, Vector3.ZERO, "concrete", {"axis": "x", "bevel": 0.018})
	for x in [-0.7, 0.7]:
		tube([Vector3(x - 0.06, 0.81, 0), Vector3(x - 0.06, 0.87, 0), Vector3(x + 0.06, 0.87, 0), Vector3(x + 0.06, 0.81, 0)], 0.01, "rust", {"sides": 6})
