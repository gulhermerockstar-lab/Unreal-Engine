extends SiteKit
## Planta do Complexo Industrial. X para leste, Z para sul, em metros.
## Galpão x -30..30, z -25..15 | escritórios a oeste | pátio a leste | trilhos ao sul | galeria embaixo.

const HALL := Rect2(-30, -25, 60, 40)
const EAVE := 10.0
const RIDGE := 13.2
const UP := 3.6          # piso de cima dos escritórios e passarelas
const DEEP := -4.5       # piso da galeria


func build() -> void:
	chunk = 24.0
	floors()
	hall()
	hall_inside()
	offices()
	gallery()
	yard()
	rails()
	west_side()
	north_side()
	perimeter()
	horizon()
	people()


func floors() -> void:
	ground([
		[-80, -68, 80, 68, "asphalt_wet", "concrete"], [-80, -68, 80, -52, "grass", "grass"], [-80, 52, 80, 68, "grass", "grass"],
		[-80, -52, -62, -20, "dirt", "dirt"], [-62, -52, -20, -40, "dirt", "dirt"], [36, 26, 80, 52, "concrete_floor", "concrete"],
		[-80, 26, 36, 40, "gravel", "gravel"], [-30, -25, 30, 15, "concrete_floor", "concrete"], [-46, -25, -30, -7, "tiles", "concrete"],
		[20, -52, 50, -32, "gravel", "gravel"],
	], [[-8, 5, 2, 8], [51, 17, 61, 20]])


# --- Galpão ------------------------------------------------------------------

func hall() -> void:
	var brick := "brick"
	# Base de tijolo até 3,6 m; daí para cima chapa ondulada com faixa de janelas.
	wall(Vector2(-30, -25), Vector2(30, -25), 0, UP, 0.35, brick, [[14, 1.3, 0, 2.3], [40, 1.3, 0, 2.3]])
	wall(Vector2(-30, 15), Vector2(30, 15), 0, UP, 0.35, brick, [[16, 3.4, 0, UP], [34, 1.3, 0, 2.3], [49, 5.0, 0, UP]])
	wall(Vector2(-30, -25), Vector2(-30, 15), 0, UP, 0.35, brick, [[14.5, 1.3, 0, 2.3], [33, 5.0, 0, UP]])
	wall(Vector2(30, -25), Vector2(30, 15), 0, UP, 0.35, brick, [[8, 1.3, 0, 2.3], [21, 5.4, 0, UP]])
	for side: float in [-25.0, 15.0]:
		var out := -1.0 if side < 0 else 1.0
		for x in range(-30, 30, 6):
			at(Vector3(x + 3, UP, side), Vector3(0, 0 if out > 0 else 180, 0), func() -> void:
				_clad(6.0, EAVE - UP))
	for side: float in [-30.0, 30.0]:
		var out := signf(side)
		for z in range(-25, 15, 5):
			# Passagem de cima para os escritórios.
			var door_here := side < 0 and z == -15
			at(Vector3(side, UP, z + 2.5), Vector3(0, 90 * out, 0), func() -> void:
				_clad(5.0, EAVE - UP, door_here))
		# Empena
		at(Vector3(side, EAVE, -5), Vector3(0, 90, 0), func() -> void:
			prism([Vector2(-20, 0), Vector2(20, 0), Vector2(0, RIDGE - EAVE)], 0.08, Vector3.ZERO, "corrugated", {"bevel": 0.0})
			col_box(Vector3(30, 1.5, 0.1), Vector3.ZERO, "metal"))
	# Pórticos
	for i in 11:
		var x := -30.0 + i * 6.0
		for z: float in [-24.55, 14.55]:
			beam(Vector3(x, 0, z), Vector3(x, EAVE, z), 0.36, "metal_painted:8f9a8c", true)
			box(Vector3(0.6, 0.35, 0.6), Vector3(x, 0, z), "concrete")
		_truss(x)
	for z: float in [-24.5, -15, -5, 5, 14.5]:
		var y := lerpf(RIDGE, EAVE, absf(z + 5) / 20.0) - 0.1
		beam(Vector3(-30, y, z), Vector3(30, y, z), 0.16, "metal_rust")
	# Telhado em folhas; as claraboias quebradas deixam a chuva entrar.
	var gone := [[2, 0, 1], [6, 1, 1], [7, 0, 2], [3, 1, 2]]
	for slope in 2:
		var s := -1.0 if slope == 0 else 1.0
		for i in 10:
			for k in 4:
				if [i, slope, k] in gone:
					continue
				var z0 := -5.0 + s * k * 5.0
				var z1 := z0 + s * 5.15
				var y0 := RIDGE - (RIDGE - EAVE) * k / 4.0
				var y1 := RIDGE - (RIDGE - EAVE) * (k + 1) / 4.0
				var x := -30.0 + i * 6.0
				var light := k == 1 and i % 2 == 1
				if light:
					box(Vector3(5.9, 0.03, 5.9), Vector3(x + 3, (y0 + y1) * 0.5 + 0.1, (z0 + z1) * 0.5), "glass", {"rot": Vector3(s * 9.1, 0, 0), "bevel": 0.0})
				else:
					corrugated(Vector3(x if s > 0 else x + 6.0, y0 + 0.12, z0), Vector3(6.0 * s, 0, 0), Vector3(0, y1 - y0, z1 - z0), "corrugated", 0.3, 0.045)
				at(Vector3(x + 3, (y0 + y1) * 0.5 + 0.1, (z0 + z1) * 0.5), Vector3(s * 9.1, 0, 0), func() -> void:
					col_box(Vector3(6, 0.08, 5.2), Vector3.ZERO, "metal")
					if not light:
						occ_box(Vector3(6, 0.1, 5.0), Vector3.ZERO))
	# Batentes, portas e portões
	for d: Array in [[Vector3(-16, 0, -25), 0], [Vector3(10, 0, -25), 0], [Vector3(4, 0, 15), 0], [Vector3(-30, 0, -10.5), 90], [Vector3(30, 0, -17), 90]]:
		frame(1.3, 2.3, d[0], d[1], "metal_painted:5f6b66")
		at(d[0], Vector3(0, d[1], 0), func() -> void:
			thing("door", Vector3(-0.64, 0, 0), 0, {"width": 1.27, "height": 2.27, "look": "metal_painted#6d7a70"}))
	for d: Array in [[Vector3(-14, 0, 15), 0, 3.4], [Vector3(19, 0, 15), 0, 5.0], [Vector3(-30, 0, 8), 90, 5.0], [Vector3(30, 0, -4), 90, 5.4]]:
		frame(d[2], UP, d[0], d[1], "metal_painted:b08a30", 0.42, 0.14)
	# Portões de enrolar: um parado a meia altura, outro com botão.
	at(Vector3(19, 0, 15), Vector3.ZERO, func() -> void:
		thing("shutter", Vector3(0, 0, 0), 0, {"width": 5.0, "height": UP, "open": 0.72}))
	at(Vector3(30, 0, -4), Vector3(0, 90, 0), func() -> void:
		thing("shutter", Vector3(0, 0, 0), 0, {"width": 5.4, "height": UP, "open": 1.0}))
	# Calhas e descidas
	for z: float in [-25.45, 15.45]:
		tube([Vector3(-30, EAVE - 0.05, z), Vector3(30, EAVE - 0.05, z)], 0.1, "metal_rust", {"sides": 8})
		for x: float in [-27, -9, 9, 27]:
			pipe([Vector3(x, EAVE, z), Vector3(x, 0.1, z)], 0.06, "metal_rust", 2.5)


