class_name PlayerControl
extends Node
## Everything the player does on the battlefield: selecting, ordering, calling support and moving the camera.

signal selection_changed
signal mode_changed
signal site_changed
signal hinted(text: String)
signal acted(what: String)  ## "select", "move", "attack", "camera", "support" for the tutorial.
signal pause_requested

const PICK_REACH := 40.0
const CLICK_SLOP := 7.0
const EDGE := 6.0
const TURN := PI / 8  ## One step of turning while setting up.

var battle: Battle
var camera: RtsCamera
var side := "nato"
var selection: Array[Unit] = []
var mode := ""  ## Empty, "attack", or the id of a strike, vehicle or defence waiting for a place.
var site: CapturePoint  ## The flag at which the player is building, or null.
var boxing := false
var box := Rect2()
var edge_scroll := false
var pointer := Vector2.ZERO
var touch_used := false
var groups := VehicleGroups.new()

var _gestures := TouchGestures.new()
var _left_from := Vector2.INF
var _right_from := Vector2.INF
var _middle := false
var _turning := false
var _last_click := -10.0
var _last_click_at := Vector2.ZERO
var _flick := Vector2.ZERO
var _markers: Array[Dictionary] = []
var _preview: MeshInstance3D
var _line: SetupLine
var _area: BuildArea
var _fresh: Unit  ## What fingers have just placed, and can still turn while it is being built.
var _ghost: VehicleView  ## Shows where a click would put the vehicle.
var _ghost_id := ""
var _ghost_wait := 0.0
var _turned := 0.0  ## How far the next vehicle is turned away from the enemy.


func setup(owner_battle: Battle, view: RtsCamera, player_side: String) -> void:
	battle = owner_battle
	camera = view
	side = player_side
	battle.unit_lost.connect(func(unit: Unit, _killer: Unit) -> void: _forget(unit))
	battle.unit_removed.connect(_forget)
	battle.started.connect(_end_setup)
	battle.ended.connect(func(_winner: String) -> void: close_site())
	_gestures.tapped.connect(func(at: Vector2) -> void: act(at))
	_gestures.double_tapped.connect(select_same_type)
	_gestures.panned.connect(_on_panned)
	_gestures.pinched.connect(_on_pinched)
	_gestures.twisted.connect(_on_twisted)
	_gestures.held.connect(_on_held)
	_gestures.box_changed.connect(_on_box)
	_gestures.box_finished.connect(func(from: Vector2, to: Vector2) -> void: _finish_box(from, to, true))
	_gestures.box_cancelled.connect(func() -> void: boxing = false)
	_preview = Fx.make_ring(2, 30.0, UnitCatalog.FACTION_COLOURS[side])
	_preview.visible = false
	battle.add_child(_preview)
	if battle.preparing:
		_line = SetupLine.new()
		_line.setup(battle.data, battle.deployment.line(side), UnitCatalog.FACTION_COLOURS[side])
		battle.add_child(_line)


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


# --- Input ------------------------------------------------------------------

## Buttons and fingers that go up during a pause are never reported, so nothing may stay pressed.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_gestures.cancel()
		boxing = false
		_left_from = Vector2.INF
		_right_from = Vector2.INF
		_middle = false
		_turning = false
		_flick = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if battle == null or battle.over:
		return
	if event is InputEventScreenTouch:
		touch_used = true
		if event.canceled:
			_gestures.cancel()
		elif event.pressed:
			camera.stop_drift()
			_flick = Vector2.ZERO
			_gestures.press(event.index, event.position, _now())
		else:
			var panning := _gestures.state == TouchGestures.State.PAN
			_gestures.lift(event.index, event.position, _now())
			if panning and _gestures.state == TouchGestures.State.IDLE:
				camera.flick(_flick)
	elif event is InputEventScreenDrag:
		_gestures.drag(event.index, event.position)
		_flick = event.velocity
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseButton:
		_mouse_button(event)
	elif event is InputEventMouseMotion:
		_mouse_motion(event)
	elif event is InputEventMagnifyGesture:
		camera.rig.zoom(event.position, event.factor)
		acted.emit("camera")
	elif event is InputEventPanGesture:
		camera.drag(event.position, event.position - event.delta * 14.0)
		acted.emit("camera")
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event)


