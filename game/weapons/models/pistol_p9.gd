extends GripKit
## Pistola P9: ferrolho de aço, armação de polímero e trilho curto.

const MARKS := {
	"Muzzle": Vector3(0, 0.0605, -0.150), "GripL": Vector3(-0.022, -0.010, -0.012), "Eject": Vector3(0.012, 0.070, -0.042),
	"Sight": Vector3(0, 0.0822, 0.390), "Optic": Vector3(0, 0.0755, 0.012), "Tip": Vector3(0, 0.0605, -0.150),
	"Under": Vector3(0, 0.030, -0.100), "Light": Vector3(0, 0.0290, -0.105), "MagHand": Vector3(0, -0.095, 0.020),
	"Charge": Vector3(0, 0.068, 0.025),
}


func build() -> void:
	part("slide", Vector3(0, 0.060, 0), func() -> void:
		var shape: Array = [Vector2(-0.0132, -0.0135), Vector2(0.0132, -0.0135), Vector2(0.0132, 0.0075), Vector2(0.0092, 0.0155), Vector2(-0.0092, 0.0155), Vector2(-0.0132, 0.0075)]
		prism(shape, 0.184, Vector3(0, 0, -0.053), "gunmetal", {"bevel": 0.0016})
		mirror(func() -> void:
			for i in 7:
				box(Vector3(0.0012, 0.0185, 0.0023), Vector3(0.0131, -0.0115, 0.0300 - i * 0.0046), "gunmetal", {"bevel": 0.0005, "rot": Vector3(9, 0, 0)})
			for i in 4:
				box(Vector3(0.0012, 0.0185, 0.0023), Vector3(0.0131, -0.0115, -0.1140 - i * 0.0046), "gunmetal", {"bevel": 0.0005, "rot": Vector3(9, 0, 0)})
			box(Vector3(0.0008, 0.0030, 0.066), Vector3(0.0131, -0.0125, -0.068), "void", {"bevel": 0.0}))
		# Janela de ejeção com a câmara do cano à vista
		box(Vector3(0.0150, 0.0090, 0.031), Vector3(0.0060, 0.0072, -0.044), "steel", {"bevel": 0.0018})
		box(Vector3(0.0022, 0.0050, 0.016), Vector3(0.0125, 0.0015, -0.017), "dark_steel", {"bevel": 0.0005})
		# Miras com pontos brancos
		box(Vector3(0.0200, 0.0038, 0.0085), Vector3(0, 0.0153, 0.030), "black", {"bevel": 0.0006})
		mirror(func() -> void:
			box(Vector3(0.0078, 0.0038, 0.0085), Vector3(0.0059, 0.0185, 0.030), "black", {"bevel": 0.0005})
			cylinder(Vector3(0.0056, 0.0201, 0.0342), Vector3(0.0056, 0.0201, 0.0345), 0.0011, "white", {"sides": 12, "bevel": 0.0}))
		box(Vector3(0.0034, 0.0070, 0.0065), Vector3(0, 0.0152, -0.136), "black", {"bevel": 0.0004})
		cylinder(Vector3(0, 0.0200, -0.1328), Vector3(0, 0.0200, -0.1325), 0.0011, "white", {"sides": 12, "bevel": 0.0})
		cylinder(Vector3(0, 0.0005, 0.0385), Vector3(0, 0.0005, 0.0392), 0.0042, "void"))
	barrel(-0.060, -0.1480, 0.0605, 0.0075, 0.0, "steel")
	cylinder(Vector3(0, 0.0500, -0.140), Vector3(0, 0.0500, -0.1462), 0.0042, "dark_steel")
	# Armação
	prism(rounded([Vector2(-0.142, 0.0465), Vector2(-0.142, 0.0345), Vector2(-0.136, 0.0300), Vector2(-0.076, 0.0290), Vector2(-0.060, 0.0270), Vector2(-0.018, 0.0250), Vector2(0.026, 0.0240), Vector2(0.040, 0.0330), Vector2(0.045, 0.0420), Vector2(0.040, 0.0465)], 0.003), 0.0262, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.0022})
	prism(rounded([Vector2(0.022, 0.022), Vector2(0.030, 0.040), Vector2(0.050, 0.0405), Vector2(0.052, 0.0365), Vector2(0.036, 0.022)], 0.003), 0.020, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.003})
	for i in 3:
		box(Vector3(0.0235, 0.0042, 0.0062), Vector3(0, 0.0265, -0.127 + i * 0.0125), "polymer", {"bevel": 0.0008})
	pistol_grip("polymer", 0.27, -0.072, 0.030, 0.048)
	trigger_group(-0.046, 0.0275, "polymer")
	box(Vector3(0.0030, 0.0058, 0.026), Vector3(-0.0142, 0.0385, -0.010), "dark_steel", {"bevel": 0.001})
	box(Vector3(0.0028, 0.0048, 0.011), Vector3(-0.0142, 0.0385, -0.060), "dark_steel", {"bevel": 0.001})
	cylinder(Vector3(-0.0135, 0.0120, -0.0245), Vector3(-0.0170, 0.0120, -0.0245), 0.0040, "dark_steel")
	for side: float in [-1.0, 1.0]:
		screw(Vector3(side * 0.0131, 0.0385, -0.033), side, 0.0020)
	part("mag", Vector3(0, -0.020, 0.0), func() -> void:
		prism([Vector2(-0.0285, 0.054), Vector2(0.0015, 0.054), Vector2(0.0345, -0.052), Vector2(0.0045, -0.052)], 0.0215, Vector3.ZERO, "dark_steel", {"axis": "x", "bevel": 0.0025})
		prism(rounded([Vector2(-0.004, -0.052), Vector2(0.040, -0.052), Vector2(0.042, -0.0615), Vector2(-0.006, -0.0635)], 0.003), 0.029, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.003})
		cartridge(Vector3(0, 0.0545, -0.001), 0.0048, 0.019))
