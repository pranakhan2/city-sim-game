## The quiet background soundscape of the current scene (breeze and birds in
## the city, room tone and a clock at home...). Owned and created by
## [code]AudioManager[/code], which calls [method set_soundscape] when the
## scene changes; nothing else needs it.
##
## Procedural at run time: a soundscape (see "ambience" in
## [code]data/audio.json[/code]) is a couple of continuous beds plus "events" -
## short one-shots (a bird, a run of clock ticks) scattered at random
## intervals and pitches - so it never repeats, from a handful of tiny files.
## In the city the distant-town bed grows with the city level, and a soft
## car pass plays when a car drives by the spot the camera looks at (read
## from the city's [AmbientLife] through its public positions, found by its
## group [constant AMBIENT_LIFE_GROUP]).
##
## Everything plays on the "Ambience" bus with plain one-shot players,
## which behave the same on every platform including the web. Beds are not
## engine loops: each bed file is seamless end-to-start and is played pass
## after pass, each new pass crossfading in over the end of the last one.
## (Measured on the web build, engine loops restart from where they were
## first started and only after a main-thread round trip, which leaves a
## gap; a crossfade hides any timing wobble.)
class_name AmbiencePlayer
extends Node

## Group the city's AmbientLife node joins (see city/ambient/ambient_life.gd).
const AMBIENT_LIFE_GROUP: StringName = &"ambient_life"

## Gain used for "silent" while fading (linear_to_db(0) would be -inf).
const SILENT_GAIN: float = 0.0001
## Players for the scattered one-shots.
const EVENT_POOL_SIZE: int = 6
## Highest city level the hum scaling needs (when the data omits it).
const DEFAULT_LEVEL_FOR_MAX: int = 10
## Ignore cars further than this many reference distances (far too quiet).
const MAX_CAMERA_DISTANCE_FACTOR: float = 4.0
## Seconds each new pass of a bed overlaps the end of the previous one.
const BED_CROSSFADE_SECONDS: float = 1.5

## Emitted when a one-shot starts (tests and the debug panel).
signal event_played(file: String)

## The soundscape id playing ("" = none).
var soundscape_id: String = ""

var _settings: Dictionary = {}
var _folder: String = ""
var _bus: StringName = &"Master"
var _silent: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _streams: Dictionary = {}

## Current beds: {"data": Dictionary, "players": [A, B], "current": int,
## "xfade": PackedFloat32Array (per player 0..1), "next_in": seconds until
## the next pass starts}.
var _beds: Array[Dictionary] = []
## Beds fading out from the previous soundscape.
var _old_beds: Array[AudioStreamPlayer] = []
var _bed_gain: float = SILENT_GAIN
var _fade_tween: Tween

var _event_players: Array[AudioStreamPlayer] = []
var _next_event_player: int = 0
## Per event: seconds until it fires again.
var _event_timers: PackedFloat32Array = PackedFloat32Array()
## Per event: index of the next file for "alternate" events.
var _event_turns: PackedInt32Array = PackedInt32Array()

var _traffic_check_left: float = 0.0
var _last_car_msec: int = -1000000
var _cars_near_before: int = 0


## [param settings] is the "ambience" table, [param bus] the mixer bus.
## With [param silent] (no audio device: tests, servers) everything is
## tracked but no player starts.
func setup(settings: Dictionary, bus: StringName, silent: bool) -> void:
	name = "Ambience"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings = settings
	_folder = String(settings.get("folder", "res://core/audio/ambience/"))
	_bus = bus
	_silent = silent
	_rng.randomize()
	for i: int in EVENT_POOL_SIZE:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_event_players.append(player)


## The soundscape id for scene [param scene_path] ("" if it has none).
func soundscape_for_scene(scene_path: String) -> String:
	return String(_settings.get("scene_soundscapes", {}).get(scene_path, ""))


## Crossfades to soundscape [param id] ("" fades to silence).
func set_soundscape(id: String) -> void:
	if id == soundscape_id:
		return
	soundscape_id = id
	var fade: float = float(_settings.get("fade_seconds", 2.0))
	for bed: Dictionary in _beds:
		for player: AudioStreamPlayer in bed["players"]:
			_fade_out_and_free(player, fade)
	_beds.clear()
	var scape: Dictionary = _soundscape()
	_event_timers.clear()
	_event_turns.clear()
	for event: Variant in scape.get("events", []):
		_event_timers.append(_random_interval(event))
		_event_turns.append(0)
	_traffic_check_left = 0.0
	_cars_near_before = 0
	_bed_gain = SILENT_GAIN
	for bed_data: Variant in scape.get("beds", []):
		var bed: Dictionary = _make_bed(bed_data)
		if not bed.is_empty():
			_beds.append(bed)
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_method(_set_bed_gain, SILENT_GAIN, 1.0, maxf(fade, 0.01))