func _mouse_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_left_from = event.position
			elif _left_from != Vector2.INF:
				if boxing:
					_finish_box(_left_from, event.position, event.shift_pressed)
				elif _now() - _last_click < 0.32 and event.position.distance_to(_last_click_at) < 12.0:
					select_same_type(event.position)
				else:
					act(event.position, event.shift_pressed)
				_last_click = _now()
				_last_click_at = event.position
				_left_from = Vector2.INF
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_right_from = event.position
			else:
				if not _turning and _right_from != Vector2.INF:
					if site:
						close_site()
					elif mode != "":
						set_mode("")
					else:
						order(event.position, event.shift_pressed)
				_turning = false
				_right_from = Vector2.INF
		MOUSE_BUTTON_MIDDLE:
			_middle = event.pressed
		MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				camera.rig.zoom(event.position, 1.13)
				acted.emit("camera")
		MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				camera.rig.zoom(event.position, 1.0 / 1.13)
				acted.emit("camera")


func _mouse_motion(event: InputEventMouseMotion) -> void:
	pointer = event.position
	if _middle:
		camera.drag(event.position - event.relative, event.position)
		acted.emit("camera")
	elif _right_from != Vector2.INF:
		if _turning or event.position.distance_to(_right_from) > CLICK_SLOP:
			_turning = true
			camera.rig.yaw -= event.relative.x * 0.0052
			camera.rig.tilt = clampf(camera.rig.tilt + event.relative.y * 0.004, -0.45, 0.5)
			acted.emit("camera")
	elif _left_from != Vector2.INF and (boxing or event.position.distance_to(_left_from) > CLICK_SLOP):
		_on_box(_left_from, event.position)


func _key(event: InputEventKey) -> void:
	var number := event.physical_keycode - KEY_0
	if number >= 1 and number <= 9:
		if not event.ctrl_pressed and not event.meta_pressed:
			recall(number)
		elif not selection.is_empty():
			groups.put(number, selection)
			hinted.emit(Words.t("Group %d set") % number)
		return
	match event.physical_keycode:
		KEY_R when battle.preparing or site:
			turn(-1.0 if event.shift_pressed else 1.0)
		KEY_DELETE, KEY_BACKSPACE when battle.preparing:
			take_back()
		KEY_F when not battle.preparing:
			set_mode("" if mode == "attack" else "attack")
		KEY_T when battle.mission is ConvoyMission:
			battle.mission.press()
		KEY_X:
			stop()
		KEY_C:
			select_all()
		KEY_SPACE:
			centre_on_selection()
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if site:
				close_site()
			elif mode != "":
				set_mode("")
			elif not selection.is_empty():
				select([])
			else:
				pause_requested.emit()


func _process(delta: float) -> void:
	if battle == null or camera == null:
		return
	_gestures.tick(_now())
	_glide(delta)
	_tick_markers(delta)
	_show_ghost(delta)
	if site and battle.deployment.closed(side, site) != "":
		var why := battle.deployment.closed(side, site)
		close_site()
		_refuse(why)
	var def: Dictionary = UnitCatalog.SUPPORTS.get(mode, {})
	_preview.visible = not def.is_empty() and not touch_used
	if _preview.visible:
		var at := ground(pointer)
		_preview.position = at + Vector3.UP * 1.2
		_preview.scale = Vector3(def.radius, 1, def.radius)
		_preview.set_instance_shader_parameter("colour", UnitCatalog.FACTION_COLOURS[side] if battle.supports.allows(side, mode, at) else UiStyle.MUTED)


