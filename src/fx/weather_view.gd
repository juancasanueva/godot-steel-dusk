class_name WeatherView
extends Node3D
## Shows and sounds the weather of a battle: light, rain, snow, lightning, wind.

var flashes := true  ## The player can turn lightning flashes off.
var quality := 2

var _battle: Battle
var _dusk: Dusk
var _camera: Camera3D
var _distance: Callable  ## How far the camera is from the ground it looks at.
var _audio: AudioBank
var _rain := Downpour.new()
var _snow := Downpour.new()
var _thunder: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func setup(battle: Battle, dusk: Dusk, camera: Camera3D, distance: Callable, audio: AudioBank) -> void:
	_battle = battle
	_dusk = dusk
	_camera = camera
	_distance = distance
	_audio = audio
	_rain.setup("rain")
	_snow.setup("snow")
	add_child(_rain)
	add_child(_snow)
	battle.weather.struck.connect(_strike)


func _exit_tree() -> void:
	if not is_instance_valid(_audio):
		return
	for sound: String in ["rain", "wind"]:
		_audio.loop(sound, 0.0, 10.0, -60.0)


func _process(delta: float) -> void:
	var weather := _battle.weather
	var away: float = _distance.call()
	_dusk.follow(weather, delta, away)
	var look := _dusk.look
	for pair: Array in [[_rain, weather.rain], [_snow, weather.snow]]:
		pair[0].set_quality(quality)
		pair[0].fall(pair[1], look.gale, delta, _camera.global_transform, away)
	_battle.fx.blow(look.gale)
	_battle.world.wind = 0.9 + look.gale * 1.5
	_battle.world.tint_names(look.air, look.cover)
	_audio.loop("rain", weather.rain, delta, -13.0)
	_audio.loop("wind", clampf(look.gale * 0.9 + weather.snow * 0.15, 0.0, 1.0), delta, -12.0)
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i].wait -= delta
		if _thunder[i].wait <= 0.0:
			_audio.at("thunder", _thunder[i].at, 6.0)
			_thunder.remove_at(i)


## Lightning somewhere around the middle of the view. It is only a sight: nothing on the map is hurt.
func _strike() -> void:
	var ray := -_camera.global_basis.z
	var focus := _camera.global_position + ray * float(_distance.call())
	var at := focus + Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU) * _rng.randf_range(50.0, 320.0)
	var data := _battle.data
	at.x = clampf(at.x, -data.play, data.play)
	at.z = clampf(at.z, -data.play, data.play)
	at = data.on_ground(at)
	var id := data.building_at(at)
	if id > 0 and not _battle.world.damage.collapsed.has(id):
		at.y = data.building_value(id, MapData.Building.GROUND) + data.building_value(id, MapData.Building.TOP)
	_thunder.append({"at": at, "wait": 0.25 + at.distance_to(focus) / 260.0})
	if not flashes:
		return
	_dusk.flash = 1.0
	var bolt := Bolt.new()
	add_child(bolt)
	bolt.strike(at, _camera.global_position, _rng)
	_battle.fx.flash(at + Vector3.UP * 4.0, 9.0, 0.4)
	_battle.fx.sparks(at, 14, 16.0, Color(0.8, 0.88, 1.0))
