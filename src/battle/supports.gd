class_name Supports
extends Node3D
## Off-map help: recon drone, artillery barrage, air strike and missile.

const DRONE_TIME := 25.0
const DRONE_SPEED := 95.0
const JET_SPEED := 250.0
const JET_HEIGHT := 62.0
const SAFE_RADIUS := 130.0  ## Bombs and shells may not be called this close to the enemy headquarters.
const CRASH := {"kind": "howitzer", "damage": 260, "penetration": 300, "splash": 14.0}
const HEALTH := {"drone": 60.0, "jet": 200.0}
const SHELL := {"strike": "barrage", "kind": "howitzer", "damage": 300, "penetration": 480, "splash": 15.0, "velocity": 90.0, "range": 900.0, "arch": 0.0, "safe": false}
const BOMB := {"strike": "airstrike", "kind": "howitzer", "damage": 620, "penetration": 900, "splash": 21.0, "velocity": 90.0, "range": 900.0, "arch": 0.0, "safe": false}
const WARHEAD := {"strike": "missile", "kind": "howitzer", "damage": 1250, "penetration": 1600, "splash": 34.0, "safe": false, "sound": "blast"}
const MISSILE_TIME := 7.0  ## Seconds from the launch to the impact.
const DIVE_TIME := 1.7  ## The last part, when it can be heard.

var battle: Battle

var flyers: Array[Flyer] = []

var _events: Array[Dictionary] = []
var _zones: Array[Dictionary] = []


func ready_in(side: String, id: String) -> float:
	return battle.sides[side].cooldowns.get(id, 0.0)


func can_call(side: String, id: String) -> bool:
	return not battle.over and ready_in(side, id) <= 0.0 and battle.sides[side].supply >= battle.sides[side].price(id)


## Headquarters are out of bounds, so nobody loses the starting force to an opening strike. Drones may look.
static func out_of_bounds(id: String, at: Vector3, enemy_base: Vector3) -> bool:
	return id != "drone" and Vector2(at.x - enemy_base.x, at.z - enemy_base.z).length() < SAFE_RADIUS


func allows(side: String, id: String, at: Vector3) -> bool:
	return refusal(side, id, at) == ""


## Why nothing can be called here, or an empty text.
func refusal(side: String, id: String, at: Vector3) -> String:
	if out_of_bounds(id, at, battle.bases[UnitCatalog.opponent(side)]):
		return "The enemy headquarters is out of bounds: choose another place"
	return battle.mission.forbids_strike(side, at) if battle.mission and id != "drone" else ""


func call_in(side: String, id: String, at: Vector3) -> bool:
	if not can_call(side, id) or not allows(side, id, at):
		return false
	var def: Dictionary = UnitCatalog.SUPPORTS[id]
	var caller: SideState = battle.sides[side]
	var price := caller.price(id)
	caller.spend(price)
	caller.ledger.buy(id, price)
	if price == 0.0:
		caller.free_strikes -= 1
	caller.cooldowns[id] = def.cooldown
	at = battle.data.on_ground(at)
	match id:
		"drone":
			_launch_drone(side, at)
		"barrage":
			_zone(side, at, def.radius, 7.5)
			for i in 10:
				var offset: Vector2 = Vector2.from_angle(randf() * TAU) * sqrt(randf()) * def.radius * 0.9 * battle.weather.scatter()
				_events.append({"time": 2.6 + i * 0.42 + randf() * 0.2, "side": side, "at": at + Vector3(offset.x, 0, offset.y), "weapon": SHELL})
			battle.sound.at("howitzer", battle.bases[side], 0.0)
		"airstrike":
			send_jet(side, at)
		"missile":
			_zone(side, at, def.radius, MISSILE_TIME, true)
			_launch_missile(side, at)
	if side != battle.player and battle.player != "":
		battle.notice.emit(def.warning, side)
	return true


