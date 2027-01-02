extends GripKit
## Escopeta SG-12 de bombear: tubo sob o cano, telha corrediça e cartuchos no estojo lateral.

const MARKS := {
	"Muzzle": Vector3(0, 0.090, -0.690), "GripL": Vector3(0, 0.034, -0.420), "Eject": Vector3(0.022, 0.082, -0.075),
	"Sight": Vector3(0, 0.1365, 0.150), "Optic": Vector3(0, 0.1182, -0.040), "Tip": Vector3(0, 0.090, -0.690),
	"Under": Vector3(0, 0.034, -0.400), "Light": Vector3(0.026, 0.060, -0.560), "MagHand": Vector3(0, 0.020, -0.130),
	"Charge": Vector3(0, 0.034, -0.420),
}


func build() -> void:
	prism(rounded([Vector2(-0.185, 0.046), Vector2(-0.030, 0.040), Vector2(0.030, 0.042), Vector2(0.058, 0.058), Vector2(0.060, 0.096), Vector2(0.046, 0.109), Vector2(-0.180, 0.109), Vector2(-0.188, 0.104)], 0.004), 0.034, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.006})
	rail(0.040, -0.172, 0.109)
	box(Vector3(0.0024, 0.021, 0.074), Vector3(0.0162, 0.073, -0.075), "void", {"bevel": 0.0})
	part("bolt", Vector3(0.0165, 0.0835, -0.075), func() -> void:
		box(Vector3(0.0032, 0.0178, 0.070), Vector3(0, -0.0089, 0), "steel", {"bevel": 0.0014})
		box(Vector3(0.0036, 0.005, 0.020), Vector3(0.0004, 0.002, -0.018), "dark_steel"))
	box(Vector3(0.022, 0.002, 0.082), Vector3(0, 0.0415, -0.130), "void", {"bevel": 0.0})
	box(Vector3(0.019, 0.0026, 0.060), Vector3(0, 0.0405, -0.122), "dark_steel", {"bevel": 0.001})
	for side: float in [-1.0, 1.0]:
		screw(Vector3(side * 0.0171, 0.052, -0.020), side, 0.0036)
		screw(Vector3(side * 0.0171, 0.052, 0.030), side, 0.0036)
		screw(Vector3(side * 0.0171, 0.098, 0.022), side, 0.0026)
	prism(rounded([Vector2(-0.090, 0.046), Vector2(-0.078, 0.030), Vector2(0.024, 0.027), Vector2(0.046, 0.044), Vector2(0.046, 0.052), Vector2(-0.090, 0.052)], 0.004), 0.028, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.004})
	pistol_grip("polymer")
	trigger_group(-0.048, 0.031, "polymer")
	cylinder(Vector3(-0.019, 0.037, -0.018), Vector3(0.019, 0.037, -0.018), 0.0042, "red")
	# Estojo lateral com cinco cartuchos
	box(Vector3(0.0045, 0.030, 0.118), Vector3(-0.0195, 0.064, -0.075), "polymer", {"bevel": 0.0015})
	for i in 5:
		shell(Vector3(-0.0325, 0.050, -0.122 + i * 0.0235))
	# Cano e depósito
	cylinder(Vector3(0, 0.090, -0.180), Vector3(0, 0.090, -0.215), 0.0165, "gunmetal")
	cylinder(Vector3(0, 0.090, -0.200), Vector3(0, 0.090, -0.680), 0.0125, "gunmetal", {"top": 0.0118, "sides": 28})
	lathe([Vector2(0.0093, 0.0), Vector2(0.0112, 0.0), Vector2(0.0120, 0.0008), Vector2(0.0120, 0.016), Vector2(0.0093, 0.016), Vector2(0.0093, 0.0)], Vector3(0, 0.090, -0.690), "gunmetal", {"rot": Vector3(90, 0, 0)})
	cylinder(Vector3(0, 0.090, -0.679), Vector3(0, 0.090, -0.6805), 0.0094, "void")
	cylinder(Vector3(0, 0.060, -0.180), Vector3(0, 0.060, -0.610), 0.0125, "gunmetal", {"sides": 28})
	lathe([Vector2(0, 0), Vector2(0.0105, 0), Vector2(0.0135, 0.003), Vector2(0.0142, 0.006), Vector2(0.0142, 0.030), Vector2(0.0125, 0.032), Vector2(0, 0.032)], Vector3(0, 0.060, -0.636), "dark_steel", {"rot": Vector3(90, 0, 0)})
	for i in 10:
		at(Vector3(0, 0.060, -0.618), Vector3(0, 0, 36.0 * i), func() -> void:
			box(Vector3(0.0026, 0.0012, 0.018), Vector3(0, 0.0138, 0), "dark_steel", {"bevel": 0.0005}))
	prism(rounded([Vector2(-0.015, 0.046), Vector2(0.015, 0.046), Vector2(0.0155, 0.060), Vector2(0.0145, 0.104), Vector2(-0.0145, 0.104), Vector2(-0.0155, 0.060)], 0.008), 0.014, Vector3(0, 0, -0.575), "black", {"bevel": 0.002})
	part("pump", Vector3(0, 0.060, -0.420), func() -> void:
		var body: Array = rounded([Vector2(-0.018, -0.022), Vector2(0.018, -0.022), Vector2(0.024, -0.008), Vector2(0.023, 0.012), Vector2(0.0165, 0.018), Vector2(-0.0165, 0.018), Vector2(-0.023, 0.012), Vector2(-0.024, -0.008)], 0.007)
		prism(body, 0.150, Vector3.ZERO, "polymer", {"bevel": 0.005})
		for i in 9:
			mirror(func() -> void:
				box(Vector3(0.0028, 0.020, 0.0065), Vector3(0.0228, -0.0095, -0.058 + i * 0.0145), "rubber", {"bevel": 0.0012}))
			box(Vector3(0.026, 0.0026, 0.0065), Vector3(0, -0.0232, -0.058 + i * 0.0145), "rubber", {"bevel": 0.0012})
		mirror(func() -> void:
			box(Vector3(0.0025, 0.008, 0.190), Vector3(0.0125, -0.002, 0.155), "dark_steel", {"bevel": 0.0006})))
	cylinder(Vector3(0, 0.085, 0.058), Vector3(0, 0.085, 0.130), 0.0150, "black")
	open_stock(0.100, 0.262, 0.082, "polymer")
	part("irons", Vector3.ZERO, func() -> void:
		box(Vector3(0.022, 0.008, 0.022), Vector3(0, 0.1180, 0.020), "black")
		lathe([Vector2(0.0042, -0.0016), Vector2(0.0088, -0.0016), Vector2(0.0095, -0.0009), Vector2(0.0095, 0.0009), Vector2(0.0088, 0.0016), Vector2(0.0042, 0.0016), Vector2(0.0042, -0.0016)], Vector3(0, 0.1365, 0.020), "black", {"rot": Vector3(90, 0, 0)})
		mirror(func() -> void:
			box(Vector3(0.0026, 0.022, 0.008), Vector3(0.0112, 0.1240, 0.020), "black"))
		prism([Vector2(-0.668, 0.100), Vector2(-0.628, 0.100), Vector2(-0.650, 0.1362), Vector2(-0.656, 0.1362)], 0.0032, Vector3.ZERO, "black", {"axis": "x", "bevel": 0.0004})
		cylinder(Vector3(0, 0.1348, -0.6525), Vector3(0, 0.1348, -0.6495), 0.0013, "red", {"sides": 10, "bevel": 0.0}))


func shell(base: Vector3) -> void:
	lathe([Vector2(0, 0), Vector2(0.0110, 0), Vector2(0.0110, 0.0018), Vector2(0.0100, 0.0026), Vector2(0.0100, 0.014), Vector2(0, 0.014)], base, "brass", {"sides": 18})
	lathe([Vector2(0, 0), Vector2(0.0099, 0), Vector2(0.0099, 0.043), Vector2(0.0085, 0.046), Vector2(0, 0.045)], base + Vector3(0, 0.0138, 0), "red", {"sides": 18})
