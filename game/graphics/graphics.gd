extends Node
func profile() -> Dictionary: return {}
func make_environment(_preset: String) -> Node3D: return Node3D.new()
func material(_id: String) -> Material: return StandardMaterial3D.new()