## An air strike that nobody has to pay for.
func send_jet(side: String, at: Vector3) -> void:
	_zone(side, at, UnitCatalog.SUPPORTS.airstrike.radius, 5.5)
	_launch_jet(side, at)


## Marks where a strike will hit. A `closing` one belongs to a missile and has a second ring that reaches the middle when it hits.
func _zone(side: String, at: Vector3, radius: float, time: float, closing := false) -> void:
	var colour: Color = UnitCatalog.FACTION_COLOURS[side] if side == battle.player else Color(1.0, 0.4, 0.25)
	var ring := Fx.make_ring(2, radius, colour)
	ring.position = at + Vector3.UP * 1.2
	add_child(ring)
	if closing:
		var clock := Fx.make_ring(4, 1.2, colour.lightened(0.35))
		clock.position.y = 0.2
		ring.add_child(clock)
	_zones.append({"node": ring, "time": time, "side": side, "at": at, "radius": radius, "closing": closing})


func _model(id: String, side: String, factor: float) -> VehicleView:
	var view := VehicleView.new()
	add_child(view)
	view.setup(id, UnitCatalog.FACTION_COLOURS[side], factor)
	return view


func _launch_drone(side: String, at: Vector3) -> void:
	var drone := _flyer("drone", side, HEALTH.drone)
	drone.view.position = battle.bases[side] + Vector3.UP * 60.0
	drone.goal = at
	drone.time = DRONE_TIME
	battle.sound.at("drone", at, -6.0)


func _launch_jet(side: String, at: Vector3) -> void:
	var way: Vector3 = (at - battle.bases[side])
	way.y = 0.0
	way = way.normalized() if way.length() > 1.0 else Vector3.RIGHT
	var jet := _flyer("jet", side, HEALTH.jet)
	jet.view.rotation.y = atan2(-way.x, -way.z)
	jet.goal = at
	jet.way = way
	jet.along = -620.0
	jet.view.position = at + way * jet.along + Vector3.UP * JET_HEIGHT


func _launch_missile(side: String, at: Vector3) -> void:
	var missile := _flyer("missile", side, 1.0)
	missile.goal = at
	missile.time = MISSILE_TIME
	_steer(missile)
	battle.fx.muzzle(missile.view.position, Vector3.UP, 1.8)
	battle.sound.at("missile", battle.bases[side], 6.0)
	if side != battle.player and battle.player != "":
		battle.sound.ui("siren", -13.0)


## Straight up from the headquarters, over the battle and steeply down. `share` runs from 0 to 1.
static func missile_at(from: Vector3, to: Vector3, share: float) -> Vector3:
	var back := Vector3(from.x - to.x, 0, from.z - to.z).normalized() * 80.0
	return from.bezier_interpolate(from + Vector3.UP * 380.0, to + back + Vector3.UP * 430.0, to, pow(share, 1.7))


## Puts a missile where it belongs at this time, with its nose ahead.
func _steer(missile: Flyer) -> void:
	var from: Vector3 = battle.bases[missile.side] + Vector3.UP * 4.0
	var share := clampf(1.0 - missile.time / MISSILE_TIME, 0.0, 1.0)
	var way := missile_at(from, missile.goal, minf(share + 0.01, 1.0)) - missile_at(from, missile.goal, maxf(share - 0.01, 0.0))
	var flat := Vector3(missile.goal.x - from.x, 0, missile.goal.z - from.z)
	var right := flat.cross(Vector3.UP).normalized() if flat.length() > 1.0 else Vector3.RIGHT
	missile.view.position = missile_at(from, missile.goal, share)
	missile.view.basis = Basis.looking_at(way, right.cross(way))


func _flyer(kind: String, side: String, health: float) -> Flyer:
	var flyer := Flyer.new()
	flyer.kind = kind
	flyer.side = side
	flyer.health = health
	match kind:
		"drone":
			flyer.view = _model("drone", side, 2.4)
		"missile":
			flyer.view = _model("missile", side, 1.7)
		_:
			flyer.view = _model("f35" if side == "nato" else "su34", side, 1.5)
	flyers.append(flyer)
	return flyer