## Painel de fechamento: chapa embaixo e em cima, janela no meio.
func _clad(width: float, height: float, opening := false) -> void:
	var w0 := 1.6
	var w1 := 3.9
	if opening:
		corrugated(Vector3(-width * 0.5, 2.4, 0.1), Vector3(width, 0, 0), Vector3(0, height - 2.4, 0), "corrugated")
		for s: float in [-1.0, 1.0]:
			solid(Vector3(width * 0.5 - 0.65, 2.4, 0.1), Vector3(s * (width * 0.25 + 0.325), 0, 0.05), "corrugated", {"bevel": 0.0})
		col_box(Vector3(width, height - 2.4, 0.12), Vector3(0, 2.4, 0.08), "metal")
		return
	corrugated(Vector3(-width * 0.5, 0, 0.1), Vector3(width, 0, 0), Vector3(0, w0, 0), "corrugated")
	corrugated(Vector3(-width * 0.5, w1, 0.1), Vector3(width, 0, 0), Vector3(0, height - w1, 0), "corrugated")
	window(width - 0.3, w1 - w0, Vector3(0, w0, 0.05), 0, 4, 2, 0.45)
	col_box(Vector3(width, w0, 0.12), Vector3(0, 0, 0.08), "metal")
	col_box(Vector3(width, height - w1, 0.12), Vector3(0, w1, 0.08), "metal")


func _truss(x: float) -> void:
	var c := "metal_painted:8f9a8c"
	beam(Vector3(x, EAVE - 0.5, -25), Vector3(x, EAVE - 0.5, 15), 0.2, c)
	for s: float in [-1.0, 1.0]:
		beam(Vector3(x, EAVE, -5 + s * 20), Vector3(x, RIDGE, -5), 0.2, c)
		var steps := 5
		for i in range(1, steps + 1):
			var z := -5.0 + s * 20.0 * (1.0 - float(i) / steps)
			var top := lerpf(EAVE, RIDGE, float(i) / steps)
			var before := -5.0 + s * 20.0 * (1.0 - float(i - 1) / steps)
			tube([Vector3(x, EAVE - 0.5, z), Vector3(x, top, z)], 0.045, c, {"sides": 6})
			tube([Vector3(x, EAVE - 0.5, before), Vector3(x, top, z)], 0.04, c, {"sides": 6})


func hall_inside() -> void:
	# Passarela em U na altura do piso de cima, com ponte no meio.
	catwalk(Vector3(-29.7, UP, -12.5), Vector3(-29.7, UP, -22.6), 2.0, "r")
	# Os guarda-corpos param nos cruzamentos, senão fecham a passagem.
	catwalk(Vector3(-30, UP, -23.4), Vector3(28, UP, -23.4), 2.2, "", 6.0)
	railing(Vector3(-28.6, UP, -22.35), Vector3(3.1, UP, -22.35))
	railing(Vector3(4.9, UP, -22.35), Vector3(27.6, UP, -22.35))
	catwalk(Vector3(28.6, UP, -24.4), Vector3(28.6, UP, 6), 2.0, "", 6.0)
	railing(Vector3(27.65, UP, -22.35), Vector3(27.65, UP, 6))
	catwalk(Vector3(4, UP, -22.4), Vector3(4, UP, 12), 1.8, "r", 8.0)
	railing(Vector3(4.85, UP, -22.35), Vector3(4.85, UP, 10.3))
	railing(Vector3(27.7, UP, 6), Vector3(29.6, UP, 6))
	stairs(Vector3(-28.9, 0, -6.2), 90, 5.6, UP, 1.5, "metal_floor")
	catwalk(Vector3(-29.0, UP, -11.6), Vector3(-29.0, UP, -12.8), 1.8, "", 0.0)
	stairs(Vector3(10.6, 0, 11.2), 180, 5.7, UP, 1.5, "metal_floor")
	railing(Vector3(3.2, UP, 12), Vector3(4.9, UP, 12))
	# Ponte rolante
	for z: float in [-20.6, 12.6]:
		beam(Vector3(-29.5, 8.3, z), Vector3(29.5, 8.3, z), 0.4, "metal_painted:b08a30")
		for i in 11:
			beam(Vector3(-30 + i * 6, 8.05, z), Vector3(-30 + i * 6, 8.05, -24.5 if z < 0 else 14.5), 0.22, "metal_painted:8f9a8c")
	for x: float in [-13.0, -11.6]:
		beam(Vector3(x, 8.8, -20.6), Vector3(x, 8.8, 12.6), 0.55, "metal_painted:b08a30")
	box(Vector3(2.4, 0.7, 1.5), Vector3(-12.3, 8.95, -3), "metal_painted:b08a30")
	cylinder(Vector3(-12.9, 9.9, -3), Vector3(-11.7, 9.9, -3), 0.35, "metal_rust", {"sides": 18, "bevel": 0.03})
	for dx: float in [-0.1, 0.1]:
		tube([Vector3(-12.3 + dx, 8.9, -3), Vector3(-12.3 + dx, 5.1, -3)], 0.015, "metal_bare", {"sides": 5})
	box(Vector3(0.36, 0.5, 0.25), Vector3(-12.3, 4.6, -3), "metal_painted:b08a30", {"bevel": 0.04})
	tube([Vector3(-12.3, 4.6, -3), Vector3(-12.3, 4.35, -3), Vector3(-12.15, 4.2, -3), Vector3(-12.3, 4.05, -3), Vector3(-12.47, 4.2, -3)], 0.045, "metal_bare", {"sides": 8})
	# Três fornos de cuba ao norte
	for i in 3:
		at(Vector3(-20.0 + i * 9.5, 0, -17.2), Vector3.ZERO, func() -> void:
			lathe([Vector2(2.3, 0), Vector2(2.3, 0.4), Vector2(2.0, 0.5), Vector2(2.0, 2.9), Vector2(2.15, 2.95), Vector2(2.15, 3.15), Vector2(1.7, 3.5), Vector2(0.8, 4.3), Vector2(0.75, 4.4)], Vector3.ZERO, "metal_rust", {"sides": 32})
			for y: float in [1.1, 2.0]:
				lathe([Vector2(2.0, y), Vector2(2.1, y + 0.03), Vector2(2.1, y + 0.17), Vector2(2.0, y + 0.2), Vector2(2.0, y)], Vector3.ZERO, "metal_painted:5a5e5c", {"sides": 32})
			box(Vector3(1.2, 1.1, 0.5), Vector3(0, 0.6, 1.95), "metal_painted:5a5e5c", {"bevel": 0.03})
			box(Vector3(0.8, 0.6, 0.1), Vector3(0, 0.85, 2.2), "ember" if i == 1 else "metal_rust", {"bevel": 0.02})
			cylinder(Vector3(0, 4.3, 0), Vector3(0, 11.9, 0), 0.55, "metal_rust", {"sides": 20})
			pipe([Vector3(-1.9, 2.4, 0.8), Vector3(-3.0, 2.4, 0.8), Vector3(-3.0, 0.3, 0.8)], 0.14, "metal_painted:7d5a30")
			col_cylinder(2.1, 3.2, Vector3.ZERO, "metal")
			col_cylinder(0.6, 9.0, Vector3(0, 3.2, 0), "metal"))
	# Máquinas e bancadas
	for p: Array in [[Vector3(14, 0, -12), 0], [Vector3(20, 0, -12), 0], [Vector3(14, 0, -7.5), 180], [Vector3(20, 0, -7.5), 180], [Vector3(-22, 0, 5), 90]]:
		prop("lathe_machine", p[0], p[1])
	prop("workbench", Vector3(24, 0, -22.2), 0)
	prop("workbench", Vector3(20.8, 0, -22.2), 0)
	prop("workbench", Vector3(-26, 0, 13.9), 180)
	for x: float in [-20.0, -17.4, -6, -3.4]:
		prop("shelf", Vector3(x, 0, 13.6), 180)
	for z: float in [-2.0, 0.55, 3.1]:
		prop("shelf", Vector3(8.5, 0, z), 90)
	for x: float in [-4, -2.9, -1.8]:
		prop("electric_panel", Vector3(x, 0, -24.5), 0)
	prop("generator", Vector3(25, 0, 9), 90)
	prop("forklift", Vector3(-10, 0, -8), 200)
	prop("cable_reel", Vector3(-3, 0, -9), 30)
	prop("cable_reel", Vector3(16, 0, 4), 100)
	prop("barrier", Vector3(-18, 0, -3), 90)
	prop("sandbags", Vector3(24.6, 0, -2.4), 90)
	prop("sandbags", Vector3(-25, 0, 1.2), 10)
	for p: Array in [[-15, 2, 0], [-13.7, 2.1, 12], [-14.4, 3.2, 4], [13, 11, 20], [14.2, 12, -8], [22, 2, 30], [0, -6, 15], [1.3, -5.6, -10], [-24, -4, 5], [-5, 1.5, 40]]:
		thing("crate", Vector3(p[0], 0.01, p[1]), p[2])
	thing("crate", Vector3(-14.3, 1.0, 2.1), 20)
	for p: Array in [[-9, 12], [-9.7, 12.6], [-8.3, 12.7], [18, -15], [26.5, -9], [26.8, -9.8], [-27, -19]]:
		thing("barrel", Vector3(p[0], 0, p[1]), rand(0, 360), {"explosive": rng.randf() < 0.5})
	# Barras, chapas e tubos empilhados: cobertura baixa e comprida.
	for spot: Array in [[Vector3(-20, 0, -8), 0], [Vector3(10, 0, 8), 90], [Vector3(19, 0, -2.6), 0]]:
		at(spot[0], Vector3(0, spot[1], 0), func() -> void:
			for x: float in [-1.5, 1.5]:
				box(Vector3(0.15, 0.14, 1.5), Vector3(x, 0, 0), "planks")
				for s: float in [-0.72, 0.72]:
					box(Vector3(0.08, 1.15, 0.08), Vector3(x, 0, s), "metal_rust")
			for row in 5:
				for k in 6 - row % 2:
					var z := -0.55 + k * 0.215 + 0.107 * (row % 2)
					cylinder(Vector3(-2.3 + rand(-0.1, 0.1), 0.245 + row * 0.187, z), Vector3(2.3 + rand(-0.15, 0.15), 0.245 + row * 0.187, z), 0.105, "metal_rust" if rng.randf() < 0.6 else "metal_bare", {"sides": 10})
			col_box(Vector3(4.6, 1.1, 1.4), Vector3.ZERO, "metal"))
	# Divisória de blocos que se quebra
	for spot: Array in [[Vector3(-12, 0, 8), 90], [Vector3(23, 0, 5), 0], [Vector3(0, 0, -13), 0]]:
		at(spot[0], Vector3(0, spot[1], 0), func() -> void:
			thing("block_wall", Vector3.ZERO, 0, {"cols": 8, "rows": 7}))
	# Tubulação alta e bandejas de cabo
	for k in 3:
		pipe([Vector3(-29, 7.0 - k * 0.42, 14.0 - k * 0.1), Vector3(29, 7.0 - k * 0.42, 14.0 - k * 0.1)], 0.13 - k * 0.02, ["metal_painted:7d5a30", "metal_rust", "metal_painted:57697a"][k], 6.0)
	pipe([Vector3(-29.4, 6, -24.2), Vector3(29.4, 6, -24.2), Vector3(29.4, 6, 13)], 0.2, "metal_rust", 5.0)
	for i in 10:
		on_layer("detail", func() -> void:
			var a := Vector3(-27 + i * 6, EAVE - 0.5, -5 + rand(-9, 9))
			tube([a, a + Vector3(1.5, -rand(0.4, 1.3), 0.3), a + Vector3(3, -rand(0.4, 1.3), 0.5), a + Vector3(6, 0, 0.2)], 0.016, "rubber", {"sides": 5, "smooth": 4}))
	# Faixas pintadas no chão
	for z: float in [-10.5, 0.5]:
		box(Vector3(56, 0.004, 0.12), Vector3(0, 0, z), "paint_line", {"bevel": 0.0})
	for x in range(-27, 28, 9):
		thing("lamp", Vector3(x, 7.6, -5), 0, {"style": "pendant", "on": x in [-18, 0, 18], "flicker": x == 18, "color": "ffd9a8", "range": 15.0, "energy": 7.0, "shadow": x == 0})
	thing("lamp", Vector3(-20, 2.9, -23.9), 0, {"style": "wall", "on": true, "color": "dfeeff", "range": 7.0, "energy": 1.6})
	thing("lamp", Vector3(-10.5, 1.5, -14.3), 0, {"style": "none", "on": true, "color": "ff7a30", "range": 6.0, "energy": 2.4, "flicker": true})
	rubble(Vector3(-15, 0, -8), 1.5, 0.6)
	rubble(Vector3(15, 0, 0.6), 1.3, 0.5, "metal_rust")
	litter(-29, -24, 29, 14, 150)
	thing("ammo", Vector3(24, 0.94, -22.2), 10)
	thing("ammo", Vector3(-24.8, 0, 12), 30)
	thing("medkit", Vector3(-26.4, 0.94, 13.8), 180)
	thing("medkit", Vector3(4, UP + 0.02, -12), 20)


