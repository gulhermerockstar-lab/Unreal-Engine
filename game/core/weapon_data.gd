class_name WeaponData
extends Resource
## Ficha de uma arma. O catálogo fica em weapons/catalog.gd.

@export var id := ""
@export var display_name := ""
@export_enum("rifle", "smg", "shotgun", "sniper", "pistol", "lmg") var kind := "rifle"
@export var damage := 30.0
@export var headshot_mult := 2.2
@export var rpm := 650.0
@export var automatic := true
@export var mag_size := 30
@export var reserve := 120
@export var reload_time := 2.4
@export var pellets := 1
## Abertura do tiro em graus: sem mirar, mirando.
@export var spread_hip := 2.2
@export var spread_ads := 0.25
@export var recoil := Vector2(0.9, 0.35)
@export var ads_time := 0.22
@export var ads_fov := 55.0
@export var range_m := 300.0
@export var falloff_start := 40.0
@export var muzzle_velocity := 800.0
@export var penetration := 0.2
@export var noise_radius := 70.0
@export var suppressed := false
@export var unlock_level := 1
## Nome do modelo em assets/models e dos sons em audio.
@export var model := ""
@export var sound := "rifle"