## Everything that has been paid for and is still under way.
func to_save() -> Dictionary:
	return {
		"events": _events.map(func(event: Dictionary) -> Dictionary: return {"time": event.time, "side": event.side, "at": event.at}),
		"zones": _zones.map(func(zone: Dictionary) -> Dictionary: return {"time": zone.time, "side": zone.side, "at": zone.at, "radius": zone.radius, "closing": zone.closing}),
		"flyers": flyers.filter(func(flyer: Flyer) -> bool: return flyer.alive).map(func(flyer: Flyer) -> Dictionary: return flyer.to_save()),
	}


func from_save(saved: Dictionary) -> void:
	for event: Dictionary in saved.events:
		_events.append({"time": event.time, "side": event.side, "at": event.at, "weapon": SHELL})
	for zone: Dictionary in saved.zones:
		_zone(zone.side, zone.at, zone.radius, zone.time, zone.get("closing", false))
	for entry: Dictionary in saved.flyers:
		_flyer(entry.kind, entry.side, entry.health).from_save(entry)


func eyes(side: String) -> Array:
	var out := []
	for flyer in flyers:
		if flyer.kind == "drone" and flyer.side == side and flyer.alive:
			out.append([flyer.view.position, drone_reach()])
	return out


## Rain, snow, fog and darkness trouble the camera of a drone too.
func drone_reach() -> float:
	return UnitCatalog.SUPPORTS.drone.radius * battle.weather.sight()


## Where missiles of both sides are about to hit.
func missiles() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for flyer in flyers:
		if flyer.kind == "missile":
			out.append(flyer.goal)
	return out


## Whether a strike that has been called in will hit this place, or one as close as `margin`.
func is_marked(at: Vector3, margin := 0.0) -> bool:
	return _zones.any(func(zone: Dictionary) -> bool: return Vector2(at.x - zone.at.x, at.z - zone.at.z).length() < zone.radius + margin)


## Closest jet or drone of a side, or null. Missiles are too fast for air defence.
func nearest_flyer(side: String, from: Vector3, reach: float) -> Flyer:
	var best: Flyer = null
	for flyer in flyers:
		if flyer.side != side or not flyer.alive or flyer.kind == "missile":
			continue
		var distance := from.distance_to(flyer.view.position)
		if distance < reach:
			reach = distance
			best = flyer
	return best


func shot_at(flyer: Flyer, damage: float, shooter: Unit) -> void:
	if is_instance_valid(shooter) and flyer.alive:
		var strike: Dictionary = UnitCatalog.SUPPORTS["airstrike" if flyer.kind == "jet" else "drone"]
		battle.sides[shooter.faction].ledger.deal(shooter.id, minf(damage, flyer.health) / HEALTH[flyer.kind] * strike.cost)
	if not flyer.suffer(damage):
		return
	flyer.velocity = flyer.way * JET_SPEED * 0.55
	battle.notice.emit("Jet shot down" if flyer.kind == "jet" else "Drone shot down", UnitCatalog.opponent(flyer.side))


func tick(delta: float) -> void:
	for i in range(flyers.size() - 1, -1, -1):
		var flyer := flyers[i]
		var done := false
		if not flyer.alive:
			done = _fall(flyer, delta)
		elif flyer.kind == "drone":
			done = _patrol(flyer, delta)
		elif flyer.kind == "missile":
			done = _dive(flyer, delta)
		else:
			done = _attack_run(flyer, delta)
		if done:
			flyer.alive = false
			flyer.view.queue_free()
			flyers.remove_at(i)
	for i in range(_events.size() - 1, -1, -1):
		var event := _events[i]
		event.time -= delta
		if event.time <= 0.0:
			_events.remove_at(i)
			var from: Vector3 = event.at + Vector3(30 if event.side == "russia" else -30, 170, 0)
			_drop(event.side, SHELL, from, event.at, 210.0)
	for i in range(_zones.size() - 1, -1, -1):
		_zones[i].time -= delta
		if _zones[i].closing:
			_zones[i].node.get_child(0).set_instance_shader_parameter("progress", 1.0 - _zones[i].time / MISSILE_TIME)
		if _zones[i].time <= 0.0:
			_zones[i].node.queue_free()
			_zones.remove_at(i)