# --- Escritórios -------------------------------------------------------------

func offices() -> void:
	var c := "plaster:cfd2c6"
	for f in 2:
		var y := f * UP
		# No andar de cima a divisória recua, para não cortar a porta da passarela ao meio.
		var split := -12.4 if f == 0 else -11.5
		var windows := [[3, 2.2, 1.0, 2.4], [8, 2.2, 1.0, 2.4], [13, 2.2, 1.0, 2.4]]
		wall(Vector2(-46, -25), Vector2(-30, -25), y, UP, 0.28, c, windows)
		wall(Vector2(-46, -7), Vector2(-30, -7), y, UP, 0.28, c, ([[3, 1.2, 0, 2.2]] if f == 0 else [[3, 2.2, 1.0, 2.4]]) + [[9, 2.2, 1.0, 2.4], [13.5, 2.2, 1.0, 2.4]])
		wall(Vector2(-46, -25), Vector2(-46, -7), y, UP, 0.28, c, [[3.5, 2.2, 1.0, 2.4], [9, 2.2, 1.0, 2.4]])
		for x: float in [-43, -38, -33]:
			window(2.2, 1.4, Vector3(x, y + 1.0, -25), 0, 2, 1, 0.35)
		for x: float in ([-37, -32.5] if f == 0 else [-43, -37, -32.5]):
			window(2.2, 1.4, Vector3(x, y + 1.0, -7), 0, 2, 1, 0.35)
		for z: float in [-21.5, -16]:
			window(2.2, 1.4, Vector3(-46, y + 1.0, z), 90, 2, 1, 0.35)
		# Divisórias: corredor central em z -14.6..-12.4
		wall(Vector2(-46, -14.6), Vector2(-30.2, -14.6), y, UP - 0.25, 0.14, "plaster:bfc6bd", [[4, 1.0, 0, 2.15], [11.5, 1.0, 0, 2.15]])
		wall(Vector2(-38, -25), Vector2(-38, -14.6), y, UP - 0.25, 0.14, "plaster:bfc6bd")
		wall(Vector2(-36.6, split), Vector2(-30.2, split), y, UP - 0.25, 0.14, "plaster:bfc6bd", [[3.4, 1.0, 0, 2.15]])
		wall(Vector2(-36.6, split), Vector2(-36.6, -7), y, UP - 0.25, 0.14, "plaster:bfc6bd")
		for d: Array in [[Vector3(-42, y, -14.6), 0], [Vector3(-34.5, y, -14.6), 0], [Vector3(-33.2, y, split), 0]]:
			frame(1.0, 2.15, d[0], d[1], "wood", 0.2, 0.06)
			at(d[0], Vector3(0, d[1], 0), func() -> void:
				thing("door", Vector3(-0.49, 0, 0), 0, {"width": 0.97, "height": 2.12, "look": "wood#9a8266"}))
		# Mobília
		for p: Array in [[-44, -23.4, 0], [-41, -23.4, 0], [-44.3, -18.5, 90], [-40, -18, 200], [-35.6, -23.4, 0], [-32.6, -23.4, 0], [-35, -18, 90], [-31.6, -17.6, -90], [-32.2, -8.6, 180]]:
			prop("office_desk", Vector3(p[0], y, p[1]), p[2])
			var back := Basis(Vector3.UP, deg_to_rad(p[2])) * Vector3(rand(-0.2, 0.2), 0, 0.85)
			prop("office_chair", Vector3(p[0], y, p[1]) + back, p[2] + 180 + rand(-50, 50))
		for p: Array in [[-45.5, -24.2, 90], [-38.4, -20, -90], [-38.4, -19.5, -90], [-37.6, -21, 90], [-37.6, -20.5, 90], [-30.6, -20, -90], [-36.2, -8, 90]]:
			prop("filing_cabinet", Vector3(p[0], y, p[1]), p[2])
		prop("locker", Vector3(-31, y, split + 0.5), 0)
		for z: float in [-20, -13.5]:
			for x: float in [-42, -34]:
				var alive := (f == 0 and x == -42 and z == -13.5) or (f == 1 and x == -34)
				thing("lamp", Vector3(x, y + UP - 0.32, z), 0, {"style": "tube", "on": alive, "flicker": f == 0, "color": "e6f2ff", "range": 7.5, "energy": 2.2})
		litter(-45.5, -24.5, -30.5, -7.5, 70, y + 0.012)
		on_layer("detail", func() -> void:
			for i in 9:
				var x := rand(-45, -31)
				var flip := i % 2 == 0
				sheet([Vector3(x, y + 1.3, -14.52 if flip else -24.83), Vector3(x + 0.42, y + 1.3, -14.52 if flip else -24.83), Vector3(x + 0.42, y + 1.9, -14.52 if flip else -24.83), Vector3(x, y + 1.9, -14.52 if flip else -24.83)], "paper", false))
	# Laje do andar com o vão da escada (x -45.8..-38.4, z -9..-7.2)
	for r: Array in [[-46, -25, -30, -9.1], [-38.3, -9.1, -30, -7]]:
		solid(Vector3(r[2] - r[0], 0.25, r[3] - r[1]), Vector3((r[0] + r[2]) * 0.5, UP - 0.25, (r[1] + r[3]) * 0.5), "tiles", {"bevel": 0.0, "surface": "concrete", "occ": true})
	stairs(Vector3(-45.0, 0, -8.1), 0, 6.6, UP, 1.5, "concrete", false)
	railing(Vector3(-45.9, UP, -9.1), Vector3(-38.3, UP, -9.1))
	wall(Vector2(-45.9, -9.05), Vector2(-40.5, -9.05), 0, 1.0, 0.12, "plaster:bfc6bd")
	# Telhado com platibanda
	solid(Vector3(16.4, 0.3, 18.4), Vector3(-38, UP * 2, -16), "roof", {"bevel": 0.0, "surface": "concrete", "occ": true})
	for s: Array in [[Vector2(-46.1, -25.1), Vector2(-30, -25.1)], [Vector2(-46.1, -6.9), Vector2(-30, -6.9)], [Vector2(-46.1, -25.1), Vector2(-46.1, -6.9)]]:
		wall(s[0], s[1], UP * 2, 0.9, 0.3, "concrete")
	frame(1.2, 2.2, Vector3(-43, 0, -7), 0, "metal_painted:5f6b66", 0.34)
	thing("door", Vector3(-43.59, 0, -7), 0, {"width": 1.17, "height": 2.17, "look": "metal_painted#4d6070"})
	box(Vector3(2.4, 0.14, 1.3), Vector3(-43, 2.55, -6.3), "concrete")
	# Porta de cima para a passarela
	frame(1.3, 2.3, Vector3(-30, UP, -12.5), 90, "metal_painted:5f6b66", 0.3)
	catwalk(Vector3(-30.3, UP, -12.5), Vector3(-28.8, UP, -12.5), 1.6, "", 0.0)
	thing("medkit", Vector3(-35.2, 0.75, -23.3), 20)
	thing("ammo", Vector3(-37.3, UP, -23.8), 90)
	mark("objective_dados", Vector3(-40.6, UP, -22.2), 0)
	thing("terminal", Vector3(-41, UP + 0.75, -23.4), 0)


