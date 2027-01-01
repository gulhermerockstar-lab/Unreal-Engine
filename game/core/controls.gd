extends Node
func look_delta() -> Vector2: return Vector2.ZERO
func move_vector() -> Vector2: return Vector2.ZERO
func vibrate(_weak: float, _strong: float, _seconds: float) -> void: pass
func is_touch() -> bool: return false
func aim_assist_strength() -> float: return 0.0
func capture(_on: bool) -> void: pass
