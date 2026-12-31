class_name Unit
extends Node3D
## One vehicle or defence: orders, driving, aiming and damage.

enum Order { HOLD, MOVE, ATTACK_MOVE, ATTACK }

const SCAN_TIME := 0.3
const RANK_BONUS := 0.09
const REPAIR_DELAY := 7.0
const REPAIR_RATE := 0.035
const REJOIN := 5  ## Places of a road that it leaves out when it cannot get on.
const LOOKS := 20.0  ## Metres that have to be free of walls before it cuts a corner.
const LEAVES_WALLS := 1.5  ## Metres per second.
const BACKS_OUT := 4.0  ## Seconds that it drives back when it meets another vehicle in a narrow street.
const BURIED := 0.8  ## Share of its height that is still in the ground when the work on a defence begins.
const HALF_BUILT := 0.3  ## Share of its strength that a defence has when the work begins.

var battle: Battle
var id: String
var def: Dictionary
var faction: String
var health: float
var max_health: float
var alive := true
var heading := 0.0
var speed := 0.0
var radius := 3.0
var order := Order.HOLD
var airborne := false
var fixed := false  ## A defence, which never moves.
var inert := false  ## Without a weapon: sandbags and tank traps.
var cargo := false  ## A truck of a convoy, see ConvoyMission.
var held := false  ## Stands still until this ends, whatever its orders are.
var delivered := false  ## A truck that has arrived, which nobody shoots at any more.
var building := 0.0  ## Seconds until a defence that was ordered during the battle is ready.
var flight: Flight  ## Only for helicopters.
var bogey: Flyer  ## Jet or drone a SAM is tracking.
var focus: Unit  ## Target the player ordered.
var target: Unit  ## Target being engaged now.
var goal := Vector3.ZERO
var queue: Array[Dictionary] = []
var selected := false
var spotted := true  ## Whether the player's side sees this unit.
var seen_until := {"nato": 0.0, "russia": 0.0}
var revealed := false  ## Has fired, so a gun that was hard to see no longer is.
var dealt := 0.0
var rank := 0
var view: VehicleView

var _path := PackedVector3Array()
var _road := PackedVector3Array()  ## Given by follow(). It returns to it after a detour.
var _leg := 0
var _waiting := false
var _request := 0
var _reload: Array[float] = []
var _scan := 0.0
var _hurt_at := -100.0
var _stuck := 0.0
var _backing := 0.0  ## Seconds that it still makes room for a vehicle it has met.
var _up := Vector3.UP
var _rock := 0.0
var _rock_speed := 0.0
var _crush_time := 0.0
var _track_from := Vector3.ZERO
var _ring: MeshInstance3D
var _lay_dust := 0.0
var _beam: MeshInstance3D  ## Headlights on the ground.
var _lights := 0.0


## Half the room that a vehicle or defence takes up.
static func girth(kind: Dictionary) -> float:
	return kind.width * 0.62 * UnitCatalog.SCALE


func setup(owner_battle: Battle, unit_id: String, at: Vector3, facing: float) -> void:
	battle = owner_battle
	id = unit_id
	def = UnitCatalog.UNITS[unit_id]
	faction = def.faction
	max_health = def.health
	health = max_health
	radius = girth(def)
	heading = facing
	position = battle.data.on_ground(at)
	goal = position
	_track_from = position
	_scan = randf() * SCAN_TIME
	for weapon: Dictionary in def.weapons:
		_reload.append(randf() * 0.8)
	view = VehicleView.new()
	add_child(view)
	view.setup(unit_id, UnitCatalog.FACTION_COLOURS[faction], UnitCatalog.SCALE)
	airborne = def.get("air", false)
	fixed = def.get("fixed", false)
	inert = def.get("inert", false)
	cargo = def.get("cargo", false)
	if airborne:
		flight = Flight.new(battle.data, at, facing)
	_ring = Fx.make_ring(0, maxf(def.length, def.width) * 0.72 * UnitCatalog.SCALE, UnitCatalog.FACTION_COLOURS[faction])
	_ring.position.y = 0.28
	_ring.visible = false
	add_child(_ring)
	if airborne:
		_ring.top_level = true
		rotation.y = heading
	elif fixed:
		_settle(1.0)
	else:
		_beam = Fx.make_ring(5, 11.0, Color(1.0, 0.86, 0.58))
		_beam.scale.z = 13.0
		_beam.position = Vector3(0, 0.5, -def.length * 0.45 * UnitCatalog.SCALE - 13.0)
		_beam.visible = false
		add_child(_beam)
		_settle(1.0)


