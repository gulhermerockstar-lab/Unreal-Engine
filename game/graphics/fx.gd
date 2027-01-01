extends Node
func impact(_position: Vector3, _normal: Vector3, _surface: String) -> void: pass
func muzzle(_node: Node3D, _weapon: WeaponData) -> void: pass
func tracer(_from: Vector3, _to: Vector3) -> void: pass
func explosion(_position: Vector3, _radius: float) -> void: pass
func blood(_position: Vector3, _direction: Vector3) -> void: pass
func debris(_position: Vector3, _surface: String, _amount: int) -> void: pass
func warmup(_parent: Node) -> void: pass
