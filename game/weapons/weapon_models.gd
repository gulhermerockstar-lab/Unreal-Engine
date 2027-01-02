class_name WeaponModels
extends RefCounted
## Monta uma arma com acessórios. Devolve um Node3D com as peças móveis pelo nome e os marcadores de MARKS.
## "Eye" é onde o olho fica ao mirar.

const MODELS := {
	"ar_m7": preload("res://weapons/models/ar_m7.gd"), "smg_k5": preload("res://weapons/models/smg_k5.gd"),
	"sg_12": preload("res://weapons/models/sg_12.gd"), "sr_90": preload("res://weapons/models/sr_90.gd"),
	"lmg_6": preload("res://weapons/models/lmg_6.gd"), "pistol_p9": preload("res://weapons/models/pistol_p9.gd"),
}
const Gear := preload("res://weapons/models/gear.gd")
const PLACE := {"optic": "Optic", "muzzle": "Tip", "grip": "Under", "light": "Light"}
const LONGER := {"suppressor": 0.172, "compensator": 0.056}

static var _cache := {}


static func build(id: String, pieces: Dictionary, camo: int, fp: bool) -> Node3D:
	if id in ["frag", "knife"]:
		var tool := _gear("grenade" if id == "frag" else "knife")
		WeaponMaterials.dress(tool, 0, fp)
		return tool
	var script: GDScript = MODELS.get(id, MODELS.ar_m7)
	if not _cache.has(id):
		_cache[id] = script.new().make()
	var model: Node3D = (_cache[id] as Node3D).duplicate()
	var marks: Dictionary = script.get_script_constant_map().MARKS
	for mark: String in marks:
		_marker(model, mark, marks[mark])
	var eye: Vector3 = marks.Sight
	for slot: String in PLACE:
		var piece: String = pieces.get(slot, "")
		if piece == "":
			continue
		var gear := _gear("light_under" if piece == "light" and id == "pistol_p9" else piece)
		gear.name = slot
		var carrier: Node3D = model
		gear.position = marks[PLACE[slot]]
		# Na pistola, a mira anda com o ferrolho.
		if id == "pistol_p9" and slot == "optic" and model.has_node("slide"):
			carrier = model.get_node("slide")
			gear.position -= carrier.position
		carrier.add_child(gear)
		match slot:
			"optic":
				eye = marks.Optic + Gear.EYE[piece]
				_show(model, "irons", false)
			"muzzle":
				_show(model, "brake", false)
				model.get_node("Muzzle").position = marks.Tip + Vector3(0, 0, -LONGER[piece])
			"light":
				_marker(model, "Lamp", marks.Light + Vector3(0, -0.006, -0.06))
	_show(model, "irons_folded", pieces.get("optic", "") != "")
	_marker(model, "Eye", eye)
	WeaponMaterials.dress(model, camo, fp)
	return model


static func _gear(piece: String) -> Node3D:
	if not _cache.has(piece):
		var maker: Object = Gear.new()
		maker.piece = piece
		_cache[piece] = maker.make()
	return (_cache[piece] as Node3D).duplicate()


static func _show(model: Node3D, part: String, on: bool) -> void:
	if model.has_node(part):
		(model.get_node(part) as Node3D).visible = on


static func _marker(model: Node3D, mark: String, at: Vector3) -> void:
	var node := Marker3D.new()
	node.name = mark
	node.position = at
	model.add_child(node)
