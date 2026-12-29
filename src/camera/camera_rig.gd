class_name CameraRig
extends RefCounted
## Camera arithmetic without a scene: where the view stands, and gestures that keep the ground under the fingers.

const NEAREST := 48.0
const FARTHEST := 620.0
const FOV := 38.0
const LOW := 0.62  ## Pitch when close, in radians.
const HIGH := 1.05  ## Pitch when far away.

var screen := Vector2(1280, 720)
var focus := Vector3.ZERO
var yaw := 0.0
var distance := 190.0
var tilt := 0.0  ## Added to the pitch by the player.
var limit := 768.0


func pitch() -> float:
	var t := inverse_lerp(log(NEAREST), log(FARTHEST), log(distance))
	return clampf(lerpf(LOW, HIGH, t) + tilt, 0.32, 1.5)


func basis() -> Basis:
	return Basis.from_euler(Vector3(-pitch(), yaw, 0))


func transform() -> Transform3D:
	var b := basis()
	return Transform3D(b, focus + b.z * distance)


func ray(at: Vector2) -> Vector3:
	var tall := tan(deg_to_rad(FOV) * 0.5)
	var x := (at.x / screen.x * 2.0 - 1.0) * tall * screen.x / screen.y
	var y := (1.0 - at.y / screen.y * 2.0) * tall
	return (basis() * Vector3(x, y, -1.0)).normalized()


## Point under a screen position, on the level plane through the focus.
func ground(at: Vector2) -> Vector3:
	var way := ray(at)
	var from := transform().origin
	way.y = minf(way.y, -0.06)
	return from + way * ((focus.y - from.y) / way.y)


func project(point: Vector3) -> Vector2:
	var local := transform().affine_inverse() * point
	var tall := tan(deg_to_rad(FOV) * 0.5)
	var x := local.x / -local.z / tall * screen.y / screen.x
	var y := local.y / -local.z / tall
	return Vector2((x + 1.0) * 0.5 * screen.x, (1.0 - y) * 0.5 * screen.y)


func pan(from: Vector2, to: Vector2) -> void:
	_shift(ground(from) - ground(to))


## A factor above one brings the ground closer.
func zoom(at: Vector2, factor: float) -> void:
	var before := ground(at)
	distance = clampf(distance / factor, NEAREST, FARTHEST)
	_shift(before - ground(at))


## Positive angles turn the picture clockwise on the screen, like two fingers would.
func turn(at: Vector2, angle: float) -> void:
	var before := ground(at)
	yaw = wrapf(yaw + angle, -PI, PI)
	_shift(before - ground(at))


func _shift(by: Vector3) -> void:
	focus.x = clampf(focus.x + by.x, -limit, limit)
	focus.z = clampf(focus.z + by.z, -limit, limit)
