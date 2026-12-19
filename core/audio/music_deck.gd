## One playing music track: a set of looping layers that start together and
## fade in or out as one. Owned and created by [code]AudioManager[/code];
## nothing else should need it.
##
## A track (see "music" in [code]data/audio.json[/code]) is several layer
## files of different lengths in whole bars at a shared tempo. Every layer
## starts on a random bar of its own loop - so the combination is different
## each session - and because all offsets are whole bars the layers stay in
## time with each other. Crossfading = fading one deck out while a new deck
## fades in.
class_name MusicDeck
extends Node

## Gain used for "silent" while fading (linear_to_db(0) would be -inf).
const SILENT_GAIN: float = 0.0001

## The track id this deck plays (a key of "tracks" in data/audio.json).
var track_id: String = ""

## Linear 0..1 master gain of the whole deck; the fades tween this.
var gain: float = SILENT_GAIN:
	set(value):
		gain = maxf(value, SILENT_GAIN)
		_apply_gain()

var _players: Array[AudioStreamPlayer] = []
## Each layer's own volume from the data file (dB).
var _layer_volumes: PackedFloat32Array = PackedFloat32Array()
var _fade_tween: Tween


## Builds one player per layer of [param track] (its data dictionary).
## [param folder] is where the layer files live, [param bus] the mixer bus.
## Layers whose file is missing are skipped with a warning.
func setup(id: String, track: Dictionary, folder: String, bus: StringName) -> void:
	track_id = id
	name = "Music_" + id
	process_mode = Node.PROCESS_MODE_ALWAYS
	for layer: Variant in track.get("layers", []):
		var layer_data: Dictionary = layer
		var path: String = folder + String(layer_data.get("file", ""))
		if not ResourceLoader.exists(path):
			push_warning("MusicDeck: missing music layer %s" % path)
			continue
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.stream = load(path)
		player.bus = bus
		add_child(player)
		_players.append(player)
		_layer_volumes.append(float(layer_data.get("volume_db", 0.0)))
	_apply_gain()


## Starts every layer at a random whole bar of its loop. [param bar_seconds]
## is the length of one bar at the track's tempo.
func start(bar_seconds: float, rng: RandomNumberGenerator) -> void:
	for player: AudioStreamPlayer in _players:
		var bars: int = maxi(1, roundi(player.stream.get_length() / bar_seconds))
		player.play(rng.randi_range(0, bars - 1) * bar_seconds)


## Fades the deck's gain to [param target] over [param seconds]. When
## [param free_after] is true the deck stops and frees itself at the end.
func fade_to(target: float, seconds: float, free_after: bool = false) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "gain", target, maxf(seconds, 0.01))
	if free_after:
		_fade_tween.tween_callback(queue_free)


## Stops every layer at once (used on quit).
func stop() -> void:
	for player: AudioStreamPlayer in _players:
		player.stop()


func _apply_gain() -> void:
	var gain_db: float = linear_to_db(gain)
	for i: int in _players.size():
		_players[i].volume_db = _layer_volumes[i] + gain_db
