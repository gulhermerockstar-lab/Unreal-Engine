extends Node
## Som do jogo: barramentos, vozes 3D com oclusão, ecos conforme o lugar, chuva, música.

const VOICES := 30
const BUSES := {"Sfx": "vol_sfx", "Music": "vol_music", "Ambient": "vol_ambient", "Ui": "vol_ui"}
const SHOT_DB := {"rifle": 3.0, "smg": 1.0, "shotgun": 5.0, "sniper": 6.0, "pistol": 1.0, "lmg": 4.0, "suppressed": -9.0}
const STEP_DB := {"metal": -7.0, "gravel": -8.0, "water": -7.0}
## Alcance de cada som, em metros; o resto fica no padrão.
const REACH := {"explosion": 260.0, "shot": 150.0, "tail": 200.0, "step": 24.0, "impact": 38.0, "casing": 9.0, "door": 34.0, "metal_clang": 55.0, "glass_break": 46.0, "wood_break": 40.0, "reload": 20.0, "whiz": 14.0}

## Onde o ouvinte está: "out", "room" ou "hall".
var place := "out"
var roofed := 0.0
var _groups := {}
var _last := {}
var _warned := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _born: PackedInt64Array = []
var _flat: Array[AudioStreamPlayer] = []
var _next_flat := 0
var _ui: AudioStreamPlayer
var _tracks: Array[AudioStreamPlayer] = []
var _track := 0
var _music_id := ""
var _beds := {}
var _weather := ""
var _sense := 0.0
var _heart: AudioStreamPlayer
var _low := 0.0
var _deaf := 0.0
var _reverb: AudioEffectReverb
var _muffle: AudioEffectLowPassFilter
var _rays := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_buses()
	_index()
	for i in VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.bus = "World"
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		voice.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		voice.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(voice)
		_voices.append(voice)
		_born.append(0)
	for i in 10:
		_flat.append(_player("Sfx", Node.PROCESS_MODE_PAUSABLE))
	_ui = _player("Ui", Node.PROCESS_MODE_ALWAYS)
	_ui.max_polyphony = 4
	_heart = _player("Sfx", Node.PROCESS_MODE_PAUSABLE)
	for i in 2:
		_tracks.append(_player("Music", Node.PROCESS_MODE_ALWAYS))
	for id: String in ["rain", "rain_roof", "wind", "hum", "drips"]:
		var bed := _player("Ambient", Node.PROCESS_MODE_ALWAYS)
		bed.stream = _pick("amb_" + id)
		_loop(bed.stream)
		bed.volume_db = -80.0
		_beds[id] = bed
	Events.settings_changed.connect(func(key: String) -> void:
		if key.begins_with("vol_"):
			_volumes())
	Events.player_vitals.connect(func(health: float, most: float, _s: float) -> void:
		_low = clampf(1.0 - health / (most * 0.4), 0.0, 1.0) if health > 0.0 else 0.0)
	Events.explosion.connect(func(at: Vector3, radius: float) -> void:
		var near := clampf(1.25 - _ear().distance_to(at) / (radius * 1.6), 0.0, 1.0)
		_deaf = maxf(_deaf, near))
	Events.shot_fired.connect(_whiz)
	_volumes()


func _player(bus: String, mode: Node.ProcessMode) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.bus = bus
	node.process_mode = mode
	add_child(node)
	return node


func _make_buses() -> void:
	for bus: String in ["Sfx", "Music", "Ambient", "Ui", "World"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	AudioServer.set_bus_send(AudioServer.get_bus_index("World"), "Sfx")
	_reverb = AudioEffectReverb.new()
	_reverb.wet = 0.06
	AudioServer.add_bus_effect(AudioServer.get_bus_index("World"), _reverb)
	_muffle = AudioEffectLowPassFilter.new()
	_muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Sfx"), _muffle)
	var limit := AudioEffectHardLimiter.new()
	limit.ceiling_db = -0.6
	AudioServer.add_bus_effect(0, limit)


func _volumes() -> void:
	AudioServer.set_bus_volume_db(0, _db(Settings.value("vol_master")))
	for bus: String in BUSES:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), _db(Settings.value(BUSES[bus])))


## O controle deslizante segue o ouvido: metade parece metade.
static func _db(value: float) -> float:
	return linear_to_db(maxf(0.0001, value * value))


## nome -> variações, pela lista de arquivos do pacote.
func _index() -> void:
	for file in ResourceLoader.list_directory("res://assets/audio"):
		if file.get_extension() not in ["wav", "ogg"]:
			continue
		var base := file.get_basename()
		var tail := base.get_slice("_", base.get_slice_count("_") - 1)
		if tail.is_valid_int():
			base = base.trim_suffix("_" + tail)
		if not _groups.has(base):
			_groups[base] = []
		_groups[base].append("res://assets/audio/" + file)