## Stops every player at once (used on quit).
func stop() -> void:
	for bed: Dictionary in _beds:
		for player: AudioStreamPlayer in bed["players"]:
			player.stop()
	for player: AudioStreamPlayer in _old_beds:
		player.stop()
	for player: AudioStreamPlayer in _event_players:
		player.stop()


## Re-reads the city level for beds that follow it.
func refresh_levels() -> void:
	_apply_bed_volumes()


func _process(delta: float) -> void:
	if soundscape_id.is_empty():
		return
	var events: Array = _soundscape().get("events", [])
	for i: int in mini(events.size(), _event_timers.size()):
		_event_timers[i] -= delta
		if _event_timers[i] <= 0.0:
			_event_timers[i] = _random_interval(events[i])
			_play_event_run(events[i], i)
	_update_beds(delta)
	_update_traffic(delta)


# --- Beds --------------------------------------------------------------------------------

func _soundscape() -> Dictionary:
	return _settings.get("soundscapes", {}).get(soundscape_id, {})


## Two players for a bed (alternating passes); the first pass starts at a
## random point so revisits do not sound identical. Empty if the file is missing.
func _make_bed(bed_data: Dictionary) -> Dictionary:
	var stream: AudioStream = _stream(String(bed_data.get("file", "")))
	if stream == null:
		return {}
	var players: Array[AudioStreamPlayer] = []
	for i: int in 2:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = stream
		player.bus = _bus
		player.volume_db = linear_to_db(SILENT_GAIN)
		add_child(player)
		players.append(player)
	var length: float = stream.get_length()
	var offset: float = _rng.randf() * maxf(0.0, length - BED_CROSSFADE_SECONDS * 2.0)
	var bed: Dictionary = {"data": bed_data, "players": players, "current": 0,
		"xfade": PackedFloat32Array([1.0, SILENT_GAIN]), "next_in": length - offset - BED_CROSSFADE_SECONDS}
	if not _silent:
		players[0].play(offset)
	return bed


## Starts each bed's next pass a little before the current one ends.
func _update_beds(delta: float) -> void:
	for bed: Dictionary in _beds:
		bed["next_in"] = float(bed["next_in"]) - delta
		if float(bed["next_in"]) > 0.0:
			continue
		var players: Array[AudioStreamPlayer] = bed["players"]
		var old_index: int = int(bed["current"])
		var next_index: int = 1 - old_index
		bed["current"] = next_index
		bed["next_in"] = players[next_index].stream.get_length() - BED_CROSSFADE_SECONDS
		if not _silent:
			players[next_index].play()
		var tween: Tween = create_tween().set_parallel()
		tween.tween_method(_set_bed_xfade.bind(bed, next_index), SILENT_GAIN, 1.0, BED_CROSSFADE_SECONDS)
		tween.tween_method(_set_bed_xfade.bind(bed, old_index), 1.0, SILENT_GAIN, BED_CROSSFADE_SECONDS)


func _set_bed_xfade(value: float, bed: Dictionary, index: int) -> void:
	var xfade: PackedFloat32Array = bed["xfade"]
	xfade[index] = maxf(value, SILENT_GAIN)
	bed["xfade"] = xfade
	_apply_bed_volume(bed)


func _set_bed_gain(value: float) -> void:
	_bed_gain = maxf(value, SILENT_GAIN)
	_apply_bed_volumes()


func _apply_bed_volumes() -> void:
	for bed: Dictionary in _beds:
		_apply_bed_volume(bed)


func _apply_bed_volume(bed: Dictionary) -> void:
	var base_db: float = _bed_volume_db(bed["data"]) + linear_to_db(_bed_gain)
	var players: Array[AudioStreamPlayer] = bed["players"]
	var xfade: PackedFloat32Array = bed["xfade"]
	for i: int in players.size():
		players[i].volume_db = base_db + linear_to_db(xfade[i])


## A bed's volume: fixed, or between volume_db_min and volume_db_max by city level.
func _bed_volume_db(bed_data: Dictionary) -> float:
	if bed_data.has("volume_db"):
		return float(bed_data["volume_db"])
	var level_for_max: int = maxi(2, int(bed_data.get("level_for_max", DEFAULT_LEVEL_FOR_MAX)))
	var share: float = clampf(float(GameState.city_level - 1) / float(level_for_max - 1), 0.0, 1.0)
	return lerpf(float(bed_data.get("volume_db_min", -40.0)), float(bed_data.get("volume_db_max", -30.0)), share)


