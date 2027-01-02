class_name Terminal
extends StaticBody3D
## Alvo de missão: a campanha liga com arm(texto, segundos) e ouve used.

signal used(who: Node)

var data := {}
var armed := ""


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	add_to_group("terminals")
	add_child(Things.box_shape(Vector3(1.0, 0.7, 0.7), Vector3(0, 0.3, 0)))
	var box := Things.box_mesh(Vector3(0.34, 0.06, 0.26), Vector3(0.35, 0.05, 0.15), "metal_painted#5a6345")
	add_child(box)


func prompt() -> String:
	return armed


func interact(who: Node) -> void:
	if armed == "":
		return
	armed = ""
	Sfx.play_at("dry", global_position)
	used.emit(who)