## Whether it belongs to the force that a side can order about: no defence and no truck.
func fights() -> bool:
	return not fixed and not cargo


## Whether the enemy gains anything by shooting at it: no obstacle and no truck that has arrived.
func is_worth_a_shot() -> bool:
	return not inert and not delivered


## Puts it somewhere else at once, while the battle is being set up.
func stand(at: Vector3, facing: float) -> void:
	heading = facing
	position = battle.data.on_ground(at)
	if airborne:
		position.y += Flight.CRUISE
		flight.position = position
		flight.velocity = Vector3.ZERO
		flight.goal = position
		flight.heading = facing
	else:
		_settle(1.0)
	goal = position
	_track_from = position


func start_building() -> void:
	building = def.build
	health = max_health * HALF_BUILT
	_show_work()


## A defence rises from the ground while it is being built, and can neither fire nor protect anyone.
func _build(delta: float) -> void:
	delta = minf(delta, building)
	building -= delta
	health = minf(health + max_health * (1.0 - HALF_BUILT) * delta / def.build, max_health)
	_show_work()
	_lay_dust -= delta
	if spotted and _lay_dust <= 0.0:
		_lay_dust = 0.35
		battle.fx.dust(position + forward().rotated(Vector3.UP, randf() * TAU) * radius + Vector3.UP * 0.4, 1.0, Vector3.UP * 1.2, battle.kicked_up(Color(0.60, 0.47, 0.33)))
	if building <= 0.0:
		battle.complete(self)


func work_done() -> float:
	return 1.0 - building / def.build if building > 0.0 else 1.0


func _show_work() -> void:
	view.position.y = -view.height() * BURIED * (1.0 - work_done())


## Stands by while the battle is being set up.
func wait(delta: float) -> void:
	view.visible = true
	if airborne:
		_fly(delta)
	elif not inert:
		view.animate(delta, 0.0, 0.0)
		if not fixed:
			_shine(delta)


## `numbers` maps every living unit to its place in the list, so that orders can point at enemies.
func to_save(numbers: Dictionary) -> Dictionary:
	var tasks := []
	var open: Array[Dictionary] = queue.duplicate()
	if order != Order.HOLD:
		open.push_front({"order": order, "goal": goal, "focus": focus})
	for task in open:
		var enemy: int = numbers.get(task.focus, -1) if is_instance_valid(task.focus) else -1
		if task.order != Order.ATTACK or enemy >= 0:
			tasks.append({"order": task.order, "goal": task.goal, "enemy": enemy})
	return {"id": id, "at": position, "heading": heading, "speed": speed, "health": health, "dealt": dealt, "rank": rank, "hurt_at": _hurt_at,
		"seen_until": seen_until.duplicate(), "reload": _reload.duplicate(), "turret": view.turret_yaw, "gun": view.gun_pitch,
		"tasks": tasks, "flight": flight.to_save() if airborne else {}, "revealed": revealed, "building": building, "delivered": delivered}


## Everything but the orders, which may point at units that are not there yet.
func from_save(saved: Dictionary) -> void:
	health = saved.health
	dealt = saved.dealt
	rank = saved.rank
	speed = saved.speed
	_hurt_at = saved.hurt_at
	seen_until = saved.seen_until.duplicate()
	revealed = saved.get("revealed", false)
	building = saved.get("building", 0.0)
	delivered = saved.get("delivered", false)
	if fixed:
		_show_work()
	_reload.assign(saved.reload)
	view.turret_yaw = saved.turret
	view.gun_pitch = saved.gun
	if airborne:
		flight.from_save(saved.flight)
		position = flight.position


func resume_orders(tasks: Array, units: Array[Unit]) -> void:
	for task: Dictionary in tasks:
		_enqueue({"order": task.order, "goal": task.goal, "focus": units[task.enemy] if task.enemy >= 0 else null}, true)


func forward() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))


func aim_height() -> float:
	return (0.8 if airborne or inert else 2.2) * UnitCatalog.SCALE


func aim_point() -> Vector3:
	return position + Vector3.UP * aim_height() * 0.75


