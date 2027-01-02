class_name BotTraits
extends RefCounted
## Temperamento e habilidade. A personalidade muda o que o bot prefere fazer; a dificuldade, o quanto ele acerta.

## aggression: avança; caution: abriga-se; flank: dá a volta; grenade: gosta de granada;
## tempo: pressa; patience: demora a desistir; range: distância preferida; aim, react: multiplicadores de erro e reação.
const PERSONALITIES := {
	"aggressive": {"aggression": 0.9, "caution": 0.2, "flank": 0.35, "grenade": 0.45, "tempo": 1.18,
		"patience": 0.6, "range": 11.0, "aim": 1.05, "react": 0.92, "burst": 1.3, "kinds": ["smg", "shotgun", "rifle"]},
	"cautious": {"aggression": 0.25, "caution": 0.9, "flank": 0.2, "grenade": 0.4, "tempo": 0.88,
		"patience": 1.4, "range": 26.0, "aim": 0.95, "react": 1.08, "burst": 0.8, "kinds": ["rifle"]},
	"flanker": {"aggression": 0.6, "caution": 0.45, "flank": 0.95, "grenade": 0.3, "tempo": 1.12,
		"patience": 1.0, "range": 14.0, "aim": 1.0, "react": 0.96, "burst": 1.0, "kinds": ["smg", "rifle"]},
	"marksman": {"aggression": 0.15, "caution": 0.75, "flank": 0.1, "grenade": 0.1, "tempo": 0.82,
		"patience": 1.7, "range": 45.0, "aim": 0.68, "react": 1.15, "burst": 0.45, "kinds": ["sniper", "rifle"]},
	"rookie": {"aggression": 0.4, "caution": 0.55, "flank": 0.15, "grenade": 0.15, "tempo": 0.95,
		"patience": 0.6, "range": 18.0, "aim": 1.45, "react": 1.35, "burst": 1.5, "kinds": ["rifle", "smg"]},
	"veteran": {"aggression": 0.6, "caution": 0.65, "flank": 0.55, "grenade": 0.55, "tempo": 1.05,
		"patience": 1.2, "range": 20.0, "aim": 0.8, "react": 0.85, "burst": 0.9, "kinds": ["rifle"]},
	"suppressor": {"aggression": 0.45, "caution": 0.5, "flank": 0.05, "grenade": 0.2, "tempo": 0.85,
		"patience": 1.3, "range": 24.0, "aim": 1.15, "react": 1.05, "burst": 2.2, "kinds": ["lmg", "rifle"]},
}
const ALIASES := {"agressivo": "aggressive", "cauteloso": "cautious", "flanqueador": "flanker", "atirador": "marksman",
	"novato": "rookie", "veterano": "veteran", "supressor": "suppressor", "heavy": "suppressor", "pesado": "suppressor"}

## Erros em graus; reação e convergência em segundos. shooters: quantos podem atirar no jogador ao mesmo tempo.
const DIFFICULTY := [
	{"react": 0.62, "error": 8.0, "floor": 1.9, "settle": 1.25, "turn": 200.0, "notice": 0.6, "hearing": 0.75, "damage": 0.45, "shooters": 2, "health": 90.0, "team_delay": 1.9},
	{"react": 0.44, "error": 5.6, "floor": 1.15, "settle": 0.85, "turn": 260.0, "notice": 0.85, "hearing": 0.9, "damage": 0.65, "shooters": 3, "health": 100.0, "team_delay": 1.4},
	{"react": 0.32, "error": 4.0, "floor": 0.72, "settle": 0.6, "turn": 320.0, "notice": 1.05, "hearing": 1.0, "damage": 0.85, "shooters": 4, "health": 100.0, "team_delay": 1.0},
	{"react": 0.24, "error": 3.0, "floor": 0.48, "settle": 0.45, "turn": 380.0, "notice": 1.3, "hearing": 1.15, "damage": 1.0, "shooters": 6, "health": 110.0, "team_delay": 0.75},
]


static func resolve(id: String, difficulty: int) -> Dictionary:
	id = ALIASES.get(id, id)
	if not PERSONALITIES.has(id):
		id = _pick(difficulty)
	var skill: Dictionary = DIFFICULTY[difficulty]
	var traits: Dictionary = PERSONALITIES[id].duplicate()
	traits.id = id
	# Ninguém é igual a ninguém: cada bot desvia um pouco do seu tipo.
	for key: String in ["aggression", "caution", "flank", "grenade", "tempo", "patience", "range", "aim", "react"]:
		traits[key] *= randf_range(0.88, 1.12)
	traits.react = skill.react * traits.react
	traits.error = skill.error * traits.aim
	traits.floor = skill.floor * traits.aim
	for key: String in ["settle", "turn", "notice", "hearing", "damage", "shooters", "health", "team_delay"]:
		traits[key] = skill[key]
	return traits


static func _pick(difficulty: int) -> String:
	var weights := {"aggressive": 2.0, "cautious": 2.0, "flanker": 1.5, "marksman": 0.8, "suppressor": 0.8,
		"rookie": [4.0, 1.5, 0.4, 0.0][difficulty], "veteran": [0.2, 0.8, 1.8, 3.0][difficulty]}
	var total := 0.0
	for id: String in weights:
		total += weights[id]
	var roll := randf() * total
	for id: String in weights:
		roll -= weights[id]
		if roll <= 0.0:
			return id
	return "cautious"
