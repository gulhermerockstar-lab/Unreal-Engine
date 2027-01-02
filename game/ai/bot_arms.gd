class_name BotArms
extends RefCounted
## Escolha de arma e disparo, sobre o catálogo e a balística do jogo.

static func choose(id: String, traits: Dictionary) -> WeaponData:
	var data: WeaponData = WeaponCatalog.get_weapon(id) if id != "" else null
	if data == null:
		for kind: String in traits.kinds:
			var options := WeaponCatalog.all().filter(func(w: WeaponData) -> bool: return w.kind == kind)
			if options and (data == null or randf() < 0.35):
				data = options.pick_random()
	# Cópia: o dano muda com a dificuldade só nas mãos deste bot.
	data = data.duplicate()
	data.damage *= traits.damage
	return data


## Rajada típica (tiros) e pausa entre rajadas, conforme a arma e a distância.
static func rhythm(data: WeaponData, distance: float) -> Dictionary:
	var far := clampf((distance - 8.0) / 40.0, 0.0, 1.0)
	match data.kind:
		"lmg": return {"shots": int(lerpf(14, 7, far)), "pause": lerpf(0.45, 0.9, far)}
		"smg": return {"shots": int(lerpf(9, 3, far)), "pause": lerpf(0.3, 0.7, far)}
		"shotgun": return {"shots": 1, "pause": 0.75}
		"sniper": return {"shots": 1, "pause": 1.7}
		"pistol": return {"shots": 2, "pause": 0.42}
	if not data.automatic:
		return {"shots": 2, "pause": 0.5}
	return {"shots": int(lerpf(7, 2, far)), "pause": lerpf(0.32, 0.75, far)}
