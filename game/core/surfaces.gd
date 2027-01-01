class_name Surfaces
extends RefCounted
## Material de uma superfície para passos, impactos e marcas.
## O corpo de colisão traz set_meta("surface", "concrete").

const KINDS: Array[String] = ["concrete", "metal", "wood", "dirt", "grass", "glass", "water", "gravel", "flesh", "plaster"]

static func of(body: Object) -> String:
	if body == null or not is_instance_valid(body):
		return "concrete"
	if body.has_meta("surface"):
		return body.get_meta("surface")
	if body is Node and (body as Node).is_in_group("combatants"):
		return "flesh"
	return "concrete"
