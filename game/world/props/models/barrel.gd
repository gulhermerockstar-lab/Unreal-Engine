extends MeshKit


func build() -> void:
	lathe([Vector2(0, 0.02), Vector2(0.27, 0.02), Vector2(0.285, 0.0), Vector2(0.292, 0.02), Vector2(0.285, 0.05), Vector2(0.283, 0.27), Vector2(0.296, 0.29), Vector2(0.283, 0.31), Vector2(0.283, 0.56), Vector2(0.296, 0.58), Vector2(0.283, 0.6), Vector2(0.285, 0.83), Vector2(0.293, 0.86), Vector2(0.285, 0.88), Vector2(0.272, 0.875), Vector2(0.27, 0.85), Vector2(0, 0.85)], Vector3.ZERO, "drum", {"sides": 28})
	cylinder(Vector3(0.17, 0.85, 0), Vector3(0.17, 0.874, 0), 0.034, "steel", {"bevel": 0.006})
	cylinder(Vector3(-0.19, 0.85, 0.05), Vector3(-0.19, 0.866, 0.05), 0.018, "steel", {"bevel": 0.004})
