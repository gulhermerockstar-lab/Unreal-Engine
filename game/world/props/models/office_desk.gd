extends MeshKit


func build() -> void:
	box(Vector3(1.6, 0.032, 0.76), Vector3(0, 0.715, 0), "plywood", {"bevel": 0.005})
	for x in [-0.76, 0.76]:
		box(Vector3(0.03, 0.715, 0.7), Vector3(x, 0, 0), "grey", {"bevel": 0.004})
	box(Vector3(1.5, 0.42, 0.018), Vector3(0, 0.29, -0.3), "grey", {"bevel": 0.003})
	box(Vector3(0.42, 0.56, 0.62), Vector3(0.51, 0.15, 0.02), "grey", {"bevel": 0.006})
	for i in 3:
		box(Vector3(0.4, 0.17, 0.02), Vector3(0.51, 0.165 + i * 0.182, 0.335), "grey", {"bevel": 0.006})
		box(Vector3(0.13, 0.014, 0.022), Vector3(0.51, 0.25 + i * 0.182, 0.353), "dark", {"bevel": 0.004})
	# Monitor de tubo, teclado e papéis
	at(Vector3(-0.28, 0.747, -0.1), Vector3(0, 14, 0), func():
		box(Vector3(0.24, 0.03, 0.22), Vector3.ZERO, "white", {"bevel": 0.008})
		box(Vector3(0.4, 0.35, 0.06), Vector3(0, 0.045, 0.09), "white", {"bevel": 0.014})
		box(Vector3(0.34, 0.28, 0.3), Vector3(0, 0.075, -0.09), "white", {"bevel": 0.03, "taper": 0.85})
		box(Vector3(0.325, 0.255, 0.01), Vector3(0, 0.1, 0.119), "screen", {"bevel": 0.004}))
	at(Vector3(-0.24, 0.747, 0.2), Vector3(0, 6, 0), func():
		box(Vector3(0.44, 0.022, 0.16), Vector3.ZERO, "white", {"bevel": 0.005})
		for r in 4:
			for c in 13:
				box(Vector3(0.026, 0.01, 0.026), Vector3(-0.19 + c * 0.031, 0.019, -0.05 + r * 0.032), "white", {"bevel": 0.003, "vary": 0.25}))
	for i in 7:
		box(Vector3(0.21, 0.002, 0.297), Vector3(0.38 + rand(-0.12, 0.12), 0.747 + i * 0.002, rand(-0.08, 0.12)), "paper", {"bevel": 0.0, "rot": Vector3(0, rand(-40, 40), 0), "vary": 0.3})
	lathe([Vector2(0, 0), Vector2(0.036, 0), Vector2(0.04, 0.09), Vector2(0.036, 0.09), Vector2(0.033, 0.01), Vector2(0, 0.01)], Vector3(0.12, 0.747, 0.24), "red", {"sides": 16})
