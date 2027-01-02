extends GripKit
## Metralhadora LMG-6: tampa de alimentação, fita aparente, caixa de munição e alça de transporte.

const MARKS := {
	"Muzzle": Vector3(0, 0.086, -0.752), "GripL": Vector3(0, 0.040, -0.350), "Eject": Vector3(0.028, 0.070, -0.090),
	"Sight": Vector3(0, 0.1760, 0.145), "Optic": Vector3(0, 0.1452, -0.020), "Tip": Vector3(0, 0.086, -0.700),
	"Under": Vector3(0, 0.046, -0.330), "Light": Vector3(0.031, 0.072, -0.400), "MagHand": Vector3(-0.030, -0.070, -0.130),
	"Charge": Vector3(0.045, 0.070, -0.040),
}


func build() -> void:
	prism(rounded([Vector2(-0.290, 0.050), Vector2(-0.290, 0.112), Vector2(0.090, 0.112), Vector2(0.104, 0.098), Vector2(0.100, 0.050), Vector2(0.050, 0.036), Vector2(-0.070, 0.036), Vector2(-0.080, 0.044)], 0.004), 0.044, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.004})
	# Tampa articulada
	part("cover", Vector3(0, 0.112, -0.205), func() -> void:
		prism(rounded([Vector2(0.0, 0.0), Vector2(0.010, 0.020), Vector2(0.240, 0.0235), Vector2(0.272, 0.014), Vector2(0.275, 0.0)], 0.005), 0.046, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.005})
		rail(0.245, 0.030, 0.0235)
		cylinder(Vector3(-0.024, 0.004, 0.0), Vector3(0.024, 0.004, 0.0), 0.0062, "dark_steel")
		mirror(func() -> void:
			box(Vector3(0.0036, 0.009, 0.022), Vector3(0.0235, 0.003, 0.250), "dark_steel")))
	mirror(func() -> void:
		for i in 6:
			cylinder(Vector3(0.0215, 0.060, 0.080 - i * 0.062), Vector3(0.0234, 0.060, 0.080 - i * 0.062), 0.0030, "dark_steel"))
	box(Vector3(0.0024, 0.018, 0.060), Vector3(0.0215, 0.058, -0.090), "void", {"bevel": 0.0})
	part("bolt", Vector3(0.0225, 0.067, -0.090), func() -> void:
		box(Vector3(0.0026, 0.014, 0.056), Vector3(0, -0.007, 0), "steel"))
	part("charging", Vector3(0.022, 0.088, -0.120), func() -> void:
		cylinder(Vector3(0, 0, 0), Vector3(0.022, 0, 0), 0.0042, "dark_steel")
		box(Vector3(0.012, 0.030, 0.012), Vector3(0.024, -0.018, 0), "polymer", {"bevel": 0.003}))
	box(Vector3(0.0020, 0.006, 0.170), Vector3(0.0220, 0.085, -0.045), "void", {"bevel": 0.0})
	# Bandeja e fita: cartuchos em elos entrando pela esquerda
	box(Vector3(0.024, 0.006, 0.076), Vector3(-0.032, 0.099, -0.135), "gunmetal")
	part("belt", Vector3(-0.026, 0.110, -0.105), func() -> void:
		for i in 7:
			var a: float = clampf((i - 1.5) * 0.30, 0.0, 1.5)
			var p: Vector3 = Vector3(-i * 0.0105 * cos(a * 0.6), -maxf(0.0, i - 1.5) * 0.0105 * sin(a), 0)
			cartridge(p, 0.0046, 0.046)
			box(Vector3(0.011, 0.0105, 0.008), p + Vector3(0, -0.0052, -0.016), "dark_steel", {"bevel": 0.001}))
	part("mag", Vector3(-0.022, 0.030, -0.130), func() -> void:
		box(Vector3(0.078, 0.118, 0.112), Vector3(-0.014, -0.112, 0), "olive", {"bevel": 0.006})
		box(Vector3(0.082, 0.012, 0.116), Vector3(-0.014, -0.004, 0), "olive", {"bevel": 0.003})
		box(Vector3(0.036, 0.022, 0.060), Vector3(0.012, 0.004, 0), "black")
		for i in 3:
			box(Vector3(0.081, 0.0045, 0.090), Vector3(-0.014, -0.090 + i * 0.028, 0), "olive", {"bevel": 0.0018})
		box(Vector3(0.022, 0.030, 0.0035), Vector3(-0.014, -0.030, 0.058), "dark_steel"))
	pistol_grip("polymer", 0.34, -0.086, 0.032, 0.050)
	trigger_group(-0.046, 0.036, "gunmetal")
	# Guarda-mão e cano com ventilação
	var guard: Array = rounded([Vector2(-0.020, 0.040), Vector2(0.020, 0.040), Vector2(0.027, 0.056), Vector2(0.026, 0.084), Vector2(-0.026, 0.084), Vector2(-0.027, 0.056)], 0.007)
	prism(guard, 0.160, Vector3(0, 0, -0.368), "polymer", {"bevel": 0.005})
	mirror(func() -> void:
		for i in 5:
			box(Vector3(0.0030, 0.015, 0.011), Vector3(0.0262, 0.056, -0.315 - i * 0.026), "rubber", {"bevel": 0.0014}))
	cylinder(Vector3(0, 0.086, -0.290), Vector3(0, 0.086, -0.330), 0.0200, "gunmetal")
	barrel(-0.300, -0.706, 0.086, 0.0128, 0.0105, "dark_steel")
	for i in 6:
		cylinder(Vector3(0, 0.086, -0.345 - i * 0.018), Vector3(0, 0.086, -0.351 - i * 0.018), 0.0165, "gunmetal")
	cylinder(Vector3(0, 0.056, -0.440), Vector3(0, 0.056, -0.560), 0.0085, "black")
	box(Vector3(0.022, 0.050, 0.026), Vector3(0, 0.050, -0.556), "gunmetal", {"bevel": 0.004})
	lathe([Vector2(0.0060, 0.0), Vector2(0.0120, 0.0), Vector2(0.0130, 0.001), Vector2(0.0115, 0.034), Vector2(0.0115, 0.050), Vector2(0.0060, 0.050), Vector2(0.0060, 0.0)], Vector3(0, 0.086, -0.748), "dark_steel", {"rot": Vector3(90, 0, 0)})
	tube([Vector3(0.016, 0.100, -0.310), Vector3(0.030, 0.128, -0.318), Vector3(0.036, 0.140, -0.330)], 0.0045, "black")
	cylinder(Vector3(0.036, 0.140, -0.318), Vector3(0.036, 0.140, -0.425), 0.0105, "polymer", {"bevel": 0.003})
	mirror(func() -> void:
		cylinder(Vector3(0.014, 0.044, -0.560), Vector3(0.022, 0.030, -0.360), 0.0052, "black")
		ball(Vector3(0.016, 0.014, 0.018), Vector3(0.0222, 0.0295, -0.355), "rubber"))
	# Coronha
	prism(rounded([Vector2(0.095, 0.060), Vector2(0.095, 0.106), Vector2(0.290, 0.108), Vector2(0.290, -0.030), Vector2(0.262, -0.032), Vector2(0.215, 0.026)], 0.008), 0.040, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.007})
	box(Vector3(0.042, 0.142, 0.014), Vector3(0, -0.033, 0.296), "rubber", {"bevel": 0.004})
	part("irons", Vector3.ZERO, func() -> void:
		box(Vector3(0.022, 0.010, 0.020), Vector3(0, 0.1445, 0.030), "black")
		mirror(func() -> void:
			box(Vector3(0.0080, 0.0225, 0.005), Vector3(0.0060, 0.1535, 0.030), "black", {"bevel": 0.0006}))
		box(Vector3(0.0045, 0.0160, 0.005), Vector3(0, 0.1535, 0.030), "black", {"bevel": 0.0004})
		box(Vector3(0.010, 0.072, 0.012), Vector3(0, 0.096, -0.556), "black", {"taper": 0.7})
		box(Vector3(0.0022, 0.013, 0.004), Vector3(0, 0.1628, -0.556), "black", {"bevel": 0.0003})
		mirror(func() -> void:
			box(Vector3(0.0022, 0.021, 0.010), Vector3(0.0105, 0.1620, -0.556), "black")
			box(Vector3(0.010, 0.0035, 0.010), Vector3(0.0055, 0.1605, -0.556), "black")))
