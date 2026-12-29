extends TestCase
## Fingers in, camera and command events out.

var events: Array = []


func gestures() -> TouchGestures:
	var g := TouchGestures.new()
	g.tapped.connect(func(at: Vector2) -> void: events.append(["tap", at]))
	g.double_tapped.connect(func(at: Vector2) -> void: events.append(["double", at]))
	g.panned.connect(func(from: Vector2, to: Vector2) -> void: events.append(["pan", from, to]))
	g.pinched.connect(func(centre: Vector2, factor: float) -> void: events.append(["pinch", centre, factor]))
	g.twisted.connect(func(centre: Vector2, angle: float) -> void: events.append(["twist", centre, angle]))
	g.held.connect(func(at: Vector2) -> void: events.append(["held", at]))
	g.box_changed.connect(func(from: Vector2, to: Vector2) -> void: events.append(["box", from, to]))
	g.box_finished.connect(func(from: Vector2, to: Vector2) -> void: events.append(["boxed", from, to]))
	return g


func kinds() -> Array:
	return events.map(func(e: Array) -> String: return e[0])


func total(kind: String) -> float:
	var sum := 1.0 if kind == "pinch" else 0.0
	for e: Array in events:
		if e[0] == kind:
			sum = sum * e[2] if kind == "pinch" else sum + e[2]
	return sum


func test_short_touch_is_a_tap_and_two_are_a_double_tap() -> void:
	var g := gestures()
	g.press(0, Vector2(100, 100), 0.0)
	g.lift(0, Vector2(103, 101), 0.1)
	equal(events, [["tap", Vector2(103, 101)]])
	g.press(0, Vector2(105, 100), 0.25)
	g.lift(0, Vector2(105, 100), 0.33)
	equal(kinds(), ["tap", "double"])


func test_slow_second_tap_is_not_a_double_tap() -> void:
	var g := gestures()
	for start: float in [0.0, 1.0]:
		g.press(0, Vector2(100, 100), start)
		g.lift(0, Vector2(100, 100), start + 0.1)
	equal(kinds(), ["tap", "tap"])


func test_one_finger_drag_moves_the_camera_and_never_taps() -> void:
	var g := gestures()
	g.press(0, Vector2(100, 100), 0.0)
	g.drag(0, Vector2(104, 100))
	equal(events, [], "small jitter is ignored")
	g.drag(0, Vector2(140, 100))
	g.drag(0, Vector2(180, 120))
	g.lift(0, Vector2(180, 120), 0.2)
	equal(kinds(), ["pan", "pan"])
	equal(events[-1], ["pan", Vector2(140, 100), Vector2(180, 120)])


func test_two_finger_pinch_zooms() -> void:
	var g := gestures()
	g.press(0, Vector2(100, 100), 0.0)
	g.press(1, Vector2(200, 100), 0.05)
	for step in 10:
		g.drag(0, Vector2(100 - (step + 1) * 5, 100))
		g.drag(1, Vector2(200 + (step + 1) * 5, 100))
	near(total("pinch"), 2.0, 0.12, "zoom factor")
	near(total("twist"), 0.0, 0.001, "no rotation")
	check(not kinds().has("tap"), "no tap")


func test_two_finger_twist_rotates() -> void:
	var g := gestures()
	var centre := Vector2(300, 300)
	g.press(0, centre + Vector2.LEFT * 80, 0.0)
	g.press(1, centre + Vector2.RIGHT * 80, 0.0)
	for step in 30:
		var arm := Vector2.RIGHT.rotated(deg_to_rad((step + 1) * 1.5)) * 80
		g.drag(0, centre - arm)
		g.drag(1, centre + arm)
	near(rad_to_deg(total("twist")), 45.0, 6.0, "angle")
	near(total("pinch"), 1.0, 0.02, "no zoom")


func test_two_fingers_can_rotate_and_zoom_at_once() -> void:
	var g := gestures()
	g.press(0, Vector2(220, 300), 0.0)
	g.press(1, Vector2(380, 300), 0.0)
	for step in 30:
		var arm := Vector2.RIGHT.rotated(deg_to_rad((step + 1) * 1.5)) * (80 + step * 3)
		g.drag(0, Vector2(300, 300) - arm)
		g.drag(1, Vector2(300, 300) + arm)
	check(total("twist") > 0.6 and total("pinch") > 1.8, "twist %s pinch %s" % [total("twist"), total("pinch")])


func test_lifting_one_of_two_fingers_goes_on_moving_without_a_jump() -> void:
	var g := gestures()
	g.press(0, Vector2(100, 100), 0.0)
	g.press(1, Vector2(300, 100), 0.0)
	g.lift(0, Vector2(100, 100), 0.4)
	g.drag(1, Vector2(310, 100))
	g.lift(1, Vector2(310, 100), 0.6)
	equal(events, [["pan", Vector2(300, 100), Vector2(310, 100)]])


func test_holding_then_dragging_draws_a_selection_box() -> void:
	var g := gestures()
	g.press(0, Vector2(100, 100), 0.0)
	g.tick(0.2)
	equal(events, [])
	g.tick(0.5)
	equal(events, [["held", Vector2(100, 100)]])
	g.drag(0, Vector2(200, 220))
	g.lift(0, Vector2(200, 220), 0.9)
	equal(kinds(), ["held", "box", "boxed"])
	equal(events[-1], ["boxed", Vector2(100, 100), Vector2(200, 220)])


# --- Camera rig -------------------------------------------------------------

func rig() -> CameraRig:
	var r := CameraRig.new()
	r.screen = Vector2(1280, 720)
	r.focus = Vector3(20, 0, -10)
	r.distance = 180.0
	r.yaw = 0.4
	return r


func same(a: Vector3, b: Vector3, what: String) -> void:
	check(a.distance_to(b) < 0.25, "%s: %s and %s" % [what, a, b])


func test_screen_centre_looks_at_the_focus() -> void:
	var r := rig()
	same(r.ground(Vector2(640, 360)), r.focus, "centre")


func test_dragging_keeps_the_ground_under_the_finger() -> void:
	var r := rig()
	var grabbed := r.ground(Vector2(400, 300))
	r.pan(Vector2(400, 300), Vector2(620, 410))
	same(r.ground(Vector2(620, 410)), grabbed, "after panning")


func test_zooming_keeps_the_point_between_the_fingers() -> void:
	var r := rig()
	var point := r.ground(Vector2(900, 500))
	r.zoom(Vector2(900, 500), 1.7)
	check(r.distance < 180.0, "spreading fingers comes closer: %s" % r.distance)
	same(r.ground(Vector2(900, 500)), point, "after zooming")


func test_twisting_turns_the_map_with_the_fingers() -> void:
	var r := rig()
	var centre := Vector2(500, 300)
	var point := r.ground(centre)
	var other := r.ground(centre + Vector2(60, 0))
	r.turn(centre, deg_to_rad(30))
	same(r.ground(centre), point, "the centre stays")
	var seen := r.project(other) - centre
	near(rad_to_deg(seen.angle()), 30.0, 12.0, "the map follows the fingers")


func test_zoom_and_position_stay_in_bounds() -> void:
	var r := rig()
	r.zoom(Vector2(640, 360), 1000.0)
	near(r.distance, CameraRig.NEAREST)
	r.zoom(Vector2(640, 360), 0.0001)
	near(r.distance, CameraRig.FARTHEST)
	for i in 100:
		r.pan(Vector2(0, 0), Vector2(900, 500))
	check(absf(r.focus.x) <= r.limit and absf(r.focus.z) <= r.limit, "stays on the map: %s" % r.focus)
