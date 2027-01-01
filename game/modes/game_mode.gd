class_name GameMode
extends Node
## Base dos modos. Game chama begin(config) com mapa e jogador já na árvore.

var config := {}


func begin(new_config: Dictionary) -> void:
	config = new_config
