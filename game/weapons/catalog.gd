class_name WeaponCatalog
extends RefCounted
## Fichas, acessórios e modelos das armas (nomes fictícios).
##
## Profile.data.loadout.attachments guarda, por arma, o acessório escolhido em cada encaixe:
##   {"ar_m7": {"optic": "holo", "muzzle": "suppressor", "grip": "foregrip", "light": "light"}}
## Encaixe ausente ou "" quer dizer vazio. attachments_for(id) lista o que cabe em cada encaixe.

const ORDER: Array[String] = ["ar_m7", "smg_k5", "sg_12", "sr_90", "lmg_6", "pistol_p9"]
const PRIMARIES: Array[String] = ["ar_m7", "smg_k5", "sg_12", "sr_90", "lmg_6"]
const SECONDARIES: Array[String] = ["pistol_p9"]

const SHEETS := {
	"ar_m7": {"display_name": "M7 Carabina", "kind": "rifle", "damage": 31.0, "headshot_mult": 2.3, "rpm": 720.0,
		"mag_size": 30, "reserve": 120, "reload_time": 2.3, "spread_hip": 2.4, "spread_ads": 0.16, "recoil": Vector2(0.62, 0.26),
		"ads_time": 0.23, "ads_fov": 55.0, "range_m": 400.0, "falloff_start": 45.0, "muzzle_velocity": 880.0,
		"penetration": 0.3, "noise_radius": 80.0, "sound": "rifle"},
	"smg_k5": {"display_name": "K5 Compacta", "kind": "smg", "damage": 23.0, "headshot_mult": 1.9, "rpm": 900.0,
		"mag_size": 32, "reserve": 128, "reload_time": 2.0, "spread_hip": 1.7, "spread_ads": 0.38, "recoil": Vector2(0.4, 0.3),
		"ads_time": 0.17, "ads_fov": 60.0, "range_m": 180.0, "falloff_start": 18.0, "muzzle_velocity": 400.0,
		"penetration": 0.12, "noise_radius": 60.0, "sound": "smg", "unlock_level": 2},
	"sg_12": {"display_name": "SG-12 Ferrolho", "kind": "shotgun", "damage": 14.0, "headshot_mult": 1.5, "rpm": 75.0, "automatic": false,
		"mag_size": 7, "reserve": 35, "reload_time": 0.58, "pellets": 9, "spread_hip": 3.6, "spread_ads": 2.3, "recoil": Vector2(3.6, 0.8),
		"ads_time": 0.24, "ads_fov": 62.0, "range_m": 60.0, "falloff_start": 9.0, "muzzle_velocity": 420.0,
		"penetration": 0.05, "noise_radius": 85.0, "sound": "shotgun", "unlock_level": 4},
	"sr_90": {"display_name": "SR-90 Precisão", "kind": "sniper", "damage": 96.0, "headshot_mult": 2.6, "rpm": 42.0, "automatic": false,
		"mag_size": 5, "reserve": 30, "reload_time": 3.0, "spread_hip": 5.0, "spread_ads": 0.02, "recoil": Vector2(4.2, 0.7),
		"ads_time": 0.38, "ads_fov": 15.0, "range_m": 900.0, "falloff_start": 300.0, "muzzle_velocity": 920.0,
		"penetration": 0.65, "noise_radius": 120.0, "sound": "sniper", "unlock_level": 8},
	"lmg_6": {"display_name": "LMG-6 Apoio", "kind": "lmg", "damage": 34.0, "headshot_mult": 2.0, "rpm": 640.0,
		"mag_size": 100, "reserve": 200, "reload_time": 5.2, "spread_hip": 3.8, "spread_ads": 0.3, "recoil": Vector2(0.7, 0.42),
		"ads_time": 0.42, "ads_fov": 58.0, "range_m": 500.0, "falloff_start": 60.0, "muzzle_velocity": 840.0,
		"penetration": 0.4, "noise_radius": 95.0, "sound": "lmg", "unlock_level": 6},
	"pistol_p9": {"display_name": "P9 Serviço", "kind": "pistol", "damage": 27.0, "headshot_mult": 2.2, "rpm": 420.0, "automatic": false,
		"mag_size": 17, "reserve": 68, "reload_time": 1.6, "spread_hip": 1.5, "spread_ads": 0.3, "recoil": Vector2(1.5, 0.45),
		"ads_time": 0.14, "ads_fov": 64.0, "range_m": 120.0, "falloff_start": 15.0, "muzzle_velocity": 370.0,
		"penetration": 0.1, "noise_radius": 55.0, "sound": "pistol"},
	# Fora de all(): vêm sempre com o jogador.
	"frag": {"display_name": "Granada F2", "kind": "grenade", "damage": 150.0, "automatic": false, "mag_size": 1, "reserve": 2, "range_m": 8.5, "noise_radius": 110.0, "sound": "explosion"},
	"knife": {"display_name": "Faca tática", "kind": "knife", "damage": 65.0, "automatic": false, "mag_size": 0, "reserve": 0, "range_m": 1.9, "noise_radius": 4.0, "sound": "knife"},
}

