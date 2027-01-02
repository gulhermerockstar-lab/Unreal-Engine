extends GripKit
## Submetralhadora K5: caixa tubular estampada, coronha de hastes e alavanca à esquerda.

const MARKS := {
	"Muzzle": Vector3(0, 0.082, -0.412), "GripL": Vector3(0, 0.046, -0.268), "Eject": Vector3(0.022, 0.086, -0.070),
	"Sight": Vector3(0, 0.1400, 0.150), "Optic": Vector3(0, 0.1182, -0.030), "Tip": Vector3(0, 0.082, -0.372),
	"Under": Vector3(0, 0.050, -0.255), "Light": Vector3(0.027, 0.074, -0.270), "MagHand": Vector3(0, -0.060, -0.130),
	"Charge": Vector3(-0.034, 0.098, -0.245),
}


func build() -> void:
	# Caixa: perfil arredondado visto de frente
	var shell: Array = rounded([Vector2(-0.0185, 0.050), Vector2(0.0185, 0.050), Vector2(0.0195, 0.072), Vector2(0.0165, 0.100), Vector2(0.009, 0.1085), Vector2(-0.009, 0.1085), Vector2(-0.0165, 0.100), Vector2(-0.0195, 0.072)], 0.008)
	prism(shell, 0.285, Vector3(0, 0, -0.072), "gunmetal", {"bevel": 0.002})
	prism(shell, 0.016, Vector3(0, 0, 0.0785), "black", {"bevel": 0.003})
	mirror(func() -> void:
		box(Vector3(0.0024, 0.005, 0.230), Vector3(0.0188, 0.066, -0.070), "gunmetal", {"bevel": 0.0011})
		for i in 4:
			cylinder(Vector3(0.018, 0.058, 0.040 - i * 0.050), Vector3(0.0198, 0.058, 0.040 - i * 0.050), 0.0022, "dark_steel"))
	rail(0.062, -0.150, 0.109)
	# Janela e ferrolho
	box(Vector3(0.0026, 0.017, 0.052), Vector3(0.0183, 0.078, -0.070), "void", {"bevel": 0.0, "rot": Vector3(0, 0, 6)})
	part("bolt", Vector3(0.0183, 0.0862, -0.070), func() -> void:
		box(Vector3(0.0038, 0.0135, 0.049), Vector3(0, -0.0068, 0), "steel", {"bevel": 0.0012, "rot": Vector3(0, 0, 6)}))
	# Poço do carregador e conjunto do gatilho em polímero
	prism(rounded([Vector2(-0.154, 0.056), Vector2(-0.157, 0.012), Vector2(-0.106, 0.012), Vector2(-0.100, 0.030), Vector2(-0.098, 0.056)], 0.004), 0.029, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.003})
	prism(rounded([Vector2(-0.088, 0.056), Vector2(-0.078, 0.032), Vector2(-0.030, 0.026), Vector2(0.030, 0.027), Vector2(0.066, 0.040), Vector2(0.070, 0.056)], 0.005), 0.034, Vector3.ZERO, "polymer", {"axis": "x", "bevel": 0.004})
	pistol_grip("polymer", 0.28, -0.078, 0.030, 0.046)
	trigger_group(-0.050, 0.029, "polymer")
	cylinder(Vector3(-0.017, 0.041, 0.004), Vector3(-0.0205, 0.041, 0.004), 0.0058, "dark_steel")
	box(Vector3(0.003, 0.005, 0.020), Vector3(-0.0212, 0.0385, -0.005), "dark_steel")
	for i in 3:
		box(Vector3(0.0006, 0.0018, 0.005), Vector3(-0.0172, 0.0505 - i * 0.008, -0.022 + i * 0.002), "red" if i == 2 else "white", {"bevel": 0.0})
	for side: float in [-1.0, 1.0]:
		screw(Vector3(side * 0.0171, 0.046, 0.050), side, 0.004)
		screw(Vector3(side * 0.0146, 0.046, -0.146), side, 0.0032)
	box(Vector3(0.010, 0.018, 0.005), Vector3(0, 0.006, -0.099), "dark_steel", {"rot": Vector3(12, 0, 0)})
	# Guarda-mão com ranhuras
	var guard: Array = rounded([Vector2(-0.020, 0.046), Vector2(0.020, 0.046), Vector2(0.0235, 0.060), Vector2(0.0225, 0.088), Vector2(0.012, 0.094), Vector2(-0.012, 0.094), Vector2(-0.0225, 0.088), Vector2(-0.0235, 0.060)], 0.007)
	prism(guard, 0.128, Vector3(0, 0, -0.280), "polymer", {"bevel": 0.005})
	mirror(func() -> void:
		for i in 6:
			box(Vector3(0.0022, 0.0035, 0.088), Vector3(0.0226 - absf(i - 2.0) * 0.0002, 0.054 + i * 0.0055, -0.282), "rubber", {"bevel": 0.0009})
		for i in 3:
			box(Vector3(0.0012, 0.010, 0.012), Vector3(0.0198, 0.0835, -0.250 - i * 0.026), "void", {"bevel": 0.0, "rot": Vector3(0, 0, 22)}))
	# Tubo da alavanca, alavanca e cano
	cylinder(Vector3(0, 0.102, -0.205), Vector3(0, 0.102, -0.345), 0.0105, "gunmetal")
	box(Vector3(0.0030, 0.006, 0.090), Vector3(-0.0098, 0.099, -0.262), "void", {"bevel": 0.0})
	part("charging", Vector3(-0.010, 0.102, -0.300), func() -> void:
		cylinder(Vector3(0, 0, 0), Vector3(-0.018, -0.001, 0), 0.0036, "dark_steel")
		cylinder(Vector3(-0.014, -0.001, 0), Vector3(-0.030, -0.002, 0), 0.0058, "polymer", {"bevel": 0.0015}))
	barrel(-0.340, -0.386, 0.082, 0.0082)
	lathe([Vector2(0.0062, 0.0), Vector2(0.0102, 0.0), Vector2(0.0112, 0.001), Vector2(0.0112, 0.026), Vector2(0.009, 0.029), Vector2(0.0062, 0.029), Vector2(0.0062, 0.0)], Vector3(0, 0.082, -0.408), "dark_steel", {"rot": Vector3(90, 0, 0)})
	# Coronha de hastes
	mirror(func() -> void:
		tube([Vector3(0.0225, 0.090, -0.020), Vector3(0.0225, 0.090, 0.215), Vector3(0.021, 0.086, 0.224)], 0.0042, "black", {"sides": 10}))
	prism(rounded([Vector2(0.216, 0.104), Vector2(0.232, 0.102), Vector2(0.236, 0.020), Vector2(0.230, -0.016), Vector2(0.220, -0.014), Vector2(0.217, 0.070)], 0.004), 0.040, Vector3.ZERO, "rubber", {"axis": "x", "bevel": 0.005})
	# Miras: anel traseiro baixo e massa protegida por anel
	part("irons", Vector3.ZERO, func() -> void:
		box(Vector3(0.020, 0.008, 0.018), Vector3(0, 0.1175, 0.044), "black")
		lathe([Vector2(0.0034, -0.005), Vector2(0.0085, -0.005), Vector2(0.0095, -0.004), Vector2(0.0095, 0.004), Vector2(0.0085, 0.005), Vector2(0.0034, 0.005), Vector2(0.0034, -0.005)], Vector3(0, 0.140, 0.044), "black", {"rot": Vector3(90, 0, 0)})
		box(Vector3(0.008, 0.010, 0.009), Vector3(0, 0.123, 0.044), "black")
		box(Vector3(0.014, 0.018, 0.014), Vector3(0, 0.108, -0.325), "black", {"taper": 0.7})
		box(Vector3(0.0018, 0.014, 0.004), Vector3(0, 0.1258, -0.325), "black", {"bevel": 0.0003})
		lathe([Vector2(0.0115, -0.005), Vector2(0.0140, -0.005), Vector2(0.0148, -0.0042), Vector2(0.0148, 0.0042), Vector2(0.0140, 0.005), Vector2(0.0115, 0.005), Vector2(0.0115, -0.005)], Vector3(0, 0.138, -0.325), "black", {"rot": Vector3(90, 0, 0), "sides": 32}))
	part("mag", Vector3(0, 0.020, -0.130), func() -> void:
		curved_mag(0.165, 0.040, 0.0215, 0.020, "dark_steel", 14))