func _fade_out_and_free(player: AudioStreamPlayer, seconds: float) -> void:
	_old_beds.append(player)
	var tween: Tween = create_tween()
	tween.tween_property(player, "volume_db", linear_to_db(SILENT_GAIN), maxf(seconds, 0.01))
	tween.tween_callback(func() -> void:
		_old_beds.erase(player)
		player.queue_free())


# --- Events ------------------------------------------------------------------------------

func _random_interval(event: Dictionary) -> float:
	var interval: Array = event.get("interval", [10.0, 20.0])
	return _rng.randf_range(float(interval[0]), float(interval[1]))


## Plays one "run" of an event: e.g. a bird's 1-3 chirps or 6-12 clock ticks.
func _play_event_run(event: Dictionary, event_index: int) -> void:
	var run: Array = event.get("run", [1, 1])
	var count: int = _rng.randi_range(int(run[0]), int(run[1]))
	var gap: float = float(event.get("run_gap", 0.5))
	for n: int in count:
		var file: String = _pick_event_file(event, event_index)
		if n == 0:
			_play_one_shot(file, float(event.get("volume_db", -20.0)), float(event.get("pitch_variance", 0.0)))
		else:
			get_tree().create_timer(gap * n, true).timeout.connect(_play_one_shot.bind(file,
				float(event.get("volume_db", -20.0)), float(event.get("pitch_variance", 0.0)), soundscape_id))


func _pick_event_file(event: Dictionary, event_index: int) -> String:
	var files: Array = event.get("files", [])
	if files.is_empty():
		return ""
	if bool(event.get("alternate", false)):
		var turn: int = _event_turns[event_index]
		_event_turns[event_index] = turn + 1
		return String(files[turn % files.size()])
	return String(files[_rng.randi() % files.size()])


## Plays [param file] once. [param for_soundscape] (when set) drops it if
## the soundscape changed since it was scheduled.
func _play_one_shot(file: String, volume_db: float, pitch_variance: float, for_soundscape: String = "") -> void:
	if not for_soundscape.is_empty() and for_soundscape != soundscape_id:
		return
	var stream: AudioStream = _stream(file)
	if stream == null:
		return
	var player: AudioStreamPlayer = _event_players[_next_event_player]
	_next_event_player = (_next_event_player + 1) % _event_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_variance, pitch_variance)
	if not _silent:
		player.play()
	event_played.emit(file)


# --- Traffic ------------------------------------------------------------------------------

## A car pass when the number of cars near the camera's focus goes up.
func _update_traffic(delta: float) -> void:
	var traffic: Dictionary = _soundscape().get("traffic", {})
	if traffic.is_empty():
		return
	_traffic_check_left -= delta
	if _traffic_check_left > 0.0:
		return
	_traffic_check_left = float(traffic.get("check_interval", 0.25))
	var life: Node = get_tree().get_first_node_in_group(AMBIENT_LIFE_GROUP)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if life == null or camera == null or not life.has_method(&"get_car_positions"):
		return
	var focus: Vector3 = _camera_focus(camera)
	var radius: float = float(traffic.get("radius", 5.0))
	var near: int = 0
	for position: Vector3 in life.call(&"get_car_positions"):
		if Vector2(position.x - focus.x, position.z - focus.z).length() <= radius:
			near += 1
	var arrived: bool = near > _cars_near_before
	_cars_near_before = near
	var min_interval_msec: int = int(float(traffic.get("min_interval", 2.5)) * 1000.0)
	if not arrived or Time.get_ticks_msec() - _last_car_msec < min_interval_msec:
		return
	var reference: float = float(traffic.get("reference_distance", 14.0))
	var distance: float = camera.global_position.distance_to(focus)
	if distance > reference * MAX_CAMERA_DISTANCE_FACTOR:
		return
	_last_car_msec = Time.get_ticks_msec()
	# Quieter as the camera pulls back (inverse distance, never louder than set).
	var attenuation_db: float = -linear_to_db(maxf(1.0, distance / reference))
	_play_one_shot(String(traffic.get("file", "")), float(traffic.get("volume_db", -20.0)) + attenuation_db,
		float(traffic.get("pitch_variance", 0.0)))


## Where the camera's view centre meets the ground (y = 0).
static func _camera_focus(camera: Camera3D) -> Vector3:
	var forward: Vector3 = -camera.global_transform.basis.z
	if absf(forward.y) < 0.01:
		return camera.global_position
	var along: float = -camera.global_position.y / forward.y
	return camera.global_position + forward * maxf(along, 0.0)


func _stream(file: String) -> AudioStream:
	if file.is_empty():
		return null
	if not _streams.has(file):
		var path: String = _folder + file
		if not ResourceLoader.exists(path):
			push_warning("AmbiencePlayer: missing ambience file %s" % path)
			_streams[file] = null
		else:
			_streams[file] = load(path)
	return _streams[file]
