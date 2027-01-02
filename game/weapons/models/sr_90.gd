extends GripKit
## Fuzil de precisão SR-90: chassi de alumínio, cano pesado, ferrolho manual e bipé dobrado.

const MARKS := {
	"Muzzle": Vector3(0, 0.088, -0.905), "GripL": Vector3(0, 0.036, -0.300), "Eject": Vector3(0.020, 0.094, -0.085),
	"Sight": Vector3(0, 0.160, 0.110), "Optic": Vector3(0, 0.1222, -0.045), "Tip": Vector3(0, 0.088, -0.852),
	"Under": Vector3(0, 0.040, -0.300), "Light": Vector3(0.028, 0.070, -0.420), "MagHand": Vector3(0, -0.010, -0.125),
	"Charge": Vector3(0.065, 0.066, 0.010),
}


func build() -> void:
	# Chassi
	prism(rounded([Vector2(-0.470, 0.046), Vector2(-0.462, 0.072), Vector2(0.060, 0.072), Vector2(0.066, 0.050), Vector2(0.030, 0.030), Vector2(-0.070, 0.028), Vector2(-0.078, 0.008), Vector2(-0.170, 0.008), Vector2(-0.180, 0.034), Vector2(-0.440, 0.038)], 0.005), 0.040, Vector3.ZERO, "tan", {"axis": "x", "bevel": 0.005})
	mirror(func() -> void:
		for i in 5:
			box(Vector3(0.0016, 0.011, 0.030), Vector3(0.0196, 0.050, -0.215 - i * 0.046), "void", {"bevel": 0.0})
			box(Vector3(0.0030, 0.0022, 0.036), Vector3(0.0196, 0.0620, -0.215 - i * 0.046), "tan", {"bevel": 0.0008})
		box(Vector3(0.0035, 0.010, 0.230), Vector3(0.0205, 0.0655, -0.330), "tan", {"bevel": 0.0014}))
	for side: float in [-1.0, 1.0]:
		for z: float in [0.040, -0.060, -0.185, -0.445]:
			screw(Vector3(side * 0.0201, 0.058, z), side, 0.0036)
	# Caixa da culatra e trilho
	cylinder(Vector3(0, 0.088, 0.058), Vector3(0, 0.088, -0.215), 0.0185, "gunmetal", {"sides": 32, "bevel": 0.002})
	box(Vector3(0.026, 0.008, 0.245), Vector3(0, 0.1055, -0.078), "gunmetal")
	rail(0.045, -0.200, 0.113)
	box(Vector3(0.010, 0.0165, 0.082), Vector3(0.0145, 0.083, -0.085), "void", {"bevel": 0.0})
	# Ferrolho: gira em torno do eixo e recua
	part("bolt", Vector3(0, 0.088, 0.010), func() -> void:
		cylinder(Vector3(0, 0, 0.052), Vector3(0, 0, -0.135), 0.0138, "steel", {"sides": 28})
		lathe([Vector2(0, 0), Vector2(0.0120, 0), Vector2(0.0160, 0.003), Vector2(0.0160, 0.024), Vector2(0.0140, 0.026), Vector2(0, 0.026)], Vector3(0, 0, 0.050), "black", {"rot": Vector3(90, 0, 0)})
		tube([Vector3(0.010, -0.002, 0), Vector3(0.028, -0.007, 0.002), Vector3(0.046, -0.015, 0.005), Vector3(0.060, -0.022, 0.006)], [0.0052, 0.0046, 0.0040, 0.0040], "steel", {"sides": 12})
		ball(0.021, Vector3(0.068, -0.0262, 0.007), "black")
		cylinder(Vector3(0.058, -0.0212, 0.006), Vector3(0.063, -0.0236, 0.0066), 0.0065, "black"))
	# Cano canelado e freio de boca
	cylinder(Vector3(0, 0.088, -0.210), Vector3(0, 0.088, -0.262), 0.0172, "gunmetal", {"top": 0.0142, "sides": 28})
	barrel(-0.260, -0.856, 0.088, 0.0138, 0.0112, "gunmetal")
	for i in 6:
		at(Vector3(0, 0.088, 0), Vector3(0, 0, 60.0 * i + 30.0), func() -> void:
			box(Vector3(0.0044, 0.0016, 0.400), Vector3(0, 0.0118, -0.560), "void", {"bevel": 0.0005}))
	part("brake", Vector3(0, 0.088, -0.852), func() -> void:
		prism(rounded([Vector2(-0.014, -0.012), Vector2(0.014, -0.012), Vector2(0.017, 0.0), Vector2(0.014, 0.012), Vector2(-0.014, 0.012), Vector2(-0.017, 0.0)], 0.005), 0.050, Vector3(0, 0, -0.027), "dark_steel", {"bevel": 0.002})
		mirror(func() -> void:
			for i in 3:
				box(Vector3(0.0030, 0.013, 0.0075), Vector3(0.0152, -0.0065, -0.013 - i * 0.0135), "void", {"bevel": 0.0}))
		cylinder(Vector3(0, 0, -0.0515), Vector3(0, 0, -0.0525), 0.0055, "void"))
	pistol_grip("polymer", 0.22, -0.084, 0.031, 0.048)
	trigger_group(-0.048, 0.030, "tan")
	# Coronha regulável
	prism(rounded([Vector2(0.055, 0.046), Vector2(0.055, 0.074), Vector2(0.285, 0.078), Vector2(0.285, 0.050), Vector2(0.140, 0.040)], 0.005), 0.032, Vector3.ZERO, "tan", {"axis": "x", "bevel": 0.005})
	prism(rounded([Vector2(0.225, 0.060), Vector2(0.288, 0.060), Vector2(0.288, -0.050), Vector2(0.262, -0.052), Vector2(0.236, 0.010)], 0.006), 0.030, Vector3.ZERO, "tan", {"axis": "x", "bevel": 0.005})
	prism(rounded([Vector2(0.095, 0.090), Vector2(0.105, 0.112), Vector2(0.235, 0.112), Vector2(0.245, 0.090)], 0.006), 0.036, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.008})
	for z: float in [0.125, 0.215]:
		cylinder(Vector3(0, 0.072, z), Vector3(0, 0.094, z), 0.0045, "steel")
	prism(rounded([Vector2(0.288, 0.084), Vector2(0.306, 0.080), Vector2(0.302, 0.015), Vector2(0.306, -0.056), Vector2(0.288, -0.056)], 0.005), 0.036, Vector3.ZERO, "rubber", {"axis": "x", "bevel": 0.005})
	# Bipé dobrado para a frente
	box(Vector3(0.030, 0.012, 0.026), Vector3(0, 0.030, -0.420), "black")
	mirror(func() -> void:
		cylinder(Vector3(0.016, 0.030, -0.425), Vector3(0.018, 0.022, -0.620), 0.0050, "black")
		cylinder(Vector3(0.018, 0.0225, -0.600), Vector3(0.0188, 0.019, -0.675), 0.0036, "dark_steel")
		ball(Vector3(0.016, 0.014, 0.018), Vector3(0.0188, 0.0188, -0.680), "rubber"))
	part("mag", Vector3(0, 0.014, -0.125), func() -> void:
		prism(rounded([Vector2(-0.040, 0.020), Vector2(0.040, 0.020), Vector2(0.040, -0.046), Vector2(-0.042, -0.052)], 0.004), 0.024, Vector3.ZERO, "black", {"axis": "x", "bevel": 0.0025})
		box(Vector3(0.027, 0.008, 0.088), Vector3(0, -0.058, -0.001), "polymer", {"bevel": 0.002, "rot": Vector3(-4, 0, 0)})
		mirror(func() -> void:
			box(Vector3(0.0018, 0.036, 0.008), Vector3(0.0122, -0.040, -0.018), "black")
			box(Vector3(0.0018, 0.036, 0.008), Vector3(0.0122, -0.040, 0.014), "black"))
		cartridge(Vector3(0.002, 0.024, 0.036), 0.0062, 0.050))