func _drop(side: String, weapon: Dictionary, from: Vector3, to: Vector3, velocity: float) -> void:
	var shell := weapon.duplicate()
	shell.faction = side
	shell.velocity = velocity
	battle.shells.launch(null, shell, from, to, null)


func _patrol(drone: Flyer, delta: float) -> bool:
	drone.time -= delta
	drone.angle += delta * 0.5
	var view := drone.view
	var post := drone.goal + Vector3(cos(drone.angle) * 34.0, 46.0, sin(drone.angle) * 34.0)
	var before := view.position
	view.position = view.position.move_toward(post, delta * DRONE_SPEED)
	var way: Vector3 = view.position - before
	if Vector2(way.x, way.z).length() > 0.01:
		view.rotation.y = lerp_angle(view.rotation.y, atan2(-way.x, -way.z), delta * 4.0)
	for unit in battle.units:
		if unit.faction != drone.side and Vector2(unit.position.x - view.position.x, unit.position.z - view.position.z).length() < drone_reach():
			unit.seen_until[drone.side] = maxf(unit.seen_until[drone.side], Battle.FOR_GOOD if unit.inert else battle.clock + 1.0)
	return drone.time <= 0.0


func _attack_run(jet: Flyer, delta: float) -> bool:
	jet.along += delta * JET_SPEED
	var climb := maxf(jet.along - 60.0, 0.0)
	jet.view.position = jet.goal + jet.way * jet.along + Vector3.UP * (JET_HEIGHT + climb * climb * 0.0009)
	jet.view.rotation.x = clampf(climb * 0.0012, 0.0, 0.5)
	if not jet.heard and jet.along > -330.0:
		jet.heard = true
		battle.sound.at("jet", jet.goal, 5.0)
	while jet.dropped < 5 and jet.along > -95.0 + jet.dropped * 14.0:
		var stray := (battle.weather.scatter() - 1.0) * 20.0
		var mark := jet.goal + jet.way * (jet.dropped - 2) * 14.0 + Vector3(randf_range(-stray, stray), 0, randf_range(-stray, stray))
		_drop(jet.side, BOMB, jet.view.position, battle.data.on_ground(mark), 110.0)
		jet.dropped += 1
	return jet.along > 900.0


func _dive(missile: Flyer, delta: float) -> bool:
	var before := missile.view.position
	missile.time -= delta
	_steer(missile)
	battle.fx.exhaust(before, missile.view.position, 1.5)
	if not missile.heard and missile.time < DIVE_TIME:
		missile.heard = true
		battle.sound.at("dive", missile.goal, 5.0)
	if missile.time > 0.0:
		return false
	battle.burst(missile.goal, WARHEAD, null, missile.side)
	return true


## Shot down: trail smoke to the ground and blow up.
func _fall(flyer: Flyer, delta: float) -> bool:
	var view := flyer.view
	flyer.velocity.y -= 26.0 * delta
	view.position += flyer.velocity * delta
	view.rotate_object_local(Vector3.BACK, 3.0 * delta)
	view.rotation.x = lerpf(view.rotation.x, -0.5, delta)
	battle.fx.smoke(view.position, 1.6, Color(0.16, 0.13, 0.17), 1.0)
	battle.fx.flame(view.position, 1.2)
	if view.position.y > battle.data.height(view.position.x, view.position.z) + 2.0:
		return false
	if flyer.kind == "jet":
		battle.burst(view.position, CRASH, null, flyer.side)
	else:
		battle.fx.explosion(view.position, 0.7)
	return true