func _glide(delta: float) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var way := Vector2.ZERO
	way.x = float(_down(KEY_D) or _down(KEY_RIGHT)) - float(_down(KEY_A) or _down(KEY_LEFT))
	way.y = float(_down(KEY_S) or _down(KEY_DOWN)) - float(_down(KEY_W) or _down(KEY_UP))
	if edge_scroll and way == Vector2.ZERO and not touch_used and DisplayServer.window_is_focused():
		var size := get_viewport().get_visible_rect().size
		way.x = float(pointer.x > size.x - EDGE) - float(pointer.x < EDGE)
		way.y = float(pointer.y > size.y - EDGE) - float(pointer.y < EDGE)
	if way != Vector2.ZERO:
		camera.glide(way.limit_length(1.0), delta)
		acted.emit("camera")
	var spin := float(_down(KEY_E)) - float(_down(KEY_Q))
	if spin != 0.0:
		camera.rig.yaw += spin * delta * 1.7
		acted.emit("camera")


func _down(key: Key) -> bool:
	return Input.is_physical_key_pressed(key)


func _on_panned(from: Vector2, to: Vector2) -> void:
	camera.drag(from, to)
	acted.emit("camera")


func _on_pinched(centre: Vector2, factor: float) -> void:
	camera.rig.zoom(centre, factor)
	acted.emit("camera")


func _on_twisted(centre: Vector2, angle: float) -> void:
	camera.rig.turn(centre, angle)
	acted.emit("camera")


func _on_held(at: Vector2) -> void:
	Input.vibrate_handheld(12)
	var unit := pick(at)
	if unit and unit.faction == side:
		var next := selection.duplicate()
		if next.has(unit):
			next.erase(unit)
		else:
			next.append(unit)
		select(next)


func _on_box(from: Vector2, to: Vector2) -> void:
	boxing = true
	box = Rect2(from, to - from).abs()


func _finish_box(from: Vector2, to: Vector2, add: bool) -> void:
	boxing = false
	var area := Rect2(from, to - from).abs()
	var found: Array[Unit] = []
	for unit in own_units(battle.preparing):
		if not camera.is_position_behind(unit.position) and area.has_point(camera.unproject_position(unit.aim_point())):
			found.append(unit)
	if found.is_empty():
		return
	if add:
		for unit in selection:
			if not found.has(unit):
				found.append(unit)
	select(found)


# --- Selecting --------------------------------------------------------------

## Defences are left out unless asked for, so that nobody orders them about with the rest. A convoy drives by itself.
func own_units(with_defences := false) -> Array[Unit]:
	return battle.units.filter(func(u: Unit) -> bool: return u.faction == side and u.alive and not u.cargo and (with_defences or not u.fixed))


func pick(at: Vector2) -> Unit:
	var best: Unit = null
	var best_gap := INF
	for unit in battle.units:
		if not unit.alive or not unit.spotted or camera.is_position_behind(unit.position) or (unit.faction == side and (unit.cargo or (unit.inert and not battle.preparing))):
			continue
		var centre := camera.unproject_position(unit.aim_point())
		var edge := camera.unproject_position(unit.aim_point() + camera.global_basis.x * unit.def.length * 0.55 * UnitCatalog.SCALE)
		var gap := at.distance_to(centre) - maxf(edge.distance_to(centre), PICK_REACH if touch_used else 20.0)
		if gap < 0.0 and at.distance_to(centre) < best_gap:
			best_gap = at.distance_to(centre)
			best = unit
	return best


func select(units: Array[Unit]) -> void:
	if not units.is_empty():
		close_site()
	for unit in selection:
		if is_instance_valid(unit) and not units.has(unit):
			unit.set_selected(false)
	selection = units
	for unit in selection:
		unit.set_selected(true)
	if not units.is_empty():
		battle.sound.ui("select", -10.0)
		acted.emit("select")
	selection_changed.emit()