# --- Galeria -----------------------------------------------------------------

func gallery() -> void:
	var w := "concrete:c0beb6"
	var h := 3.2
	# Escada de dentro do galpão
	stairs(Vector3(-7.0, DEEP, 6.5), 0, 8.9, -DEEP, 2.6, "concrete", false)
	solid(Vector3(1.7, 0.4, 3.0), Vector3(-7.2, DEEP - 0.4, 6.5), "concrete_floor", {"bevel": 0.0})
	for z: float in [4.9, 8.1]:
		wall(Vector2(-8, z), Vector2(2, z), DEEP, -DEEP - 0.01, 0.2, w)
		railing(Vector3(-8, 0, z), Vector3(2, 0, z))
	railing(Vector3(-8.0, 0, 4.9), Vector3(-8.0, 0, 8.1))
	# Casa de bombas x -18..-8, z 1..12
	_room(-18, 1, -8, 12, h + 0.4, [["e", 6.5, 3.0], ["s", -11, 3.0]])
	# Túnel: desce para o sul e vira a leste até o pátio
	_corridor_z(-12.5, -9.5, 12, 17, h)
	_room(-13.5, 17, -8, 21, h, [["n", -11, 3.0], ["e", 18.5, 3.0]])
	_corridor_x(-8, 51, 17, 20, h)
	stairs(Vector3(51, DEEP, 18.5), 0, 9.6, -DEEP, 2.9, "concrete", false)
	for z: float in [16.9, 20.1]:
		wall(Vector2(51, z), Vector2(61, z), DEEP, -DEEP + 0.9, 0.24, "concrete")
	# Abrigo da saída
	for x: float in [51.2, 60.4]:
		for z: float in [16.9, 20.1]:
			beam(Vector3(x, 0.9, z), Vector3(x, 2.9, z), 0.14, "metal_rust")
	corrugated(Vector3(50.6, 3.0, 16.3), Vector3(10.8, 0, 0), Vector3(0, 0.25, 4.4), "corrugated", 0.3)
	at(Vector3(56, 3.1, 18.5), Vector3(-3.2, 0, 0), func() -> void: col_box(Vector3(10.8, 0.06, 4.4), Vector3.ZERO, "metal"))
	# Canos ao longo do túnel, cabos, valeta com água
	for k in 3:
		pipe([Vector3(-7.5, DEEP + 2.75 - k * 0.3, 17.28 + k * 0.03), Vector3(50.5, DEEP + 2.75 - k * 0.3, 17.28 + k * 0.03)], [0.13, 0.09, 0.06][k], ["metal_rust", "metal_painted:57697a", "metal_painted:7d5a30"][k], 5.0)
	for i in 12:
		box(Vector3(0.06, 1.0, 0.26), Vector3(-6 + i * 5, DEEP + 2.0, 17.18), "metal_rust")
	on_layer("detail", func() -> void:
		for k in 4:
			tube([Vector3(-7.5, DEEP + 2.5 - k * 0.07, 19.82), Vector3(50.5, DEEP + 2.5 - k * 0.07, 19.82)], 0.02, "rubber", {"sides": 5}))
	box(Vector3(58, 0.01, 0.7), Vector3(21.5, DEEP + 0.004, 19.3), "water", {"bevel": 0.0})
	box(Vector3(6, 0.01, 4), Vector3(-13.5, DEEP + 0.004, 4), "water", {"bevel": 0.0})
	for i in 7:
		var on := i in [0, 2, 3, 5]
		thing("lamp", Vector3(-3 + i * 8.5, DEEP + h - 0.12, 18.5), 0, {"style": "cage", "on": on, "flicker": i == 3, "color": "ff5a38" if i in [2, 5] else "ffd2a0", "range": 9.0, "energy": 2.6, "shadow": i == 0})
	thing("lamp", Vector3(-13, DEEP + h + 0.25, 6.5), 0, {"style": "cage", "on": true, "color": "ffd2a0", "range": 10.0, "energy": 3.2})
	# Bombas
	for i in 3:
		at(Vector3(-16.4, DEEP, 3.2 + i * 2.9), Vector3.ZERO, func() -> void:
			box(Vector3(1.7, 0.25, 1.1), Vector3.ZERO, "concrete")
			cylinder(Vector3(-0.5, 0.75, 0), Vector3(0.45, 0.75, 0), 0.38, "metal_painted:5f7b69", {"sides": 22, "bevel": 0.05})
			for k in 8:
				lathe([Vector2(0.37, 0), Vector2(0.42, 0), Vector2(0.42, 0.02), Vector2(0.37, 0.02), Vector2(0.37, 0)], Vector3(-0.42 + k * 0.1, 0.75, 0), "metal_painted:5f7b69", {"sides": 22, "rot": Vector3(0, 0, -90)})
			ball(0.85, Vector3(0.72, 0.72, 0), "metal_rust", {"detail": 2})
			pipe([Vector3(0.72, 0.9, 0), Vector3(0.72, 2.9, 0), Vector3(-1.4, 2.9, 0)], 0.13, "metal_rust", 1.2)
			col_box(Vector3(1.9, 1.15, 1.1), Vector3.ZERO, "metal"))
	prop("electric_panel", Vector3(-9.2, DEEP, 11.7), 180)
	mark("objective_bomba", Vector3(-14.6, DEEP, 6.1), 90)
	prop("cable_reel", Vector3(-11, DEEP, 19.8), 20)
	for p: Array in [[8, 17.9], [24, 19.2], [37, 17.9]]:
		thing("crate", Vector3(p[0], DEEP + 0.01, p[1]), rand(0, 80))
	thing("barrel", Vector3(15, DEEP, 19.4), 0, {"explosive": true})
	thing("barrel", Vector3(31, DEEP, 17.6), 0, {"explosive": false})
	thing("ammo", Vector3(-9, DEEP, 2), 0)
	thing("steam", Vector3(12, DEEP + 2.5, 17.5), 0)
	thing("steam", Vector3(-15.5, DEEP + 2.8, 9), 0)
	litter(-17, 2, -9, 11, 26, DEEP)
	litter(-7, 17.2, 50, 19.8, 46, DEEP)