## Whether a line from this place in this direction runs into the wall within `reach` metres.
func stops(from: Vector3, way: Vector3, reach: float) -> bool:
	var start := (from - position).rotated(Vector3.UP, -heading)
	var step := Vector3(way.x, 0, way.z).normalized().rotated(Vector3.UP, -heading)
	if absf(step.z) < 0.05:
		return false
	var distance := -start.z / step.z
	return distance > 0.0 and distance < reach and absf(start.x + step.x * distance) < (def.width * 0.5 + 0.6) * UnitCatalog.SCALE


## Whether a vehicle has driven into this wall.
func touches(vehicle: Unit) -> bool:
	var gap := (vehicle.position - position).rotated(Vector3.UP, -heading)
	return absf(gap.x) < (def.width + vehicle.def.width) * 0.45 * UnitCatalog.SCALE and absf(gap.z) < (def.length + vehicle.def.length * 0.7) * 0.5 * UnitCatalog.SCALE


func is_moving() -> bool:
	if airborne:
		return order != Order.HOLD and flight.travelling()
	return _waiting or _leg < _path.size()


func remaining_path() -> PackedVector3Array:
	if airborne:
		return PackedVector3Array([battle.data.on_ground(flight.goal)]) if is_moving() else PackedVector3Array()
	return _path.slice(_leg)


## Whether the rest of its way leads past this place.
func crosses(at: Vector3, within: float) -> bool:
	var from := position
	for to in remaining_path() if not airborne else PackedVector3Array():
		if Geometry3D.get_closest_point_to_segment(at, from, to).distance_to(at) < within:
			return true
		from = to
	return false


func find_another_way() -> void:
	_go(goal)


func set_selected(on: bool) -> void:
	selected = on
	_ring.visible = on
	view.paint("selected", 1.0 if on else 0.0)


# --- Orders -----------------------------------------------------------------

func command_move(to: Vector3, attack := false, append := false) -> void:
	if fixed:
		return
	_enqueue({"order": Order.ATTACK_MOVE if attack else Order.MOVE, "goal": to, "focus": null}, append)


## Drives along a road, which has a place every few metres, from where it is now.
func follow(road: PackedVector3Array) -> void:
	command_move(road[-1])
	_road = road
	_path = road
	_leg = mini(_next_on_road(), road.size() - 1)
	_waiting = false
	_request += 1


func _next_on_road() -> int:
	var best := 0
	for i in _road.size():
		if _road[i].distance_squared_to(position) < _road[best].distance_squared_to(position):
			best = i
	return best + 1


## Returns false when this vehicle has nothing that can hit such an enemy.
func command_attack(enemy: Unit, append := false) -> bool:
	if weapon_for(enemy).is_empty():
		return false
	_enqueue({"order": Order.ATTACK, "goal": enemy.position, "focus": enemy}, append)
	return true


func command_stop() -> void:
	queue.clear()
	_finish()


func _enqueue(task: Dictionary, append: bool) -> void:
	if append and (order != Order.HOLD or not queue.is_empty()):
		queue.append(task)
		return
	queue.clear()
	_begin(task)


func _begin(task: Dictionary) -> void:
	order = task.order
	_road = PackedVector3Array()
	focus = task.focus
	goal = task.goal
	if focus:
		target = focus
	_go(goal)


func _finish() -> void:
	order = Order.HOLD
	focus = null
	_road = PackedVector3Array()
	_path = PackedVector3Array()
	_leg = 0
	_waiting = false
	_request += 1
	if airborne:
		flight.goal = flight.position
	while not queue.is_empty():
		var next: Dictionary = queue.pop_front()
		# The enemy may have been destroyed, and its wreck removed, while the order was waiting.
		if next.order != Order.ATTACK or (is_instance_valid(next.focus) and next.focus.alive):
			_begin(next)
			return


func _go(to: Vector3) -> void:
	if fixed:
		return
	if airborne:
		flight.goal = to
		return
	_waiting = true
	_backing = 0.0
	_request += 1
	var ticket := _request
	var rest := PackedVector3Array()
	if not _road.is_empty():
		var back := mini(_next_on_road() + REJOIN, _road.size() - 1)
		to = _road[back]
		rest = _road.slice(back + 1)
	battle.navigator.request(position, to, func(path: PackedVector3Array) -> void:
		if ticket != _request or not alive:
			return
		_waiting = false
		_path = path + rest
		_leg = 1 if path.size() > 1 else 0
		if _path.is_empty():
			_finish())