func select_all() -> void:
	select(own_units())


func select_same_type(at: Vector2) -> void:
	var unit := pick(at)
	if unit == null or unit.faction != side or UnitCatalog.UNITS.has(mode):
		act(at)
		return
	var view := get_viewport().get_visible_rect()
	select(own_units(true).filter(func(u: Unit) -> bool:
		return u.id == unit.id and not camera.is_position_behind(u.position) and view.has_point(camera.unproject_position(u.position))))


## Selects a group, or goes there when it is selected already.
func recall(number: int) -> void:
	var members := groups.of(number)
	if members.is_empty():
		return
	if UnitCatalog.UNITS.has(mode):
		set_mode("")
	if groups.is_group(number, selection):
		centre_on_selection()
	else:
		select(members)


## Makes the selection this group and returns true. It dissolves the group when nothing else is selected.
func change_group(number: int) -> bool:
	var next := selection
	if groups.is_group(number, selection):
		next = []
	groups.put(number, next)
	return not next.is_empty()


func centre_on_selection() -> void:
	var sum := Vector3.ZERO
	for unit in selection:
		sum += unit.position
	camera.jump_to(sum / selection.size() if not selection.is_empty() else battle.bases[side])


func _forget(unit: Unit) -> void:
	groups.forget(unit)
	if selection.has(unit):
		selection.erase(unit)
		selection_changed.emit()


# --- Ordering ---------------------------------------------------------------

func ground(at: Vector2) -> Vector3:
	var hit := battle.data.raycast(camera.project_ray_origin(at), camera.project_ray_normal(at))
	return hit if hit != Vector3.INF else battle.data.on_ground(camera.rig.ground(at))


func set_mode(next: String) -> void:
	if next != mode:
		_turned = 0.0
	mode = next
	if next != "" and not UnitCatalog.UNITS.has(next):
		close_site()
	mode_changed.emit()


## The one context action behind a tap or a left click.
func act(at: Vector2, extra := false) -> void:
	if UnitCatalog.SUPPORTS.has(mode):
		_call_support(at)
		return
	if UnitCatalog.UNITS.has(mode):
		_place(at)
		return
	if mode == "" and not battle.preparing and _tap_badge(at, extra):
		return
	var unit := pick(at)
	if mode == "" and unit and unit.faction == side:
		if extra:
			var next := selection.duplicate()
			if next.has(unit):
				next.erase(unit)
			else:
				next.append(unit)
			select(next)
		else:
			select([unit])
		return
	if mode == "" and not battle.preparing and _movers().is_empty() and (unit == null or selection.is_empty()) and _tap_ground(ground(at)):
		return
	order(at, extra)


func order(at: Vector2, append := false) -> void:
	if selection.is_empty():
		if mode == "attack":
			set_mode("")
		return
	if battle.preparing:
		_rearrange(at)
		return
	var unit := pick(at)
	if unit and unit.faction != side:
		attack(unit, append)
	else:
		move(ground(at), mode == "attack", append)
	if mode == "attack" and not append:
		set_mode("")


func attack(enemy: Unit, append := false) -> void:
	var able := 0
	for unit in selection:
		if unit.command_attack(enemy, append):
			able += 1
	if able == 0:
		hinted.emit("These vehicles cannot hit aircraft" if enemy.airborne else "These vehicles only hit aircraft")
		battle.sound.ui("denied", -8.0)
		return
	_mark(enemy.position, Color(1.0, 0.35, 0.28), enemy.radius * 2.2)
	battle.sound.ui("order", -9.0)
	acted.emit("attack")


