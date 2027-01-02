extends MeshKit


func build() -> void:
	for row in 4:
		for i in 5 - (row % 2):
			ball(Vector3(0.58, 0.2, 0.36), Vector3(-1.0 + i * 0.5 + 0.25 * (row % 2), 0.09 + row * 0.165, rand(-0.03, 0.03)), "fabric", {"detail": 2, "flat": 0.25, "rough": 0.03, "rot": Vector3(0, rand(-9, 9), rand(-4, 4)), "vary": 0.35})