# --- Simulation -------------------------------------------------------------

func tick(delta: float) -> void:
	if building > 0.0:
		_build(delta)
		view.visible = spotted
		return
	if inert:
		view.visible = spotted
		return
	_think(delta)
	if airborne:
		_fly(delta)
	elif fixed:
		view.animate(delta, 0.0, 0.0)
	else:
		_drive(delta)
		_shine(delta)
	if not def.weapons.is_empty():
		_aim(delta)
	_repair(delta)
	view.visible = spotted


func _think(delta: float) -> void:
	if focus and not is_instance_valid(focus):
		focus = null
	if focus and not focus.alive:
		_finish()
	if target and (not is_instance_valid(target) or not target.alive):
		target = null
	_scan -= delta
	if _scan > 0.0:
		return
	_scan = SCAN_TIME
	battle.look_around(self)
	if def.has("radar"):
		bogey = battle.supports.nearest_flyer(UnitCatalog.opponent(faction), position, def.weapons[0].range)
	if order == Order.ATTACK and focus and not (fixed and not can_hit(focus)):
		target = focus
		var post := post_against(focus)
		if not can_hit(focus) and (goal.distance_to(post) > 25.0 or not is_moving()):
			goal = post
			_go(goal)
	else:
		target = battle.pick_target(self)


## The first weapon that reaches this enemy, otherwise the one with the longest range, or an empty dictionary.
## Missiles are not wasted on cheap vehicles.
func weapon_for(enemy: Unit) -> Dictionary:
	var distance := position.distance_to(enemy.position)
	var best := {}
	for weapon: Dictionary in def.weapons:
		if UnitCatalog.can_target(weapon, enemy.airborne) and (weapon.kind != "missile" or enemy.def.cost >= 150):
			if distance <= weapon.range:
				return weapon
			if best.is_empty() or weapon.range > best.range:
				best = weapon
	return best


## Where to go to hit this enemy: towards it, or away from it when it is too close for a howitzer.
func post_against(enemy: Unit) -> Vector3:
	var minimum: float = weapon_for(enemy).get("minimum", 0.0)
	if position.distance_to(enemy.position) >= minimum:
		return enemy.position
	var away := position - enemy.position
	away.y = 0.0
	return enemy.position + (away.normalized() if away.length() > 0.1 else -forward()) * minimum * 1.25


## In range, seen by this side and, for direct fire, with nothing in between.
func can_hit(enemy: Unit) -> bool:
	var weapon := weapon_for(enemy)
	if weapon.is_empty():
		return false
	var distance := position.distance_to(enemy.position)
	if distance > weapon.range or distance < weapon.get("minimum", 0.0) or not battle.sees(faction, enemy):
		return false
	return weapon.kind in ["howitzer", "sam"] or battle.clear_shot(self, enemy)


func _should_halt() -> bool:
	if target == null:
		return false
	if order == Order.ATTACK:
		return can_hit(target)
	return order == Order.ATTACK_MOVE and can_hit(target)


func _drive(delta: float) -> void:
	var wish := 0.0
	var turn := 0.0
	var reversing := false
	if _backing > 0.0 and not held and _leg < _path.size():
		_backing -= delta
		var back := _path[maxi(_leg - 1, 0)] - position
		back.y = 0.0
		if back.length() < 3.0 and _leg > 1:
			_leg -= 1
		elif back.length() >= 3.0:
			turn = clampf(wrapf(atan2(back.x, back.z) - heading, -PI, PI), -1.0, 1.0)
		wish = def.speed * _terrain_pace() * -0.5
		if _backing <= 0.0:
			_go(goal)
	elif not held and not _waiting and _leg < _path.size() and not _should_halt():
		var to := _path[_leg] - position
		to.y = 0.0
		var distance := to.length()
		var last := _leg == _path.size() - 1
		if distance < 2.4 or (distance < 9.0 and _stuck > 0.8 if last else distance < 5.0 and _is_free(_path[_leg + 1])):
			_leg += 1
			_stuck = 0.0
			if _leg >= _path.size() and order != Order.ATTACK:
				_finish()
		else:
			var diff := wrapf(atan2(-to.x, -to.z) - heading, -PI, PI)
			reversing = last and distance < 42.0 and absf(diff) > 2.0
			if reversing:
				diff = wrapf(diff + PI, -PI, PI)
			var dodge := _dodge()
			diff += dodge
			turn = clampf(diff, -1.0, 1.0)
			var align := clampf(1.15 - absf(diff) / 0.95, 0.22 if def.get("wheeled", false) else 0.0, 1.0)
			wish = def.speed * _terrain_pace() * align * (-0.5 if reversing else 1.0) * (0.65 if dodge != 0.0 else 1.0)
			if last:
				wish = signf(wish) * minf(absf(wish), 2.5 + distance * 0.9)
	var turn_rate := deg_to_rad(def.turn) * clampf(turn * 2.4, -1.0, 1.0)
	heading = wrapf(heading + turn_rate * delta, -PI, PI)
	var before := speed
	speed = move_toward(speed, wish, (9.0 if absf(wish) > absf(speed) else 17.0) * delta)
	_rock_speed += (speed - before) * -0.045 / maxf(delta, 0.001) * delta
	var push := battle.separation(self)
	var step := forward() * speed * delta + push * delta
	_advance(step, delta, wish)
	_settle(1.0 - exp(-delta * 9.0))
	var half: float = turn_rate * def.width * 0.9
	view.animate(delta, speed / UnitCatalog.SCALE - half, speed / UnitCatalog.SCALE + half)
	_leave_traces(delta)


