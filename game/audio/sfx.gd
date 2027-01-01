extends Node
func play(_id: String, _volume_db := 0.0, _pitch := 1.0) -> void: pass
func play_at(_id: String, _position: Vector3, _volume_db := 0.0, _pitch := 1.0) -> void: pass
func footstep(_position: Vector3, _surface: String, _loud: bool) -> void: pass
func shot(_weapon: WeaponData, _position: Vector3, _is_player: bool) -> void: pass
func music(_id: String) -> void: pass
func ambience(_id: String) -> void: pass
func ui(_id: String) -> void: pass
