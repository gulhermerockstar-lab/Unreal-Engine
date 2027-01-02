extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func build():
	lathe([Vector2(0.0, 0.02), Vector2(0.27, 0.02), Vector2(0.28, 0.0), Vector2(0.293, 0.0), Vector2(0.293, 0.02), Vector2(0.283, 0.035), Vector2(0.283, 0.285), Vector2(0.296, 0.3), Vector2(0.283, 0.315), Vector2(0.283, 0.56), Vector2(0.296, 0.575), Vector2(0.283, 0.59), Vector2(0.283, 0.84), Vector2(0.293, 0.855), Vector2(0.293, 0.88), Vector2(0.28, 0.88), Vector2(0.27, 0.86), Vector2(0.0, 0.86)], Vector3.ZERO, "drum", {"sides": 32})
	cylinder(Vector3(0.18, 0.855, 0), Vector3(0.18, 0.876, 0), 0.035, "steel", {"sides": 14, "bevel": 0.004})
	box(Vector3(0.045, 0.012, 0.012), Vector3(0.18, 0.874, 0), "steel", {"bevel": 0.002})
	cylinder(Vector3(-0.19, 0.855, 0), Vector3(-0.19, 0.87, 0), 0.02, "steel", {"sides": 12, "bevel": 0.003})
