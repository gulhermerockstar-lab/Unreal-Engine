extends MeshKit


func build() -> void:
	for i in 5:
		var a: float = i * TAU / 5.0 + 0.2
		var d: Vector3 = Vector3(cos(a), 0, sin(a))
		tube([Vector3(0, 0.1, 0), d * 0.28 + Vector3(0, 0.075, 0)], 0.018, "dark", {"sides": 6})
		ball(0.055, d * 0.28 + Vector3(0, 0.028, 0), "rubber", {"detail": 1})
	cylinder(Vector3(0, 0.08, 0), Vector3(0, 0.42, 0), 0.026, "steel", {"sides": 12})
	box(Vector3(0.47, 0.09, 0.46), Vector3(0, 0.42, 0), "cloth", {"bevel": 0.035})
	box(Vector3(0.42, 0.46, 0.07), Vector3(0, 0.6, -0.235), "cloth", {"bevel": 0.03, "rot": Vector3(-8, 0, 0)})
	tube([Vector3(0, 0.42, -0.16), Vector3(0, 0.44, -0.27), Vector3(0, 0.72, -0.285)], 0.016, "dark", {"sides": 6})
	for x in [-0.27, 0.27]:
		tube([Vector3(x * 0.8, 0.44, 0), Vector3(x, 0.46, 0), Vector3(x, 0.64, -0.03)], 0.013, "dark", {"sides": 6})
		box(Vector3(0.055, 0.03, 0.26), Vector3(x, 0.64, 0), "rubber", {"bevel": 0.01})
