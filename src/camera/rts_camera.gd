class_name RtsCamera
extends Camera3D
## Follows a CameraRig smoothly, adds drift after a flick, shake, and orbiting for the menu.

const DRIFT := 5.0  ## How quickly a flick dies out.

var rig := CameraRig.new()  ## Where the player wants to look.
var data: MapData
var orbit := 0.0  ## Radians per second, for the menu.

var _shown := CameraRig.new()
var _drift := Vector2.ZERO
var _trauma := 0.0
var _noise := FastNoiseLite.new()
var _clock := 0.0


func _ready() -> void:
	fov = CameraRig.FOV
	near = 1.0
	far = 4200.0
	_noise.frequency = 1.0


func frame(map: MapData, at: Vector3, yaw: float, distance: float) -> void:
	data = map
	rig.limit = map.play
	rig.focus = map.on_ground(at)
	rig.yaw = yaw
	rig.distance = distance
	rig.tilt = 0.0
	_drift = Vector2.ZERO
	_copy(1.0)


func focus_point() -> Vector3:
	return _shown.focus


func distance() -> float:
	return _shown.distance


func jump_to(at: Vector3) -> void:
	_drift = Vector2.ZERO
	rig.focus = data.on_ground(at.clamp(Vector3(-rig.limit, -1000, -rig.limit), Vector3(rig.limit, 1000, rig.limit)))


func drag(from: Vector2, to: Vector2) -> void:
	_drift = Vector2.ZERO
	rig.pan(from, to)


## Keep sliding after the finger leaves the screen. Velocity is in pixels per second.
func flick(velocity: Vector2) -> void:
	if velocity.length() > 260.0:
		_drift = velocity.limit_length(3600.0)


func stop_drift() -> void:
	_drift = Vector2.ZERO


## Move by screen directions, faster when far away.
func glide(direction: Vector2, delta: float) -> void:
	var step := Vector3(direction.x, 0, direction.y).rotated(Vector3.UP, rig.yaw) * rig.distance * 0.95 * delta
	_drift = Vector2.ZERO
	rig.focus.x = clampf(rig.focus.x + step.x, -rig.limit, rig.limit)
	rig.focus.z = clampf(rig.focus.z + step.z, -rig.limit, rig.limit)


func add_shake(at: Vector3, strength: float) -> void:
	var gap := at.distance_to(_shown.focus) + _shown.distance * 0.4
	_trauma = minf(_trauma + strength * 0.34 * clampf(1.0 - gap / 330.0, 0.0, 1.0), 0.85)


func _process(delta: float) -> void:
	if data == null:
		return
	rig.screen = get_viewport().get_visible_rect().size
	_clock += delta
	if _drift != Vector2.ZERO:
		var middle := rig.screen * 0.5
		rig.pan(middle, middle + _drift * delta)
		_drift *= exp(-DRIFT * delta)
		if _drift.length() < 12.0:
			_drift = Vector2.ZERO
	if orbit != 0.0:
		rig.yaw = wrapf(rig.yaw + orbit * delta, -PI, PI)
	rig.focus.y = lerpf(rig.focus.y, data.height(rig.focus.x, rig.focus.z), 1.0 - exp(-delta * 6.0))
	_copy(1.0 - exp(-delta * 20.0))
	_trauma = maxf(_trauma - delta * 1.5, 0.0)


func _copy(weight: float) -> void:
	_shown.focus = _shown.focus.lerp(rig.focus, weight)
	_shown.yaw = lerp_angle(_shown.yaw, rig.yaw, weight)
	_shown.distance = lerpf(_shown.distance, rig.distance, weight)
	_shown.tilt = lerpf(_shown.tilt, rig.tilt, weight)
	var place := _shown.transform()
	if data:
		place.origin.y = maxf(place.origin.y, data.height(place.origin.x, place.origin.z) + 8.0)
	if _trauma > 0.0:
		var power := _trauma * _trauma
		var kick := Vector3(_noise.get_noise_2d(_clock * 26.0, 0), _noise.get_noise_2d(_clock * 26.0, 50), _noise.get_noise_2d(_clock * 26.0, 90))
		place.origin += place.basis * kick * power * (2.0 + _shown.distance * 0.022)
		place.basis = place.basis.rotated(place.basis.z.normalized(), kick.x * power * 0.03)
	global_transform = place