func _shine(delta: float) -> void:
	var wanted := battle.weather.lights()
	if _lights == wanted:
		return
	_lights = move_toward(_lights, wanted, delta * 0.5)
	_beam.visible = _lights > 0.02
	_beam.set_instance_shader_parameter("strength", _lights)


## Leaves the map on the shortest way, see Battle.let_go().
func drive_off(delta: float) -> void:
	var out := Vector3(signf(position.x), 0, 0) if absf(position.x) > absf(position.z) else Vector3(0, 0, signf(position.z))
	heading = rotate_toward(heading, atan2(-out.x, -out.z), deg_to_rad(def.turn) * delta)
	speed = move_toward(speed, def.speed, 9.0 * delta)
	var next := position + forward() * speed * delta
	view.animate(delta, speed / UnitCatalog.SCALE, speed / UnitCatalog.SCALE)
	if airborne:
		position = next
		basis = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, -0.12)
		return
	position = battle.data.on_ground(next)
	_settle(1.0 - exp(-delta * 9.0))
	_shine(delta)
	_leave_traces(delta)


func lights_out() -> void:
	if _beam:
		_beam.visible = false


func _fly(delta: float) -> void:
	flight.hold = _should_halt()
	flight.face = target.position if target and can_hit(target) else Vector3.INF
	flight.position += battle.separation(self) * delta
	flight.tick(delta, def.speed * battle.weather.lift(), battle.world.damage.collapsed)
	if order != Order.HOLD and order != Order.ATTACK and not flight.travelling():
		_finish()
	position = flight.position
	heading = flight.heading
	speed = Vector2(flight.velocity.x, flight.velocity.z).length()
	basis = Basis(Vector3.UP, heading) * Basis(Vector3.FORWARD, flight.lean.x) * Basis(Vector3.RIGHT, flight.lean.y)
	var ground := battle.data.on_ground(position)
	_ring.global_position = ground + Vector3.UP * 0.6
	view.animate(delta, 0.0, 0.0)
	_lay_dust -= delta
	if spotted and _lay_dust <= 0.0 and position.y - ground.y < 14.0:
		_lay_dust = 0.07
		var a := randf() * TAU
		battle.fx.dust(ground + Vector3(cos(a), 0.1, sin(a)) * 5.0, 1.3, Vector3(cos(a), 0.1, sin(a)) * 10.0, battle.kicked_up(Color(0.6, 0.52, 0.52)))


func _advance(step: Vector3, delta: float, wish: float) -> void:
	var data := battle.data
	var open_here := data.cost_at(position) > 0
	var next := position + step
	if open_here and data.cost_at(next) == 0:
		var along_x := position + Vector3(step.x, 0, 0)
		var along_z := position + Vector3(0, 0, step.z)
		if data.cost_at(along_x) > 0:
			next = along_x
		elif data.cost_at(along_z) > 0:
			next = along_z
		else:
			next = position
		# The middle of its cell is where the way around the wall begins.
		var middle := data.cell_centre(data.cell_of(position)) - position
		middle.y = 0.0
		next += middle.limit_length(LEAVES_WALLS * delta)
	var limit := data.play - 4.0
	next.x = clampf(next.x, -limit, limit)
	next.z = clampf(next.z, -limit, limit)
	var moved := Vector2(next.x - position.x, next.z - position.z).length()
	position = data.on_ground(next)
	if absf(wish) > 1.0 and moved < absf(wish) * delta * 0.25:
		_stuck += delta
		if _stuck > 2.6:
			_stuck = 0.0
			if _meets_a_friend():
				_backing = BACKS_OUT
			else:
				_go(goal)
	else:
		_stuck = maxf(_stuck - delta, 0.0)


