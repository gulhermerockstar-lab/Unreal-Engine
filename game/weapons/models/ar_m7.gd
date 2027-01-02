extends GripKit
## Carabina M7: caixa de alumínio, guarda-mão vazado com trilho contínuo e carregador curvo.

const MARKS := {
	"Muzzle": Vector3(0, 0.085, -0.588), "GripL": Vector3(0, 0.051, -0.300), "Eject": Vector3(0.02, 0.088, -0.065),
	"Sight": Vector3(0, 0.1558, 0.128), "Optic": Vector3(0, 0.1172, -0.030), "Tip": Vector3(0, 0.085, -0.535),
	"Under": Vector3(0, 0.056, -0.270), "Light": Vector3(0.024, 0.085, -0.385), "MagHand": Vector3(0, -0.070, -0.115),
	"Charge": Vector3(-0.022, 0.104, 0.062),
}


func build() -> void:
	# Caixa superior
	prism([Vector2(-0.150, 0.060), Vector2(0.050, 0.060), Vector2(0.062, 0.068), Vector2(0.062, 0.100), Vector2(0.056, 0.1085), Vector2(-0.150, 0.1085)], 0.031, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.004})
	box(Vector3(0.036, 0.030, 0.014), Vector3(0, 0.070, -0.146), "gunmetal", {"bevel": 0.003})
	rail(0.056, -0.438, 0.108)
	# Janela de ejeção, ferrolho e tampa aberta
	box(Vector3(0.002, 0.0165, 0.056), Vector3(0.0153, 0.079, -0.066), "gunmetal", {"bevel": 0.0005})
	box(Vector3(0.002, 0.0135, 0.052), Vector3(0.0157, 0.0805, -0.066), "void", {"bevel": 0.0})
	part("bolt", Vector3(0.0152, 0.0872, -0.066), func() -> void:
		box(Vector3(0.004, 0.0120, 0.050), Vector3(0, -0.006, 0), "steel", {"bevel": 0.0012})
		cylinder(Vector3(0.0012, 0, 0.004), Vector3(0.0028, 0, 0.004), 0.0025, "dark_steel"))
	box(Vector3(0.0022, 0.017, 0.054), Vector3(0.0205, 0.062, -0.066), "gunmetal", {"bevel": 0.0006, "rot": Vector3(0, 0, -28)})
	cylinder(Vector3(0.017, 0.0785, -0.095), Vector3(0.017, 0.0785, -0.037), 0.0019, "dark_steel")
	prism([Vector2(-0.034, 0.072), Vector2(-0.018, 0.072), Vector2(-0.022, 0.098), Vector2(-0.032, 0.098)], 0.008, Vector3(0.0165, 0, 0), "gunmetal", {"axis": "x", "bevel": 0.002})
	cylinder(Vector3(0.014, 0.083, 0.022), Vector3(0.027, 0.083, 0.040), 0.0068, "gunmetal")
	cylinder(Vector3(0.0265, 0.083, 0.0393), Vector3(0.0305, 0.083, 0.0448), 0.0055, "dark_steel")
	# Caixa inferior com poço do carregador
	prism([Vector2(-0.139, 0.060), Vector2(-0.141, 0.016), Vector2(-0.136, 0.006), Vector2(-0.070, 0.006), Vector2(-0.066, 0.026), Vector2(-0.030, 0.029), Vector2(0.022, 0.029), Vector2(0.052, 0.050), Vector2(0.060, 0.062)], 0.0262, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.003})
	prism([Vector2(-0.1425, 0.012), Vector2(-0.139, 0.001), Vector2(-0.067, 0.001), Vector2(-0.065, 0.014)], 0.0325, Vector3.ZERO, "gunmetal", {"axis": "x", "bevel": 0.003})
	mirror(func() -> void:
		box(Vector3(0.002, 0.026, 0.050), Vector3(0.0133, 0.022, -0.103), "gunmetal", {"bevel": 0.0009}))
	for side: float in [-1.0, 1.0]:
		screw(Vector3(side * 0.0131, 0.053, -0.128), side, 0.0042)
		screw(Vector3(side * 0.0131, 0.053, 0.044), side, 0.0042)
		screw(Vector3(side * 0.0131, 0.041, -0.043), side, 0.0024)
		screw(Vector3(side * 0.0131, 0.043, -0.020), side, 0.0024)
	# Seletor, retém do ferrolho e do carregador
	cylinder(Vector3(-0.0131, 0.044, 0.004), Vector3(-0.0165, 0.044, 0.004), 0.0058, "dark_steel")
	box(Vector3(0.0030, 0.0052, 0.021), Vector3(-0.0172, 0.0415, -0.005), "dark_steel", {"bevel": 0.0012})
	box(Vector3(0.0006, 0.0020, 0.006), Vector3(-0.0132, 0.052, -0.006), "red", {"bevel": 0.0})
	box(Vector3(0.0006, 0.0020, 0.006), Vector3(-0.0132, 0.034, 0.010), "white", {"bevel": 0.0})
	box(Vector3(0.0036, 0.020, 0.011), Vector3(-0.0150, 0.036, -0.066), "dark_steel", {"bevel": 0.0012})
	box(Vector3(0.0028, 0.009, 0.014), Vector3(-0.0160, 0.049, -0.064), "dark_steel", {"bevel": 0.001})
	cylinder(Vector3(0.0131, 0.041, -0.063), Vector3(0.0165, 0.041, -0.063), 0.0048, "dark_steel")
	trigger_group(-0.044, 0.029, "gunmetal")
	pistol_grip("polymer")
	# Alavanca de manejo
	part("charging", Vector3(0, 0.1035, 0.060), func() -> void:
		box(Vector3(0.012, 0.0065, 0.030), Vector3(0, -0.003, -0.010), "dark_steel")
		prism([Vector2(-0.030, -0.002), Vector2(-0.030, 0.006), Vector2(-0.014, 0.011), Vector2(0.014, 0.011), Vector2(0.030, 0.006), Vector2(0.030, -0.002), Vector2(0.014, 0.002), Vector2(-0.014, 0.002)], 0.0075, Vector3(0, -0.0035, 0), "dark_steel", {"axis": "y", "bevel": 0.0014}))
	# Guarda-mão: núcleo escuro, oito longarinas e pontes entre as janelas
	cylinder(Vector3(0, 0.085, -0.150), Vector3(0, 0.085, -0.436), 0.0145, "void", {"bevel": 0.0})
	cylinder(Vector3(0, 0.085, -0.150), Vector3(0, 0.085, -0.166), 0.0228, "gunmetal", {"sides": 24, "bevel": 0.0015})
	lathe([Vector2(0.0165, 0.0), Vector2(0.0208, 0.0), Vector2(0.0222, 0.0014), Vector2(0.0222, 0.008), Vector2(0.0165, 0.008), Vector2(0.0165, 0.0)], Vector3(0, 0.085, -0.440), "gunmetal", {"rot": Vector3(90, 0, 0)})
	for i in 8:
		var a: float = 45.0 * i
		at(Vector3(0, 0.085, 0), Vector3(0, 0, a + 22.5), func() -> void:
			box(Vector3(0.0082, 0.0045, 0.275), Vector3(0, 0.0172, -0.298), "gunmetal", {"bevel": 0.0013}))
	for i in 8:
		if i == 0:
			continue
		at(Vector3(0, 0.085, 0), Vector3(0, 0, 45.0 * i), func() -> void:
			for k in 7:
				box(Vector3(0.0125, 0.0036, 0.0105), Vector3(0, 0.0172, -0.172 - k * 0.0425), "gunmetal", {"bevel": 0.0009}))
	# Cano, bloco de gases e quebra-chamas
	barrel(-0.150, -0.5385, 0.085, 0.0088)
	cylinder(Vector3(0, 0.085, -0.444), Vector3(0, 0.085, -0.462), 0.0125, "black")
	lathe([Vector2(0.0058, 0.0), Vector2(0.0098, 0.0), Vector2(0.0108, 0.001), Vector2(0.0108, 0.033), Vector2(0.0098, 0.036), Vector2(0.0098, 0.045), Vector2(0.0058, 0.045), Vector2(0.0058, 0.0)], Vector3(0, 0.085, -0.584), "dark_steel", {"rot": Vector3(90, 0, 0)})
	cylinder(Vector3(0, 0.085, -0.555), Vector3(0, 0.085, -0.558), 0.0059, "void")
	for i in 5:
		at(Vector3(0, 0.085, -0.566), Vector3(0, 0, 72.0 * i), func() -> void:
			box(Vector3(0.0030, 0.0008, 0.021), Vector3(0, 0.0103, 0), "void", {"bevel": 0.0}))
	# Coronha
	cylinder(Vector3(0, 0.085, 0.060), Vector3(0, 0.085, 0.072), 0.0185, "black")
	cylinder(Vector3(0, 0.085, 0.070), Vector3(0, 0.085, 0.240), 0.0146, "black")
	open_stock(0.125, 0.266, 0.085, "polymer")
	iron_sights(0.034, -0.405, 0.1172, 0.0386)
	part("mag", Vector3(0, 0.020, -0.103), func() -> void:
		curved_mag(0.150, 0.060, 0.0225, 0.030, "polymer"))