const ATTACHMENTS := {
	"holo": {"slot": "optic", "name": "Mira holográfica", "desc": "Retículo luminoso, mira um pouco mais lenta.", "ads_time": 1.06, "ads_fov": 0.94},
	"scope": {"slot": "optic", "name": "Luneta 4x", "desc": "Ampliação para longa distância; mira mais lenta.", "ads_time": 1.35, "set_ads_fov": 24.0, "spread_ads": 0.7},
	"scope_long": {"slot": "optic", "name": "Luneta 8x", "desc": "Ampliação máxima.", "set_ads_fov": 11.0, "ads_time": 1.08},
	"suppressor": {"slot": "muzzle", "name": "Supressor", "desc": "Abafa o tiro; alcance menor.", "noise": 0.28, "falloff": 0.82, "recoil": 0.92, "ads_time": 1.06, "suppressed": true},
	"compensator": {"slot": "muzzle", "name": "Compensador", "desc": "Menos subida do cano, tiro mais barulhento.", "recoil": 0.82, "noise": 1.15},
	"foregrip": {"slot": "grip", "name": "Empunhadura vertical", "desc": "Menos recuo lateral e melhor tiro sem mirar.", "recoil_side": 0.65, "recoil": 0.93, "spread_hip": 0.85},
	"light": {"slot": "light", "name": "Lanterna tática", "desc": "Facho mais forte e longo que o da lanterna de peito."},
}
const SLOTS := {"optic": "Mira", "muzzle": "Boca do cano", "grip": "Empunhadura", "light": "Lanterna"}
const FITS := {
	"ar_m7": ["holo", "scope", "suppressor", "compensator", "foregrip", "light"],
	"smg_k5": ["holo", "suppressor", "compensator", "foregrip", "light"],
	"sg_12": ["holo", "light"],
	"sr_90": ["scope", "scope_long", "suppressor", "light"],
	"lmg_6": ["holo", "scope", "foregrip", "light"],
	"pistol_p9": ["holo", "suppressor", "light"],
}
## Sem isto a arma não serve: o fuzil de precisão não tem miras abertas.
const FACTORY := {"sr_90": {"optic": "scope_long"}}

static var _sheets := {}


static func all() -> Array[WeaponData]:
	var list: Array[WeaponData] = []
	for id in ORDER:
		list.append(get_weapon(id))
	return list


## A ficha de fábrica. Id desconhecido devolve o fuzil, para um perfil antigo não travar o jogo.
static func get_weapon(id: String) -> WeaponData:
	if not SHEETS.has(id):
		push_warning("arma desconhecida: " + id)
		id = "ar_m7"
	if not _sheets.has(id):
		var data := WeaponData.new()
		data.id = id
		data.model = id
		for key: String in SHEETS[id]:
			data.set(key, SHEETS[id][key])
		_sheets[id] = data
	return _sheets[id]


## Encaixe -> [{id, name, desc}] do que serve na arma.
static func attachments_for(id: String) -> Dictionary:
	var result := {}
	for piece: String in FITS.get(id, []):
		var info: Dictionary = ATTACHMENTS[piece]
		if not result.has(info.slot):
			result[info.slot] = []
		result[info.slot].append({"id": piece, "name": info.name, "desc": info.desc})
	return result


## O que o jogador montou, já sem peças que não cabem.
static func equipped_attachments(id: String) -> Dictionary:
	var result: Dictionary = FACTORY.get(id, {}).duplicate()
	var saved: Variant = Profile.data.loadout.attachments.get(id, {})
	if saved is Dictionary:
		for slot: String in saved:
			var piece: String = str(saved[slot])
			if piece in FITS.get(id, []) and ATTACHMENTS[piece].slot == slot:
				result[slot] = piece
	return result


## A ficha com os acessórios aplicados (uma cópia).
static func with_attachments(id: String, pieces: Dictionary) -> WeaponData:
	var data: WeaponData = get_weapon(id).duplicate()
	for slot: String in pieces:
		if not ATTACHMENTS.has(pieces[slot]):
			continue
		var change: Dictionary = ATTACHMENTS[pieces[slot]]
		data.ads_time *= change.get("ads_time", 1.0)
		data.ads_fov = change.get("set_ads_fov", data.ads_fov * change.get("ads_fov", 1.0))
		data.spread_ads *= change.get("spread_ads", 1.0)
		data.spread_hip *= change.get("spread_hip", 1.0)
		data.noise_radius *= change.get("noise", 1.0)
		data.falloff_start *= change.get("falloff", 1.0)
		data.recoil.x *= change.get("recoil", 1.0)
		data.recoil.y *= change.get("recoil_side", change.get("recoil", 1.0))
		data.suppressed = data.suppressed or change.get("suppressed", false)
	return data


## Modelo para o mundo (bots, vitrine do menu). camo: índice de Profile.data.look.camo.
static func make_model(id: String, pieces := {}, camo := 0) -> Node3D:
	return WeaponModels.build(id, pieces, camo, false)