## Everyone gets their own parking place, so a group arrives in formation instead of in a heap.
func move(to: Vector3, attacking := false, append := false) -> void:
	var movers := _movers()
	if movers.is_empty():
		_refuse("Defences cannot move")
		return
	var slots := Array(battle.navigator.formation(to, movers.size(), 12.0))
	movers.sort_custom(func(a: Unit, b: Unit) -> bool: return a.position.distance_squared_to(to) < b.position.distance_squared_to(to))
	for unit: Unit in movers:
		var best := 0
		for i in slots.size():
			if unit.position.distance_squared_to(slots[i]) < unit.position.distance_squared_to(slots[best]):
				best = i
		unit.command_move(slots.pop_at(best), attacking, append)
	_mark(to, Color(1.0, 0.62, 0.25) if attacking else Color(0.45, 1.0, 0.62), 9.0)
	battle.sound.ui("order", -9.0)
	acted.emit("move")


func _movers() -> Array[Unit]:
	return selection.filter(func(unit: Unit) -> bool: return not unit.fixed)


func stop() -> void:
	for unit in selection:
		unit.command_stop()
	set_mode("")


# --- Building at a flag -----------------------------------------------------

## The letter of a flag opens the defences there. Vehicles are sent to flags where nothing can be built.
func _tap_badge(at: Vector2, append: bool) -> bool:
	for point in battle.points:
		var badge := point.position + Vector3.UP * Overlay.BADGE_HEIGHT
		if camera.is_position_behind(badge) or camera.unproject_position(badge).distance_to(at) > (PICK_REACH if touch_used else Overlay.BADGE_SIZE):
			continue
		if battle.deployment.closed(side, point) != "" and not _movers().is_empty():
			if pick(at):
				return false
			move(point.position, false, append)
		else:
			open_site(point)
		return true
	return false


## Without vehicles to send, a tap inside the circle of a flag opens the defences, and one beside the area closes them.
func _tap_ground(at: Vector3) -> bool:
	for point in battle.points:
		if _apart(at, point) < CapturePoint.RADIUS:
			open_site(point)
			return true
	if site == null:
		return false
	if _apart(at, site) > Deployment.FIELD:
		close_site()
	return true


static func _apart(at: Vector3, point: CapturePoint) -> float:
	return Vector2(at.x - point.position.x, at.z - point.position.z).length()


func open_site(point: CapturePoint) -> void:
	var no := battle.deployment.closed(side, point)
	if no != "":
		_refuse(no)
		return
	if site == point:
		return
	close_site()
	select([])
	site = point
	_area = BuildArea.new()
	battle.add_child(_area)
	_area.setup(battle.data, point.position, Deployment.FIELD, UnitCatalog.FACTION_COLOURS[side])
	battle.sound.ui("select", -10.0)
	site_changed.emit()


func close_site() -> void:
	if site == null:
		return
	site = null
	_area.queue_free()
	_area = null
	_fresh = null
	if UnitCatalog.UNITS.has(mode):
		set_mode("")
	site_changed.emit()


# --- Setting up -------------------------------------------------------------

## Arms the pointer with something to buy, or puts it away again.
func choose(id: String) -> void:
	var no := battle.deployment.refusal(id) if mode != id else ""
	if no != "":
		_refuse(no)
		return
	select([])
	set_mode("" if mode == id else id)
	battle.sound.ui("select", -10.0)


func _place(at: Vector2) -> void:
	var id := mode
	var spot := ground(at)
	if site and _apart(spot, site) > Deployment.FIELD:
		close_site()
		return
	var facing := battle.deployment.ahead(side, spot) + _turned
	var fitting := battle.deployment.fit(id, spot, facing, [], Deployment.NUDGE, site)
	var unit := battle.deployment.place(id, fitting, facing, site) if fitting != Vector3.INF else null
	if unit == null:
		_refuse(battle.deployment.problem(id, spot, facing, [], site))
		return
	battle.sound.ui("deploy", -6.0)
	var turned := _turned
	if battle.deployment.refusal(id) != "":
		set_mode("")
	# With a mouse, the next one can be turned before it is placed. Fingers turn the one they have just placed.
	if site:
		_fresh = unit if touch_used else null
	elif touch_used or mode == "":
		select([unit])
	_turned = turned


