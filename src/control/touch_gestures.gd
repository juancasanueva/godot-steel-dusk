class_name TouchGestures
extends RefCounted
## Turns raw touches into map gestures: one finger moves, two fingers zoom and rotate, tap acts, hold and drag draws a box.

signal tapped(at: Vector2)
signal double_tapped(at: Vector2)
signal panned(from: Vector2, to: Vector2)
signal pinched(centre: Vector2, factor: float)
signal twisted(centre: Vector2, angle: float)
signal held(at: Vector2)
signal box_changed(from: Vector2, to: Vector2)
signal box_finished(from: Vector2, to: Vector2)
signal box_cancelled

enum State { IDLE, PENDING, PAN, TWO, HELD, BOX }

const SLOP := 14.0
const HOLD_TIME := 0.34
const DOUBLE_TIME := 0.32
const DOUBLE_REACH := 46.0
const TWIST_START := 0.07  ## Radians before a two-finger gesture counts as a rotation.
const PINCH_START := 0.05  ## Relative change before it counts as a zoom.

var state := State.IDLE

var _fingers := {}  ## Index to position.
var _start := Vector2.ZERO
var _last := Vector2.ZERO
var _since := 0.0
var _tap_time := -10.0
var _tap_at := Vector2.ZERO
var _arm := Vector2.ZERO
var _centre := Vector2.ZERO
var _twist := 0.0
var _pinch := 0.0
var _twisting := false
var _pinching := false


func press(index: int, at: Vector2, time: float) -> void:
	if _fingers.size() >= 2:
		return
	_fingers[index] = at
	if _fingers.size() == 1:
		state = State.PENDING
		_start = at
		_last = at
		_since = time
	else:
		if state == State.BOX:
			box_cancelled.emit()
		state = State.TWO
		_tap_time = -10.0
		_twisting = false
		_pinching = false
		_twist = 0.0
		_pinch = 0.0
		_measure()


func drag(index: int, at: Vector2) -> void:
	if not _fingers.has(index):
		return
	_fingers[index] = at
	match state:
		State.PENDING:
			if at.distance_to(_start) > SLOP:
				state = State.PAN
				panned.emit(_last, at)
				_last = at
		State.PAN:
			panned.emit(_last, at)
			_last = at
		State.HELD, State.BOX:
			if state == State.BOX or at.distance_to(_start) > SLOP:
				state = State.BOX
				_last = at
				box_changed.emit(_start, at)
		State.TWO:
			_drag_two()


func lift(index: int, at: Vector2, time: float) -> void:
	if not _fingers.erase(index):
		return
	match state:
		State.PENDING:
			if time - _tap_time < DOUBLE_TIME and at.distance_to(_tap_at) < DOUBLE_REACH:
				_tap_time = -10.0
				double_tapped.emit(at)
			else:
				_tap_time = time
				_tap_at = at
				tapped.emit(at)
		State.BOX:
			box_finished.emit(_start, at)
		State.TWO:
			state = State.PAN
			_last = _fingers.values()[0]
			return
	state = State.IDLE


func cancel() -> void:
	if state == State.BOX:
		box_cancelled.emit()
	_fingers.clear()
	state = State.IDLE


## Call every frame so that a resting finger turns into a hold.
func tick(time: float) -> void:
	if state == State.PENDING and time - _since > HOLD_TIME:
		state = State.HELD
		held.emit(_start)


func _measure() -> void:
	var points: Array = _fingers.values()
	_arm = points[1] - points[0]
	_centre = (points[0] + points[1]) * 0.5


func _drag_two() -> void:
	var before_arm := _arm
	var before_centre := _centre
	_measure()
	if before_arm.length() < 1.0 or _arm.length() < 1.0:
		return
	if _centre.distance_to(before_centre) > 0.01:
		panned.emit(before_centre, _centre)
	var angle := before_arm.angle_to(_arm)
	var factor := _arm.length() / before_arm.length()
	_twist += angle
	_pinch += log(factor)
	_twisting = _twisting or absf(_twist) > TWIST_START
	_pinching = _pinching or absf(_pinch) > PINCH_START
	if _pinching:
		pinched.emit(_centre, factor)
	if _twisting:
		twisted.emit(_centre, angle)
