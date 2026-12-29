class_name AudioBank
extends Node
## Plays pooled sounds. Sounds with several takes are stored as name_1, name_2 and so on.

const FOLDER := "res://assets/audio/"
const VOICES := 28
const GAP := 0.045  ## Seconds before the same sound may start again.

static var _streams := {}

var listener := Callable()  ## Returns the point the player is looking at and the camera distance.

var _voices: Array[AudioStreamPlayer] = []
var _ui: Array[AudioStreamPlayer] = []
var _last := {}
var _music: AudioStreamPlayer
var _loops := {}  ## Sound name to the player that repeats it.


func _ready() -> void:
	if _streams.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			if file.ends_with(".ogg") or file.ends_with(".wav"):
				var take := file.get_basename()
				var family := take.rsplit("_", true, 1)[0] if take[-1].is_valid_int() else take
				if not _streams.has(family):
					_streams[family] = []
				_streams[family].append(load(FOLDER + file))
	for i in VOICES:
		_voices.append(_player("Effects"))
	for i in 5:
		_ui.append(_player("Effects"))
	_music = _player("Music")


func _player(bus: String) -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	node.bus = bus if AudioServer.get_bus_index(bus) >= 0 else "Master"
	add_child(node)
	return node


func _pick(sound: String) -> AudioStream:
	var takes: Array = _streams.get(sound, [])
	return takes[randi() % takes.size()] if not takes.is_empty() else null


## World sound, attenuated by its distance to the camera focus.
func at(sound: String, position: Vector3, volume := 0.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(sound, -1.0) < GAP:
		return
	var stream := _pick(sound)
	if stream == null:
		return
	var loss := 0.0
	if listener.is_valid():
		var ear: Array = listener.call()
		var gap: float = position.distance_to(ear[0]) + ear[1] * 0.45
		loss = -20.0 * log(maxf(gap / 75.0, 1.0)) / log(10.0) * 1.25
	if volume + loss < -34.0:
		return
	_last[sound] = now
	_start(_voices, stream, volume + loss - 3.0, randf_range(0.93, 1.07))


func ui(sound: String, volume := -4.0) -> void:
	var stream := _pick(sound)
	if stream:
		_start(_ui, stream, volume, 1.0)


func _start(pool: Array[AudioStreamPlayer], stream: AudioStream, volume: float, pitch: float) -> void:
	var node: AudioStreamPlayer = pool.pop_front()
	pool.append(node)
	node.stream = stream
	node.volume_db = volume
	node.pitch_scale = pitch
	node.play()


func music(sound: String, volume := -13.0) -> void:
	var stream := _pick(sound)
	if stream == null or _music.stream == stream:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_music.stream = stream
	_music.volume_db = -50.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", volume, 2.5)


## Rumble of the vehicles near the camera. `load_` runs from 0 to 1.
func engines(load_: float, delta: float) -> void:
	var player := loop("engine", load_, delta, -13.0)
	if player:
		player.pitch_scale = lerpf(player.pitch_scale, 0.85 + load_ * 0.35, delta * 2.0)


## Keeps a sound running at a level from 0 to 1 and glides to it. `full` is the volume at level 1.
func loop(sound: String, level: float, delta: float, full: float) -> AudioStreamPlayer:
	if not _loops.has(sound):
		var stream := _pick(sound)
		if stream == null or level <= 0.01:
			return null
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_loops[sound] = _player("Effects")
		_loops[sound].stream = stream
		_loops[sound].volume_db = -60.0
		_loops[sound].play()
	var node: AudioStreamPlayer = _loops[sound]
	node.volume_db = move_toward(node.volume_db, lerpf(full - 31.0, full, clampf(level, 0.0, 1.0)) if level > 0.01 else -60.0, delta * 45.0)
	return node
