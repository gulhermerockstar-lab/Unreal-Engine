extends MeshKit
## Roteiro compatível com o Pagespool (frente em +Z, metros). Malha usada enquanto não há .glb.

func wheel(x: float, z: float, flat: bool) -> void:
	at(Vector3(x, 0.3 if not flat else 0.27, z), Vector3(0, 0, -90), func():
		lathe([Vector2(0.19, -0.09), Vector2(0.27, -0.095), Vector2(0.3, -0.07), Vector2(0.3, 0.07), Vector2(0.27, 0.095), Vector2(0.19, 0.09), Vector2(0.19, -0.09)], Vector3.ZERO, "rubber", {"sides": 26})
		lathe([Vector2(0.0, 0.055), Vector2(0.055, 0.06), Vector2(0.07, 0.035), Vector2(0.15, 0.02), Vector2(0.18, 0.08), Vector2(0.2, 0.085), Vector2(0.2, -0.085), Vector2(0.0, -0.085)], Vector3.ZERO, "steel", {"sides": 24}))

func arch(z: float) -> Array:
	var out: Array = []
	for i in 9:
		var a: float = PI - PI * i / 8.0
		out.append(Vector2(z + cos(a) * 0.37, 0.3 + sin(a) * 0.37))
	return out

func build():
	# carroceria reta dos anos 80, lateral recortada nas caixas de roda
	var side: Array = [Vector2(-2.16, 0.34), Vector2(-1.66, 0.24)]
	side.append_array(arch(-1.28))
	side.append_array([Vector2(-0.9, 0.22), Vector2(0.94, 0.22)])
	side.append_array(arch(1.33))
	side.append_array([Vector2(1.72, 0.26), Vector2(2.16, 0.32), Vector2(2.2, 0.52), Vector2(2.18, 0.78), Vector2(2.1, 0.84), Vector2(1.0, 0.93), Vector2(-1.25, 0.95), Vector2(-2.08, 0.93), Vector2(-2.19, 0.86), Vector2(-2.22, 0.55)])
	prism(side, 1.66, Vector3.ZERO, "body", {"axis": "x", "bevel": 0.05})
	box(Vector3(1.4, 0.16, 3.6), Vector3(0, 0.16, 0), "black", {"bevel": 0.02})
	# frisos, maçanetas e vincos das portas
	mirror(func():
		box(Vector3(0.022, 0.05, 1.7), Vector3(0.835, 0.52, 0.03), "black", {"bevel": 0.006})
		for z in [0.9, 0.02, -0.82]:
			box(Vector3(0.006, 0.62, 0.009), Vector3(0.829, 0.28, z), "black", {"bevel": 0.0})
		for z in [0.16, -0.7]:
			box(Vector3(0.025, 0.03, 0.13), Vector3(0.838, 0.76, z), "steel", {"bevel": 0.008})
		wheel(0.74, 1.33, false)
		wheel(0.74, -1.28, true)
		box(Vector3(0.24, 0.12, 0.1), Vector3(0.95, 0.94, 0.86), "black", {"bevel": 0.03})
		box(Vector3(0.1, 0.04, 0.05), Vector3(0.82, 0.96, 0.85), "black", {"bevel": 0.01}))
	# habitáculo: colunas, teto e vidros
	mirror(func():
		loft([[Vector3(0.79, 0.92, 1.0), Vector3(0.73, 0.92, 1.02), Vector3(0.73, 0.92, 0.94), Vector3(0.79, 0.92, 0.92)], [Vector3(0.63, 1.4, 0.3), Vector3(0.57, 1.4, 0.32), Vector3(0.57, 1.4, 0.24), Vector3(0.63, 1.4, 0.22)]], "body")
		box(Vector3(0.05, 0.47, 0.1), Vector3(0.765, 0.93, 0.0), "body", {"bevel": 0.01, "shift": Vector2(-0.14, -0.04)})
		loft([[Vector3(0.79, 0.93, -0.92), Vector3(0.72, 0.93, -0.92), Vector3(0.72, 0.93, -1.34), Vector3(0.79, 0.93, -1.34)], [Vector3(0.63, 1.4, -0.84), Vector3(0.57, 1.4, -0.84), Vector3(0.57, 1.4, -1.02), Vector3(0.63, 1.4, -1.02)]], "body")
		loft([[Vector3(0.772, 0.95, 0.93), Vector3(0.766, 0.95, 0.93), Vector3(0.766, 0.95, 0.05), Vector3(0.772, 0.95, 0.05)], [Vector3(0.632, 1.38, 0.24), Vector3(0.626, 1.38, 0.24), Vector3(0.626, 1.38, 0.0), Vector3(0.632, 1.38, 0.0)]], "glass"))
	box(Vector3(1.27, 0.05, 1.36), Vector3(0, 1.385, -0.36), "body", {"bevel": 0.022, "taper": 0.94})
	loft([[Vector3(-0.72, 0.94, 0.99), Vector3(0.72, 0.94, 0.99), Vector3(0.72, 0.94, 0.98), Vector3(-0.72, 0.94, 0.98)], [Vector3(-0.57, 1.39, 0.3), Vector3(0.57, 1.39, 0.3), Vector3(0.57, 1.39, 0.29), Vector3(-0.57, 1.39, 0.29)]], "glass")
	loft([[Vector3(-0.7, 0.95, -1.32), Vector3(0.7, 0.95, -1.32), Vector3(0.7, 0.95, -1.33), Vector3(-0.7, 0.95, -1.33)], [Vector3(-0.56, 1.39, -1.0), Vector3(0.56, 1.39, -1.0), Vector3(0.56, 1.39, -1.01), Vector3(-0.56, 1.39, -1.01)]], "glass")
	# interior visível pelos vidros
	mirror(func():
		box(Vector3(0.5, 0.5, 0.14), Vector3(0.36, 0.8, -0.16), "cloth", {"bevel": 0.05, "rot": Vector3(-10, 0, 0)})
		box(Vector3(0.24, 0.16, 0.09), Vector3(0.36, 1.28, -0.24), "cloth", {"bevel": 0.03}))
	box(Vector3(1.3, 0.4, 0.16), Vector3(0, 0.82, -0.95), "cloth", {"bevel": 0.05, "rot": Vector3(-10, 0, 0)})
	box(Vector3(1.38, 0.12, 0.34), Vector3(0, 0.9, 0.72), "black", {"bevel": 0.03})
	at(Vector3(0.36, 1.02, 0.46), Vector3(-65, 0, 0), func(): lathe([Vector2(0.165, -0.011), Vector2(0.188, -0.011), Vector2(0.188, 0.011), Vector2(0.165, 0.011), Vector2(0.165, -0.011)], Vector3.ZERO, "black", {"sides": 20}))
	# frente, traseira e para-choques
	box(Vector3(1.1, 0.17, 0.03), Vector3(0, 0.58, 2.19), "black", {"bevel": 0.008})
	for i in 5:
		box(Vector3(1.06, 0.012, 0.03), Vector3(0, 0.6 + i * 0.03, 2.203), "steel", {"bevel": 0.003})
	box(Vector3(1.7, 0.15, 0.16), Vector3(0, 0.36, 2.2), "black", {"bevel": 0.03})
	box(Vector3(1.7, 0.16, 0.16), Vector3(0, 0.38, -2.22), "black", {"bevel": 0.03})
	box(Vector3(0.4, 0.11, 0.01), Vector3(0, 0.62, -2.225), "white", {"bevel": 0.002})
	mirror(func():
		box(Vector3(0.26, 0.16, 0.05), Vector3(0.68, 0.585, 2.18), "steel", {"bevel": 0.012})
		box(Vector3(0.22, 0.125, 0.02), Vector3(0.68, 0.602, 2.2), "glass", {"bevel": 0.004})
		box(Vector3(0.34, 0.15, 0.04), Vector3(0.62, 0.66, -2.2), "red", {"bevel": 0.01})
		box(Vector3(0.1, 0.13, 0.03), Vector3(0.52, 0.67, -2.218), "amber", {"bevel": 0.006}))
	tube([Vector3(0.1, 0.95, 1.03), Vector3(0.5, 1.02, 0.93)], 0.007, "black", {"sides": 6})
	tube([Vector3(-0.55, 0.95, 1.03), Vector3(-0.12, 1.02, 0.93)], 0.007, "black", {"sides": 6})
	box(Vector3(1.4, 0.012, 0.014), Vector3(0, 0.935, 1.0), "black", {"bevel": 0.0})
	cylinder(Vector3(-0.5, 0.25, -2.0), Vector3(-0.5, 0.25, -2.32), 0.028, "rust", {"sides": 10})