## Whether a vehicle of its own side stands against it and wants to go the other way.
## Making room for one that waits or fires is of no use: it does not come any closer.
func _meets_a_friend() -> bool:
	for other in battle.units:
		if other == self or other.faction != faction or not other.alive or other.airborne or (cargo and not other.cargo):
			continue
		if not other.is_moving() or other.held or other._should_halt() or other._backing > 0.0:
			continue
		if position.distance_to(other.position) < radius + other.radius + Battle.APART + 1.0 and _way().dot(other._way()) < 0.0:
			return true
	return false


## Where it wants to go next.
func _way() -> Vector3:
	return position.direction_to(_path[_leg]) if _leg < _path.size() else Vector3.ZERO


## In a narrow street the one with the lower number makes room.
func right_of_way() -> int:
	return -1 if _backing > 0.0 and is_moving() else 1 if cargo else 0


func _terrain_pace() -> float:
	var cost := battle.data.cost_at(position)
	var pace := (1.0 if cost <= 9 else 0.88) if cost <= 13 else 0.72 if cost < 24 else 0.5 if cost < Navigator.TRAPS else 0.12
	return pace * battle.weather.grip(cost, def.get("wheeled", false))


## Steer around whatever stands right ahead.
func _dodge() -> float:
	var ahead := forward()
	for other in battle.units:
		if other == self or not other.alive or other.airborne or other.inert:
			continue
		var to := other.position - position
		to.y = 0.0
		var distance := to.length()
		if distance > 8.0 + radius + other.radius or distance < 0.1:
			continue
		var dot := ahead.dot(to / distance)
		if dot < 0.62 or (other.speed > speed - 1.0 and other.forward().dot(ahead) > 0.5 and other.speed > 2.0):
			continue
		var turn := 0.75 if ahead.cross(to).y <= 0.0 else -0.75
		return turn if battle.data.cost_at(position + ahead.rotated(Vector3.UP, turn) * (radius + 3.0)) > 0 else 0.0
	return 0.0


## Whether no wall is in the way on the next metres to a place.
func _is_free(to: Vector3) -> bool:
	var way := to - position
	way.y = 0.0
	for i in range(1, int(minf(way.length(), LOOKS))):
		if battle.data.cost_at(position + way.normalized() * i) == 0:
			return false
	return true


func _settle(weight: float) -> void:
	_up = _up.lerp(battle.data.normal(position.x, position.z), weight).normalized()
	_rock_speed += (-_rock * 60.0 - _rock_speed * 7.0) * 0.016
	_rock += _rock_speed * 0.016
	var ahead := forward()
	var right := ahead.cross(_up).normalized()
	ahead = _up.cross(right).normalized()
	basis = Basis(right, _up, -ahead).rotated(right, clampf(_rock, -0.12, 0.12))


func _leave_traces(delta: float) -> void:
	if absf(speed) < 1.0:
		return
	_crush_time -= delta
	if _crush_time <= 0.0:
		_crush_time = 0.12
		var nose: Vector3 = position + forward() * signf(speed) * def.length * 0.3 * UnitCatalog.SCALE
		battle.crush(self, nose)
	if not spotted:
		return
	var gone := position.distance_to(_track_from)
	if gone > 3.4:
		var middle := (position + _track_from) * 0.5
		var side := forward().cross(Vector3.UP)
		var paved: bool = battle.data.cost_at(position) <= 13 and battle.data.meta.get("kind", "city") == "city"
		for s in [-1.0, 1.0]:
			battle.fx.track(middle + side * s * def.width * 0.4 * UnitCatalog.SCALE, heading, def.width * 0.27 * UnitCatalog.SCALE, gone * 1.35, (0.20 if paved else 0.42) + 0.22 * battle.weather.cover)
		_track_from = position
	_lay_dust -= delta * absf(speed)
	if _lay_dust <= 0.0:
		_lay_dust = 3.4
		var rear: Vector3 = position - forward() * signf(speed) * def.length * 0.5 * UnitCatalog.SCALE
		var road := battle.data.cost_at(position) <= 9
		battle.fx.dust(rear + Vector3.UP * 0.6, 0.8 if road else 1.4, Vector3.UP * 0.9,
			battle.kicked_up(Color(0.50, 0.42, 0.50) if road else Color(0.60, 0.47, 0.33)))