func _rearrange(at: Vector2) -> void:
	var to := ground(at)
	if battle.deployment.shift(selection, to):
		_mark(to, Color(0.45, 1.0, 0.62), 9.0)
		battle.sound.ui("order", -9.0)
		return
	var no := battle.deployment.obstacle(selection[0].id, to, selection[0].heading, selection)
	_refuse(no if no != "" else "There is no room here")


func turn(steps: float) -> void:
	_turned = wrapf(_turned - TURN * steps, -PI, PI)
	if site:
		if is_instance_valid(_fresh) and _fresh.alive and _fresh.building > 0.0:
			battle.turn(_fresh, -TURN * steps, site)
		return
	for unit in selection:
		battle.deployment.turn(unit, -TURN * steps)


func take_back() -> void:
	var stay: Array[Unit] = []
	for unit: Unit in selection.duplicate():
		if not battle.deployment.take_back(unit):
			stay.append(unit)
	select(stay)
	if not stay.is_empty():
		_refuse("Veterans always come along")


## The whole setup is about to change, so nothing may stay selected or armed.
func rearranged() -> void:
	set_mode("")
	select([])


func _end_setup() -> void:
	if _line:
		_line.queue_free()
		_line = null
	if _ghost:
		_ghost.queue_free()
		_ghost = null


func _show_ghost(delta: float) -> void:
	var shown: bool = (battle.preparing or site != null) and UnitCatalog.UNITS.has(mode) and not touch_used and get_viewport().gui_get_hovered_control() == null
	if _ghost and (not shown or _ghost_id != mode):
		_ghost.queue_free()
		_ghost = null
	if not shown:
		return
	if _ghost == null:
		_ghost = VehicleView.new()
		battle.add_child(_ghost)
		_ghost.setup(mode, UnitCatalog.FACTION_COLOURS[side], UnitCatalog.SCALE)
		_ghost_id = mode
		_ghost_wait = 0.0
	_ghost_wait -= delta
	if _ghost_wait > 0.0:
		return
	_ghost_wait = 0.04
	var at := ground(pointer)
	var facing := battle.deployment.ahead(side, at) + _turned
	var spot := battle.deployment.fit(mode, at, facing, [], Deployment.NUDGE, site)
	_ghost.position = (spot if spot != Vector3.INF else at) + Vector3.UP * (Flight.CRUISE if UnitCatalog.UNITS[mode].get("air", false) else 0.25)
	_ghost.rotation.y = facing
	_ghost.paint("selected", 6.0 if spot != Vector3.INF else 0.0)
	_ghost.paint("burnt", 0.0 if spot != Vector3.INF else 1.0)


func _refuse(why: String) -> void:
	battle.sound.ui("denied", -8.0)
	hinted.emit(why)


func _call_support(at: Vector2) -> void:
	var id := mode
	var no := battle.supports.refusal(side, id, ground(at))
	if no != "":
		_refuse(no)
		return
	set_mode("")
	if battle.supports.call_in(side, id, ground(at)):
		battle.sound.ui("order", -6.0)
		acted.emit("support")
	else:
		battle.sound.ui("denied", -8.0)


func _mark(at: Vector3, colour: Color, radius: float) -> void:
	var ring := Fx.make_ring(4, radius, colour)
	ring.position = battle.data.on_ground(at) + Vector3.UP * 1.0
	battle.add_child(ring)
	_markers.append({"node": ring, "time": 0.0})


func _tick_markers(delta: float) -> void:
	for i in range(_markers.size() - 1, -1, -1):
		_markers[i].time += delta * 1.7
		_markers[i].node.set_instance_shader_parameter("progress", _markers[i].time)
		if _markers[i].time >= 1.0:
			_markers[i].node.queue_free()
			_markers.remove_at(i)