func has(id: String) -> bool:
	return _groups.has(id)


## Uma variação diferente da anterior.
func _pick(id: String) -> AudioStream:
	if not _groups.has(id):
		if not _warned.has(id):
			_warned[id] = true
			push_warning("som não encontrado: " + id)
		return null
	var list: Array = _groups[id]
	var i := randi() % list.size()
	if list.size() > 1 and i == _last.get(id, -1):
		i = (i + 1) % list.size()
	_last[id] = i
	if list[i] is String:
		list[i] = load(list[i])
	return list[i]


func _loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD


# --- Uso ---

func play(id: String, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := _pick(id)
	if stream == null:
		return
	var node := _flat[_next_flat]
	_next_flat = (_next_flat + 1) % _flat.size()
	node.stream = stream
	node.volume_db = volume_db
	node.pitch_scale = pitch * randf_range(0.97, 1.03)
	node.play()


func play_at(id: String, position: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var reach := 45.0
	for key: String in REACH:
		if id.begins_with(key):
			reach = REACH[key]
			break
	var distance := _ear().distance_to(position)
	if id == "explosion" and distance > 70.0:
		_later("explosion_far", position, volume_db, pitch, 420.0, distance / 340.0)
		return
	if distance < reach:
		_emit(id, position, volume_db, pitch, reach)


func footstep(position: Vector3, surface: String, loud: bool) -> void:
	var id := "step_" + surface
	if not has(id):
		id = "step_concrete"
	var mine := _ear().distance_to(position) < 2.2
	var db: float = STEP_DB.get(surface, -9.0) + (4.0 if loud else 0.0) - (5.0 if mine else 0.0)
	_emit(id, position, db, randf_range(0.93, 1.07), 30.0 if loud else 16.0)


func shot(weapon: WeaponData, position: Vector3, is_player: bool) -> void:
	var kind := "suppressed" if weapon.suppressed else weapon.sound
	if not has("shot_" + kind):
		kind = "rifle"
	var db: float = SHOT_DB.get(kind, 2.0)
	if is_player:
		play("shot_" + kind, db - 5.0)
		play("tail_%s_%s" % [place, kind], db - (8.0 if place != "out" else 10.0))
		return
	var distance := _ear().distance_to(position)
	if distance > 55.0:
		# De longe só chega o estrondo, e atrasado.
		_later("far_" + kind, position, db + 2.0, randf_range(0.95, 1.05), 380.0, distance / 340.0)
	else:
		_emit("shot_" + kind, position, db, randf_range(0.96, 1.04), 150.0)
		if distance > 12.0 and randf() < 0.5:
			_emit("tail_%s_%s" % [place, kind], position, db - 7.0, 1.0, 200.0)


func ui(id: String) -> void:
	var stream := _pick("ui_" + id)
	if stream:
		_ui.stream = stream
		_ui.play()


## "menu", "tension", "combat", "victory", "defeat" ou "" para silenciar.
func music(id: String) -> void:
	if id == _music_id:
		return
	_music_id = id
	var old := _tracks[_track]
	if old.playing:
		var out := create_tween()
		out.tween_property(old, "volume_db", -60.0, 1.8)
		out.tween_callback(old.stop)
	if id == "":
		return
	_track = 1 - _track
	var fresh := _tracks[_track]
	fresh.stream = _pick("music_" + id)
	if fresh.stream == null:
		return
	if id in ["menu", "tension", "combat"]:
		_loop(fresh.stream)
	fresh.volume_db = -40.0
	fresh.play()
	create_tween().tween_property(fresh, "volume_db", 0.0 if id in ["menu", "victory", "defeat"] else -7.0, 1.4)


## "rain", "wind", "interior" ou "" para nada.
func ambience(id: String) -> void:
	_weather = id
	for key: String in _beds:
		var bed: AudioStreamPlayer = _beds[key]
		if id != "" and not bed.playing and bed.stream:
			bed.play(randf() * maxf(0.0, bed.stream.get_length() - 1.0))


# --- Vozes ---

func _ear() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	return camera.global_position if camera else Vector3.ZERO


func _later(id: String, position: Vector3, db: float, pitch: float, reach: float, seconds: float) -> void:
	get_tree().create_timer(minf(seconds, 1.5), false).timeout.connect(_emit.bind(id, position, db, pitch, reach))


func _emit(id: String, position: Vector3, db: float, pitch: float, reach: float) -> void:
	var stream := _pick(id)
	if stream == null:
		return
	var best := 0
	var now := Time.get_ticks_msec()
	for i in VOICES:
		if not _voices[i].playing:
			best = i
			break
		if _born[i] < _born[best]:
			best = i
	var voice := _voices[best]
	_born[best] = now
	voice.stream = stream
	voice.global_position = position
	voice.max_distance = reach
	voice.unit_size = 5.0 if reach < 60.0 else 14.0
	voice.pitch_scale = pitch * randf_range(0.97, 1.03)
	var blocked := _blocked(position)
	voice.volume_db = db - blocked * 7.0
	voice.attenuation_filter_cutoff_hz = lerpf(9000.0, 900.0, blocked)
	voice.attenuation_filter_db = lerpf(-12.0, -26.0, blocked)
	voice.play()


## Parede no caminho abafa o agudo.
func _blocked(position: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null or _rays > 10 or not Engine.is_in_physics_frame() and OS.has_feature("web"):
		return 0.0
	var ear := camera.global_position
	if ear.distance_to(position) < 2.0:
		return 0.0
	_rays += 1
	var space := camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ear, position + Vector3.UP * 0.25, Layers.WORLD)
	var hit := space.intersect_ray(query)
	return 1.0 if hit and hit.position.distance_to(position) > 1.0 else 0.0


func _whiz(shooter: Node, _weapon: WeaponData, origin: Vector3, end: Vector3) -> void:
	if shooter == Game.player or not is_instance_valid(Game.player):
		return
	var ear := _ear()
	var near := Geometry3D.get_closest_point_to_segment(ear, origin, end)
	var gap := near.distance_to(ear)
	if gap < 3.0 and near.distance_to(origin) > 4.0 and near.distance_to(end) > 0.5:
		_emit("whiz", near, 2.0 - gap * 2.0, randf_range(0.9, 1.15), 14.0)


func _process(delta: float) -> void:
	_rays = 0
	_sense -= delta
	if _sense <= 0.0:
		_sense = 0.3
		_feel_place()
	_deaf = maxf(0.0, _deaf - delta * 0.35)
	_muffle.cutoff_hz = lerpf(_muffle.cutoff_hz, lerpf(20000.0, 700.0, clampf(_deaf * 1.3, 0.0, 1.0)), 0.3)
	if _low > 0.15 and not get_tree().paused:
		if not _heart.playing:
			_heart.stream = _pick("heartbeat")
			_heart.volume_db = linear_to_db(_low) - 4.0
			_heart.play()
	_mix_beds(delta)


func _feel_place() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or Game.state in [Game.State.BOOT, Game.State.LOADING]:
		return
	var space := camera.get_world_3d().direct_space_state
	var at := camera.global_position
	var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 30.0, Layers.WORLD))
	var total := 0.0
	for i in 6:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + dir * 30.0, Layers.WORLD))
		total += at.distance_to(hit.position) if hit else 30.0
	var wide := total / 6.0
	var high: float = up.position.y - at.y if up else 30.0
	place = "out" if not up and wide > 5.0 else ("room" if high < 4.0 and wide < 11.0 else ("hall" if up else "out"))
	roofed = 1.0 if up else 0.0
	_reverb.room_size = {"out": 0.35, "room": 0.42, "hall": 0.86}[place]
	_reverb.wet = {"out": 0.04, "room": 0.13, "hall": 0.24}[place]
	_reverb.damping = 0.55


func _mix_beds(delta: float) -> void:
	var goal := {"rain": 0.0, "rain_roof": 0.0, "wind": 0.0, "hum": 0.0, "drips": 0.0}
	if _weather == "rain":
		goal.rain = lerpf(0.75, 0.22, roofed)
		goal.rain_roof = roofed * (0.75 if place == "hall" else 0.3)
		goal.wind = lerpf(0.35, 0.12, roofed)
		goal.drips = roofed * 0.4
		goal.hum = roofed * 0.16
	elif _weather == "wind":
		goal.wind = lerpf(0.8, 0.25, roofed)
		goal.hum = roofed * 0.15
	elif _weather == "interior":
		goal.hum = 0.4
		goal.drips = 0.4
	for key: String in _beds:
		var bed: AudioStreamPlayer = _beds[key]
		if bed.playing:
			var level := move_toward(db_to_linear(bed.volume_db), goal[key], delta * 0.5)
			bed.volume_db = linear_to_db(maxf(level, 0.0001))
			if _weather == "" and level < 0.001:
				bed.stop()