func _aim(delta: float) -> void:
	for i in _reload.size():
		_reload[i] = maxf(_reload[i] - delta * (1.0 + rank * RANK_BONUS), 0.0)
	var weapon: Dictionary = weapon_for(target) if target else {}
	if weapon.is_empty():
		weapon = def.weapons[0]
	var launcher: bool = def.has("radar")
	var wanted := 0.0
	var pitch := 0.35 if launcher else 0.0
	var ready := false
	if bogey and bogey.alive:
		var to := bogey.aim_point() - position
		wanted = wrapf(atan2(-to.x, -to.z) - heading, -PI, PI)
		pitch = 0.8
		if _reload[0] <= 0.0:
			_reload[0] = def.weapons[0].reload
			battle.fire_at_flyer(self, def.weapons[0], bogey)
	elif target:
		var to := target.aim_point() - position
		wanted = wrapf(atan2(-to.x, -to.z) - heading, -PI, PI)
		var flat := Vector2(to.x, to.z).length()
		if weapon.kind == "howitzer" or launcher:
			pitch = 0.72
		elif airborne:
			pitch = clampf(atan2(to.y, flat), -0.9, 0.2)
		else:
			pitch = clampf(atan2(to.y - 3.0, flat), -0.12, 0.75)
		ready = true
	var turn := deg_to_rad(weapon.traverse) * delta
	var error := wrapf(wanted - view.turret_yaw, -PI, PI)
	view.turret_yaw = wrapf(view.turret_yaw + clampf(error, -turn, turn), -PI, PI)
	view.gun_pitch = move_toward(view.gun_pitch, pitch, 0.7 * delta)
	if not ready or absf(error) > (0.6 if launcher else 0.05):
		return
	if weapon.kind == "howitzer" and (absf(speed) > 0.5 or absf(view.gun_pitch - pitch) > 0.05):
		return
	for i in def.weapons.size():
		if _reload[i] <= 0.0 and _worth_firing(def.weapons[i]):
			_reload[i] = def.weapons[i].reload * randf_range(0.94, 1.08)
			battle.fire(self, def.weapons[i], target)
			var kick: float = {"cannon": 0.62, "howitzer": 0.85, "autocannon": 0.12}.get(def.weapons[i].kind, 0.0)
			view.kick(kick)
			_rock_speed += kick * 1.7 * cos(view.turret_yaw)
			break


func _worth_firing(weapon: Dictionary) -> bool:
	if not UnitCatalog.can_target(weapon, target.airborne):
		return false
	if weapon.kind == "missile" and (target.def.cost < 150 or (absf(speed) > 3.0 and not airborne)):
		return false
	var distance := position.distance_to(target.position)
	return distance <= weapon.range and distance >= weapon.get("minimum", 0.0) and battle.sees(faction, target) \
		and (weapon.kind in ["howitzer", "sam"] or battle.clear_shot(self, target))


func _repair(delta: float) -> void:
	if health < max_health and battle.clock - _hurt_at > REPAIR_DELAY and def.role != "store" and battle.is_friendly_ground(self):
		health = minf(health + max_health * REPAIR_RATE * delta, max_health)


func suffer(amount: float, attacker: Unit) -> void:
	if not alive:
		return
	_hurt_at = battle.clock
	health -= amount
	if not inert:
		view.hit_flash()
	_rock_speed += amount * 0.0016
	if order == Order.HOLD and target == null and attacker and is_instance_valid(attacker) and attacker.alive and can_hit(attacker):
		target = attacker
	if health <= 0.0:
		health = 0.0
		alive = false


func credit(amount: float) -> void:
	dealt += amount
	var now := Ballistics.rank_for(dealt)
	if now > rank:
		rank = now
		if rank == Ballistics.RANK_DAMAGE.size() - 1:
			battle.sides[faction].aces += 1
		battle.promoted.emit(self)