func _room(x0: float, z0: float, x1: float, z1: float, h: float, doors: Array) -> void:
	var w := "concrete:c0beb6"
	solid(Vector3(x1 - x0, 0.4, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP - 0.4, (z0 + z1) * 0.5), "concrete_floor", {"bevel": 0.0})
	solid(Vector3(x1 - x0, 0.25, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP + h, (z0 + z1) * 0.5), "concrete", {"bevel": 0.0})
	var holes := {"n": [], "s": [], "e": [], "w": []}
	for d: Array in doors:
		holes[d[0]].append([(d[1] - z0) if d[0] in ["e", "w"] else (d[1] - x0), d[2], 0, 3.0])
	wall(Vector2(x0, z0), Vector2(x1, z0), DEEP, h, 0.3, w, holes.n)
	wall(Vector2(x0, z1), Vector2(x1, z1), DEEP, h, 0.3, w, holes.s)
	wall(Vector2(x0, z0), Vector2(x0, z1), DEEP, h, 0.3, w, holes.w)
	wall(Vector2(x1, z0), Vector2(x1, z1), DEEP, h, 0.3, w, holes.e)


func _corridor_x(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	solid(Vector3(x1 - x0, 0.4, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP - 0.4, (z0 + z1) * 0.5), "concrete_floor", {"bevel": 0.0})
	solid(Vector3(x1 - x0, 0.25, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP + h, (z0 + z1) * 0.5), "concrete", {"bevel": 0.0})
	for z: float in [z0, z1]:
		wall(Vector2(x0, z), Vector2(x1, z), DEEP, h, 0.24, "concrete:c0beb6")
	for i in int((x1 - x0) / 4.0):
		var x := x0 + 2 + i * 4.0
		for z: float in [z0 + 0.16, z1 - 0.16]:
			box(Vector3(0.3, h, 0.1), Vector3(x, DEEP, z), "concrete")
		box(Vector3(0.3, 0.14, z1 - z0 - 0.2), Vector3(x, DEEP + h - 0.14, (z0 + z1) * 0.5), "concrete")


func _corridor_z(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	solid(Vector3(x1 - x0, 0.4, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP - 0.4, (z0 + z1) * 0.5), "concrete_floor", {"bevel": 0.0})
	solid(Vector3(x1 - x0, 0.25, z1 - z0), Vector3((x0 + x1) * 0.5, DEEP + h, (z0 + z1) * 0.5), "concrete", {"bevel": 0.0})
	for x: float in [x0, x1]:
		wall(Vector2(x, z0), Vector2(x, z1), DEEP, h, 0.24, "concrete:c0beb6")


# --- Exterior ----------------------------------------------------------------

func yard() -> void:
	var tones := ["7d3a28", "47647c", "5f6e4a", "8a7a3a", "6b6f72", "3f5a55"]
	var list := [[40, -24, 0], [43, -24, 0], [47.5, -16, 90], [40, -10, 90], [55, -26, 0], [58, -26, 0], [66, -22, 90], [66, -14, 90], [55, -8, 0], [70, -4, 0], [40, 6, 0], [46, 4, 90], [60, 2, 90], [70, 10, 0], [42, 32, 90], [52, 34, 0], [60, 36, 90], [70, 34, 0], [46, 44, 90], [60, 46, 90], [70, 46, 0], [56, 10, 0]]
	for i in list.size():
		var c: Array = list[i]
		prop("container#" + tones[i % 6], Vector3(c[0], 0, c[1]), c[2] + rand(-2, 2))
	for c: Array in [[41.4, -24, 0, 1], [56.4, -26, 1, 3], [66, -14, 90, 0], [60.4, 36.1, 92, 4], [70.1, 46, 4, 2], [46.3, 4.1, 88, 5]]:
		prop("container#" + tones[c[3]], Vector3(c[0], 2.6, c[1]), c[2])
	prop("truck#5b6b4f", Vector3(37, 0, -3.5), 88)
	prop("truck#8a5f3a", Vector3(52, 0, 24), -12)
	prop("forklift", Vector3(50, 0, -3), 130)
	prop("car#7b6a58", Vector3(64, 0, 24), 35)
	for p: Array in [[35, 11, 0], [47.5, 11.5, 70], [63, -8, 20], [37, 20, 90], [66, 29, 10], [54, 28, 80], [36, -14, 90]]:
		prop("barrier", Vector3(p[0], 0, p[1]), p[2])
	for p: Array in [[45, -7, 0], [59, 15, 60], [73, 20, 90], [52, 40, 15]]:
		prop("sandbags", Vector3(p[0], 0, p[1]), p[2])
	for p: Array in [[49, -23], [50, -22.3], [62, -19], [43, 11], [44, 12], [57, 41], [64, 42], [74, -12], [38, 39], [39.1, 38.6]]:
		thing("crate", Vector3(p[0], 0.01, p[1]), rand(0, 90))
	for p: Array in [[47, 20], [47.7, 20.4], [72, 3], [53, -16], [53.7, -16.4], [63, 32]]:
		thing("barrel", Vector3(p[0], 0, p[1]), 0, {"explosive": rng.randf() < 0.55})
	for p: Array in [[44, 28, 20], [45.5, 28.4, 0], [73.5, 27, 0]]:
		for k in 1 + int(rand(1, 6)):
			prop("pallet", Vector3(p[0], k * 0.157, p[1]), p[2] + rand(-5, 5))
	thing("ammo", Vector3(57, 0, -6), 40)
	thing("medkit", Vector3(74.5, 0, 12), 90)
	# Silos e tanque
	for i in 3:
		at(Vector3(66 + (i % 2) * 7.0, 0, -50 + i * 7.5), Vector3.ZERO, func() -> void:
			lathe([Vector2(3.2, 0), Vector2(3.2, 15), Vector2(3.3, 15.1), Vector2(2.4, 16.4), Vector2(0.5, 17.6), Vector2(0.5, 18.1), Vector2(0, 18.1)], Vector3.ZERO, "metal_rust" if i == 1 else "metal_painted:a9aca4", {"sides": 32})
			for k in 6:
				lathe([Vector2(3.2, k * 2.5 + 0.2), Vector2(3.27, k * 2.5 + 0.23), Vector2(3.27, k * 2.5 + 0.33), Vector2(3.2, k * 2.5 + 0.36), Vector2(3.2, k * 2.5 + 0.2)], Vector3.ZERO, "metal_rust", {"sides": 32})
			for k in 48:
				box(Vector3(0.42, 0.025, 0.025), Vector3(0, 0.4 + k * 0.3, 3.38), "metal_rust", {"bevel": 0.0})
			for s: float in [-0.22, 0.22]:
				tube([Vector3(s, 0, 3.38), Vector3(s, 15.5, 3.38)], 0.02, "metal_rust", {"sides": 5})
			col_cylinder(3.2, 16, Vector3.ZERO, "metal"))
	_pole(Vector3(50, 0, -12), true)
	_pole(Vector3(50, 0, 14), true)
	_pole(Vector3(64, 0, 40), true)
	_pole(Vector3(72, 0, -28), false)
	_pole(Vector3(34, 0, 22), true)
	litter(32, -30, 78, 50, 130)
	rubble(Vector3(38, 0, 14), 2.0, 0.9)
	rubble(Vector3(76, 0, -40), 2.6, 1.3)


func _pole(pos: Vector3, lit: bool) -> void:
	at(pos, Vector3.ZERO, func() -> void:
		box(Vector3(0.5, 0.5, 0.5), Vector3.ZERO, "concrete")
		cylinder(Vector3(0, 0.4, 0), Vector3(0, 8.2, 0), 0.11, "metal_painted:8b9192", {"top": 0.07, "sides": 12})
		tube([Vector3(0, 8.1, 0), Vector3(0, 8.5, 0), Vector3(0, 8.6, 1.4)], 0.045, "metal_painted:8b9192", {"sides": 8})
		col_box(Vector3(0.4, 8, 0.4), Vector3.ZERO, "metal")
		thing("lamp", Vector3(0, 8.55, 1.5), 0, {"style": "street", "on": lit, "color": "ffb870", "range": 17.0, "energy": 9.0, "shadow": pos.x == 50 and pos.z > 0}))


func rails() -> void:
	for z: float in [30.0, 36.0]:
		for i in 150:
			if rng.randf() < 0.04:
				continue
			box(Vector3(0.24, 0.16, 2.5), Vector3(-79 + i * 0.75, -0.09, z), "planks", {"vary": 0.5, "rot": Vector3(0, rand(-2, 2), 0)})
		for s: float in [-0.72, 0.72]:
			prism([Vector2(-0.065, 0), Vector2(0.065, 0), Vector2(0.065, 0.015), Vector2(0.01, 0.04), Vector2(0.01, 0.1), Vector2(0.035, 0.115), Vector2(0.035, 0.15), Vector2(-0.035, 0.15), Vector2(-0.035, 0.115), Vector2(-0.01, 0.1), Vector2(-0.01, 0.04), Vector2(-0.065, 0.015)], 112.0, Vector3(-23, 0.06, z + s), "metal_rust", {"axis": "x", "bevel": 0.0})
	prop("wagon", Vector3(-12, 0.12, 30), 90)
	prop("wagon", Vector3(0.9, 0.12, 30), 90)
	prop("wagon", Vector3(-34, 0.12, 36), 90)
	prop("wagon", Vector3(20, 0.12, 36), 90)
	# Para-choque de fim de linha
	for z: float in [30.0, 36.0]:
		box(Vector3(0.5, 0.45, 2.6), Vector3(32.4, 0.75, z), "planks")
		for s: float in [-0.8, 0.8]:
			beam(Vector3(32.8, 0, z + s), Vector3(32.8, 1.3, z + s), 0.2, "metal_rust")
			beam(Vector3(34, 0, z + s), Vector3(32.9, 1.1, z + s), 0.16, "metal_rust")
		col_box(Vector3(1.4, 1.2, 2.6), Vector3(33.0, 0, z), "wood")
	# Plataforma de carga coberta
	solid(Vector3(26, 1.1, 5), Vector3(-10, 0, 24.5), "concrete", {"bevel": 0.03})
	stairs(Vector3(4.9, 0, 24.5), 180, 1.9, 1.1, 2.4, "concrete", false)
	stairs(Vector3(-24.9, 0, 24.5), 0, 1.9, 1.1, 2.4, "concrete", false)
	for i in 5:
		beam(Vector3(-22 + i * 6, 1.1, 24.5), Vector3(-22 + i * 6, 4.9, 24.5), 0.2, "metal_painted:8f9a8c", true)
		beam(Vector3(-22 + i * 6, 4.9, 22), Vector3(-22 + i * 6, 5.2, 27.4), 0.16, "metal_painted:8f9a8c")
	corrugated(Vector3(-23.5, 5.1, 21.8), Vector3(27, 0, 0), Vector3(0, 0.35, 5.8), "corrugated", 0.3)
	at(Vector3(-10, 5.25, 24.7), Vector3(-3.4, 0, 0), func() -> void: col_box(Vector3(27, 0.06, 5.8), Vector3.ZERO, "metal"))
	for p: Array in [[-18, 25.4], [-16.8, 25.6], [-7, 23.4], [-6, 25.5], [0, 23.6]]:
		thing("crate", Vector3(p[0], 1.11, p[1]), rand(-20, 20))
	prop("pallet", Vector3(-12, 1.1, 24), 8)
	thing("lamp", Vector3(-16, 4.75, 24.5), 0, {"style": "tube", "on": true, "flicker": true, "color": "e6f2ff", "range": 8.0, "energy": 2.6})
	thing("ammo", Vector3(-2, 1.1, 25.8), 0)
	# Galpão aberto ao sudoeste
	at(Vector3(-52, 0, 46), Vector3.ZERO, func() -> void:
		for x: float in [-10, -3.3, 3.3, 10]:
			for z: float in [-6, 6]:
				beam(Vector3(x, 0, z), Vector3(x, 5, z), 0.24, "metal_rust", true)
			beam(Vector3(x, 5, -6.5), Vector3(x, 5.9, 6.5), 0.2, "metal_rust")
		corrugated(Vector3(-10.6, 5.15, -6.8), Vector3(21.2, 0, 0), Vector3(0, 0.95, 13.6), "corrugated", 0.3)
		at(Vector3(0, 5.65, 0), Vector3(-4, 0, 0), func() -> void: col_box(Vector3(21, 0.06, 13.6), Vector3.ZERO, "metal"))
		wall(Vector2(-10.3, 6.2), Vector2(10.3, 6.2), 0, 4.6, 0.25, "brick", [[5, 2.0, 1.2, 2.8], [15, 2.0, 1.2, 2.8]])
		wall(Vector2(-10.3, -6), Vector2(-10.3, 6.2), 0, 4.6, 0.25, "brick", [[6, 1.4, 0, 2.3]])
		prop("truck#6b6f72", Vector3(-4, 0, 0.5), 170)
		prop("generator", Vector3(7.5, 0, 4), 0)
		for i in 3:
			prop("shelf", Vector3(0.5 + i * 2.6, 0, 5.3), 180)
		prop("cable_reel", Vector3(3.5, 0, -3), 60)
		thing("crate", Vector3(6, 0.01, -2), 30)
		thing("barrel", Vector3(8.8, 0, -4), 0, {"explosive": true})
		thing("lamp", Vector3(0, 5.0, 0), 0, {"style": "pendant", "on": true, "color": "ffd2a0", "range": 12.0, "energy": 5.0})
		litter(-9, -5, 9, 5, 30))
	litter(-78, 18, 34, 50, 90)


func west_side() -> void:
	# Estacionamento e guarita
	for i in 7:
		box(Vector3(5, 0.004, 0.1), Vector3(-62, 0, -12 + i * 3), "paint_line", {"bevel": 0.0})
	prop("car#47545c", Vector3(-62, 0, -10.6), 92)
	prop("car#7a3b30", Vector3(-61.6, 0, -4.4), 88)
	prop("car#9a9a92", Vector3(-63, 0, 4.8), 97)
	prop("car#5e5d42", Vector3(-50, 0, 2), 25)
	prop("truck#47545c", Vector3(-54, 0, 17), 75)
	at(Vector3(-71, 0, 14), Vector3.ZERO, func() -> void:
		solid(Vector3(4.4, 0.15, 3.6), Vector3.ZERO, "concrete")
		wall(Vector2(-2, -1.6), Vector2(2, -1.6), 0.15, 2.7, 0.18, "brick", [[2, 2.4, 1.0, 2.2]])
		wall(Vector2(-2, 1.6), Vector2(2, 1.6), 0.15, 2.7, 0.18, "brick", [[2, 2.4, 1.0, 2.2]])
		wall(Vector2(2, -1.6), Vector2(2, 1.6), 0.15, 2.7, 0.18, "brick", [[1.6, 1.0, 0, 2.15]])
		wall(Vector2(-2, -1.6), Vector2(-2, 1.6), 0.15, 2.7, 0.18, "brick")
		for z: float in [-1.6, 1.6]:
			window(2.4, 1.2, Vector3(0, 1.15, z), 0, 2, 1, 0.4)
		solid(Vector3(5, 0.2, 4.2), Vector3(0, 2.85, 0), "roof", {"surface": "concrete"})
		prop("office_desk", Vector3(-1.2, 0.15, 0), 90)
		prop("office_chair", Vector3(-0.3, 0.15, 0.1), -80)
		thing("medkit", Vector3(-1.3, 0.9, 0.5), 90)
		thing("lamp", Vector3(0, 2.72, 0), 0, {"style": "tube", "on": true, "color": "e6f2ff", "range": 6.0, "energy": 1.6}))
	# Cancela
	box(Vector3(0.35, 1.1, 0.35), Vector3(-73.5, 0, 19), "metal_painted:b08a30")
	for i in 7:
		box(Vector3(0.07, 0.1, 0.7), Vector3(-73.5, 0.95 + i * 0.28, 19.4 + i * 0.64), "metal_painted:b83a28" if i % 2 == 0 else "metal_painted:d8d6cf", {"rot": Vector3(-24, 0, 0), "bevel": 0.006})
	for p: Array in [[-56, -2, 0], [-48, 10, 90], [-58, 10, 10], [-66, 20, 0], [-40, 6, 30], [-36, 18, 90]]:
		prop("barrier", Vector3(p[0], 0, p[1]), p[2])
	for p: Array in [[-52, -6, 90], [-68, 0, 90], [-44, 17, 0]]:
		prop("sandbags", Vector3(p[0], 0, p[1]), p[2])
	prop("container#6b6f72", Vector3(-40, 0, 13), 92)
	prop("container#7d3a28", Vector3(-69, 0, -14), 5)
	for p: Array in [[-47, 5], [-48.2, 5.3], [-65, 12], [-38, 2], [-54, 26]]:
		thing("crate", Vector3(p[0], 0.01, p[1]), rand(0, 90))
	thing("barrel", Vector3(-38, 0, -4.5), 0, {"explosive": true})
	thing("barrel", Vector3(-37.3, 0, -4.9), 0, {"explosive": false})
	_pole(Vector3(-56, 0, 7), true)
	_pole(Vector3(-50, 0, 24), false)
	litter(-78, -18, -32, 26, 90)
	rubble(Vector3(-49, 0, -20), 2.4, 1.1)


func north_side() -> void:
	# Ponte de tubos entre o galpão e os tanques
	for i in 9:
		var x := -52.0 + i * 12.0
		for z: float in [-35.2, -32.8]:
			beam(Vector3(x, 0, z), Vector3(x, 5.4, z), 0.22, "metal_rust", true)
		beam(Vector3(x, 4.2, -35.6), Vector3(x, 4.2, -32.4), 0.2, "metal_rust")
		beam(Vector3(x, 5.4, -35.6), Vector3(x, 5.4, -32.4), 0.2, "metal_rust")
	for k in 4:
		pipe([Vector3(-54, 4.45 + (k % 2) * 0.05, -35.0 + k * 0.66), Vector3(46, 4.45 + (k % 2) * 0.05, -35.0 + k * 0.66)], [0.2, 0.15, 0.22, 0.12][k], ["metal_rust", "metal_painted:7d5a30", "metal_bare", "metal_painted:57697a"][k], 5.5)
	for k in 3:
		pipe([Vector3(-54, 5.72, -34.8 + k * 0.8), Vector3(20 + k * 3, 5.72, -34.8 + k * 0.8), Vector3(20 + k * 3, 5.72, -25.6)], [0.17, 0.12, 0.2][k], ["metal_bare", "metal_rust", "metal_painted:7d5a30"][k], 6.0)
	# Tanques deitados
	for i in 3:
		at(Vector3(28 + i * 6.5, 0, -44), Vector3.ZERO, func() -> void:
			for z: float in [-2.4, 2.4]:
				solid(Vector3(3, 1.0, 0.5), Vector3(0, 0, z), "concrete")
			var tone := ["metal_painted:a9aca4", "metal_rust", "metal_painted:8a8f7a"][i] as String
			lathe([Vector2(0, -4.2), Vector2(0.9, -4.05), Vector2(1.45, -3.6), Vector2(1.6, -3.0), Vector2(1.6, 3.0), Vector2(1.45, 3.6), Vector2(0.9, 4.05), Vector2(0, 4.2)], Vector3(0, 2.2, 0), tone, {"sides": 30, "rot": Vector3(90, 0, 0), "crease": 50.0})
			cylinder(Vector3(0, 3.7, 0), Vector3(0, 4.05, 0), 0.4, "metal_rust", {"sides": 18, "bevel": 0.02})
			pipe([Vector3(0.6, 1.0, 3.2), Vector3(0.6, 0.4, 3.2), Vector3(0.6, 0.4, 5.4)], 0.09, "metal_rust", 2.0)
			col_box(Vector3(2.6, 3.0, 7.6), Vector3(0, 0.8, 0), "metal"))
	# Chaminé
	at(Vector3(-62, 0, -44), Vector3.ZERO, func() -> void:
		lathe([Vector2(3.0, 0), Vector2(3.0, 1.2), Vector2(2.5, 1.4), Vector2(1.5, 42), Vector2(1.7, 42.3), Vector2(1.7, 43), Vector2(1.2, 43), Vector2(1.2, 41)], Vector3.ZERO, "brick", {"sides": 32, "open": true})
		for k in 8:
			var r := lerpf(2.5, 1.5, k / 8.0)
			lathe([Vector2(r, 2 + k * 5), Vector2(r + 0.07, 2.03 + k * 5), Vector2(r + 0.07, 2.18 + k * 5), Vector2(r, 2.2 + k * 5), Vector2(r, 2 + k * 5)], Vector3.ZERO, "metal_rust", {"sides": 32})
		col_cylinder(2.8, 20, Vector3.ZERO, "concrete"))
	# Ruína de tijolo no mato
	at(Vector3(-38, 0, -46), Vector3(0, 8, 0), func() -> void:
		wall(Vector2(-7, -4), Vector2(3, -4), 0, 3.2, 0.3, "brick", [[3, 1.6, 1.0, 2.4], [7.5, 1.2, 0, 2.3]])
		wall(Vector2(-7, -4), Vector2(-7, 4), 0, 2.2, 0.3, "brick", [[4, 1.6, 1.0, 2.2]])
		wall(Vector2(-7, 4), Vector2(-1, 4), 0, 1.3, 0.3, "brick")
		wall(Vector2(3, -4), Vector2(3, 1), 0, 1.1, 0.3, "brick"))
	rubble(Vector3(-35, 0, -43), 1.8, 0.9)
	rubble(Vector3(-41, 0, -42), 1.4, 0.7)
	for p: Array in [[-24, -30, 0], [-6, -38, 80], [8, -30, 10], [26, -30, 90], [-16, -46, 30], [12, -46, 0], [50, -38, 90]]:
		prop("barrier", Vector3(p[0], 0, p[1]), p[2])
	prop("container#5f6e4a", Vector3(0, 0, -45), 78)
	prop("container#8a7a3a", Vector3(-20, 0, -38), 12)
	prop("car#6b5a48", Vector3(18, 0, -38), 130)
	prop("cable_reel", Vector3(-12, 0, -30), 10)
	prop("cable_reel", Vector3(-10.4, 0, -30.6), 70)
	prop("generator", Vector3(16, 0, -27.4), 90)
	for p: Array in [[4, -28.4], [5.1, -28.2], [-28, -42], [34, -36], [-46, -38]]:
		thing("crate", Vector3(p[0], 0.01, p[1]), rand(0, 90))
	thing("barrel", Vector3(21, 0, -30), 0, {"explosive": true})
	thing("barrel", Vector3(21.7, 0, -30.3), 0, {"explosive": true})
	_pole(Vector3(-4, 0, -29.5), true)
	_pole(Vector3(40, 0, -33), true)
	_pole(Vector3(-50, 0, -30), true)
	thing("ammo", Vector3(-40, 0, -45), 0)
	litter(-60, -50, 60, -27, 90)


func perimeter() -> void:
	var c := "concrete:b4b2aa"
	for side: Array in [[Vector2(-78, -60), Vector2(78, -60)], [Vector2(-78, 60), Vector2(78, 60)], [Vector2(-78, -60), Vector2(-78, 60)], [Vector2(78, -60), Vector2(78, 60)]]:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var n := roundi(a.distance_to(b) / 3.0)
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			box(Vector3(0.24, 3.15, 0.24), Vector3(p.x, 0, p.y), c)
		var yaw := -rad_to_deg((b - a).angle())
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			at(Vector3(p.x, 0, p.y), Vector3(0, yaw, 0), func() -> void:
				for k in 5:
					box(Vector3(2.8, 0.575, 0.08), Vector3(0, k * 0.58, 0), c, {"vary": 0.18, "bevel": 0.014}))
		at(Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5), Vector3(0, yaw, 0), func() -> void:
			# A barreira invisível acima do muro segura quem tentar escalar.
			col_box(Vector3(a.distance_to(b), 14, 0.3), Vector3.ZERO, "concrete")
			on_layer("detail", func() -> void:
				var l := a.distance_to(b)
				for k in 3:
					tube([Vector3(-l * 0.5, 3.25 + k * 0.14, 0.05 * k), Vector3(l * 0.5, 3.25 + k * 0.14, 0.05 * k)], 0.006, "metal_rust", {"sides": 4})))


func horizon() -> void:
	# Fora do jogável: silhuetas que a névoa apaga.
	layer = "far"
	for i in 26:
		var a := TAU * i / 26.0 + rand(-0.08, 0.08)
		var d := rand(125, 230)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		at(p, Vector3(0, rand(0, 90), 0), _silhouette.bind(i % 4))
	box(Vector3(900, 0.5, 900), Vector3(0, -0.7, 0), "dirt", {"bevel": 0.0})
	for i in 34:
		var a := TAU * i / 34.0
		ball(Vector3(rand(110, 190), rand(24, 62), 90), Vector3(cos(a) * 390, -6, sin(a) * 390), "far", {"detail": 2, "rough": 0.1, "rot": Vector3(0, -rad_to_deg(a) + 90, 0)})
	layer = "main"
	for i in 120:
		var a := rand(0, TAU)
		var d := rand(0, 1)
		var p := Vector3(cos(a) * lerpf(86, 128, d), -0.2, sin(a) * lerpf(68, 112, d))
		if absf(p.x) < 81 and absf(p.z) < 63:
			continue
		prop("tree_%d" % (i % 3), p, rand(0, 360))
	for p: Array in [[-70, -38], [-66, -52], [-52, -54], [-30, -55], [-44, -38], [6, -56], [40, -56], [-72, 48], [-30, 55], [2, 50], [30, 56], [-16, 44], [-74, -24], [-10, -52]]:
		prop("tree_%d" % (int(p[0]) % 3 if p[0] > 0 else -int(p[0]) % 3), Vector3(p[0], -0.1, p[1]), rand(0, 360))
		col_box(Vector3(0.35, 4, 0.35), Vector3(p[0], 0, p[1]), "wood")


func _silhouette(kind: int) -> void:
	match kind:
		0:
			box(Vector3(rand(30, 55), rand(9, 16), rand(20, 30)), Vector3.ZERO, "corrugated", {"bevel": 0.0})
			box(Vector3(rand(10, 18), rand(18, 27), 14), Vector3(6, 0, 0), "concrete", {"bevel": 0.0})
		1:
			cylinder(Vector3.ZERO, Vector3(0, rand(38, 62), 0), 3.0, "concrete", {"top": 1.7, "sides": 16})
			box(Vector3(24, 10, 18), Vector3(9, 0, 0), "brick", {"bevel": 0.0})
		2:
			for k in 3:
				cylinder(Vector3(k * 11, 0, 0), Vector3(k * 11, rand(14, 20), 0), 5, "metal_rust", {"sides": 18})
		3:
			_pylon(rand(28, 36))


func _pylon(h: float) -> void:
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			tube([Vector3(s * 3.5, 0, t * 3.5), Vector3(s * 0.7, h, t * 0.7)], 0.16, "metal_bare", {"sides": 4})
	for k in 7:
		var r0 := lerpf(3.5, 0.7, k / 7.0)
		var r1 := lerpf(3.5, 0.7, (k + 1) / 7.0)
		for s: float in [-1.0, 1.0]:
			tube([Vector3(-r0, h * k / 7.0, s * r0), Vector3(r1, h * (k + 1) / 7.0, s * r1)], 0.09, "metal_bare", {"sides": 4})
			tube([Vector3(s * r0, h * k / 7.0, r0), Vector3(s * r1, h * (k + 1) / 7.0, -r1)], 0.09, "metal_bare", {"sides": 4})
	for y: float in [0.72, 0.86, 1.0]:
		box(Vector3(11, 0.25, 0.5), Vector3(0, h * y, 0), "metal_bare", {"bevel": 0.0})


func people() -> void:
	for p: Array in [[-74, 24], [-70, 24], [-66, 25], [-74, 8], [-68, 6], [-72, 2], [-74, -6], [-66, -18], [-58, 22], [-64, 28]]:
		mark("spawn_a", Vector3(p[0], 0.05, p[1]), -90)
	for p: Array in [[74, -8], [74, 0], [74, 6], [74, 15], [73, 24], [62, -32], [55, -34], [74, 38], [50, 50], [64, 52]]:
		mark("spawn_b", Vector3(p[0], 0.05, p[1]), 90)
	for p: Array in [[-60, -30, -60], [-72, 52, -40], [-30, 52, 0], [10, 56, 0], [40, 54, 30], [74, 30, 90], [70, -34, 120], [26, -52, 180], [-14, -50, 180], [-56, -48, -120], [-72, 4, -90], [0, -12, 0], [-40, -11, 0], [22, 10, 90], [48, 0, 90], [16, 18.5, -90]]:
		mark("spawn_ffa", Vector3(p[0], DEEP + 0.05 if p[0] == 16 else 0.05, p[1]), p[2])
	for p: Array in [[-60, 14], [-50, -2], [-40, 4], [-24, -2], [-8, -4], [12, 1], [24, 0], [36, 8], [48, -6], [62, -3], [66, 20], [48, 26], [30, 24], [10, 20], [-20, 20], [-40, 24], [-56, 34], [-20, 34], [-6, -30], [-30, -32], [30, -30], [46, -30], [-54, -30], [-34, -13.5]]:
		mark("patrol", Vector3(p[0], 0.05, p[1]))
	mark("patrol", Vector3(-34, UP, -13.5))
	mark("patrol", Vector3(0, UP, -23.4))
	mark("patrol", Vector3(28.6, UP, -8))
	mark("patrol", Vector3(20, DEEP, 18.5))
	mark("patrol", Vector3(-12, DEEP, 8))
	mark("objective_entrada", Vector3(-43, 0, -5), 0)
	mark("objective_galpao", Vector3(-4, 0, -3), 0)
	mark("objective_defesa", Vector3(0, 0, 1), 0)
	mark("objective_extracao", Vector3(72, 0, 22), 90)
	mark("objective_patio", Vector3(50, 0, 0), 0)
	mark("objective_vagao", Vector3(-6, 0, 33), 0)
	mark("camera_menu", Vector3(-26.5, 1.9, 6.5), -62)
