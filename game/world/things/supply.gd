class_name Supply
extends StaticBody3D
## Caixa de munição ou kit médico. Esvazia e volta depois de um tempo.

const WAIT := 45.0

var data := {}
var _mesh: MeshInstance3D
var _ready_at := 0.0
var _clock := 0.0


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	add_to_group("supplies")
	set_meta("kind", data.kind)
	add_child(Things.box_shape(Vector3(0.8, 0.5, 0.5), Vector3(0, 0.25, 0)))
	_mesh = Things.dressed("ammo_box" if data.kind == "ammo" else "medkit")
	add_child(_mesh)


func _process(delta: float) -> void:
	_clock += delta
	if not _mesh.visible and _clock >= _ready_at:
		_mesh.visible = true


func prompt() -> String:
	if not _mesh.visible:
		return ""
	return "Pegar munição" if data.kind == "ammo" else "Usar kit médico"


func interact(who: Node) -> void:
	if not _mesh.visible:
		return
	var used: bool = who.has_method("resupply") and who.resupply(data.kind)
	if not used:
		if who.is_in_group("player"):
			Events.message.emit("Munição completa." if data.kind == "ammo" else "Você não está ferido.", 1.6)
		return
	Sfx.play_at("reload_in" if data.kind == "ammo" else "jump", global_position)
	_mesh.visible = false
	_ready_at = _clock + WAIT
