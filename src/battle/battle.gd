class_name Battle
extends Node3D
## Runs one battle: owns units, points, both sides and the rules that connect them.

signal started
signal unit_added(unit: Unit)
signal unit_removed(unit: Unit)  ## Taken back before the battle or safely out of it, not lost.
signal built(unit: Unit)  ## A defence that was ordered during the battle is ready.
signal unit_lost(unit: Unit, killer: Unit)
signal promoted(unit: Unit)
signal point_changed(point: CapturePoint, change: String)
signal ended(winner: String)
signal notice(text: String, side: String)
signal floated(at: Vector3, text: String, colour: Color)

const DEPLOY_DELAY := 1.1
const HQ_RADIUS := 62.0
const WRECK_TIME := 38.0
const APART := 1.0  ## Metres between two vehicles below which they push each other away.
const SEEN_FOR := 1.6
const DUG_IN := 2  ## Points that a defender holds from the start.
const ASSAULT_SUPPLY := 300.0  ## What the attacker brings along in return.
const FLARES_WORK := 0.28  ## Chance that decoys fool a SAM.
const BREAK_THROUGH := 130.0  ## Damage per second to tank traps from a vehicle that pushes against them.
const BEHIND := 14.0  ## Sandbags protect vehicles up to this far behind them.
const HUGE := 30.0  ## Explosions that reach this far are seen and heard everywhere.
const FOR_GOOD := 1.0e9  ## Walls stay on the map once they have been seen.
const LEAVES := 5.0  ## Seconds for which a vehicle that has got out can still be seen.
const LAST_TARGET := 220.0  ## Vehicles rather shoot at armed enemies that are this much further away than at a store.

var data: MapData
var world: MapWorld
var navigator: Navigator
var fx: Fx
var sound: AudioBank
var shells: Shells
var supports: Supports
var fog: FogOfWar
var units: Array[Unit] = []
var points: Array[CapturePoint] = []
var sides := {}
var player := "nato"  ## Empty when both sides are played by commanders.
var bases := {}
var clock := 0.0
var over := false
var preparing := false  ## The player is still setting up, and time stands still.
var deployment: Deployment
var commanders: Array[Commander] = []
var weather: Weather
var mission: Mission  ## Null when tickets decide.

var _markers: Array[PointMarker] = []
var _wrecks: Array[Dictionary] = []
var _turrets: Array[Dictionary] = []
var _deploy_wait := {"nato": 0.0, "russia": 0.0}
var _at_home: Array[Dictionary] = []  ## Veterans of the player that a mission has no use for.
var _fallen: Array[Dictionary] = []  ## Vehicles with a rank that were destroyed: faction, id, rank and dealt.
var _leaving: Array[Dictionary] = []  ## Vehicles that drive off the map.
var _lines := {}


## With `saved`, from to_save(), an earlier battle goes on. Its map must not have been fought over yet.
## `plan` can name a `defender`, who holds the points near its base, and the `veterans` of the player.
## `rewards` says for a side what the places of the campaign give it, see Rewards.
## With `mission` set, the defender has the task of the map instead, see Mission.
## A new battle waits for start(), so that the player can set up. Commanders do that at the last moment.
func begin(map_world: MapWorld, faction: String, difficulty: int, audio: AudioBank, conditions: Weather = null, saved := {}, plan := {}) -> void:
	world = map_world
	weather = Weather.from_save(saved.weather) if saved else conditions if conditions else Weather.still()
	weather.turned.connect(func(kind: String) -> void: notice.emit(Weather.KINDS[kind].news, ""))
	data = world.data
	player = faction
	sound = audio
	navigator = Navigator.new(data)
	fx = Fx.new()
	fx.data = data
	fx.ground = kicked_up
	add_child(fx)
	shells = Shells.new()
	shells.battle = self
	add_child(shells)
	supports = Supports.new()
	supports.battle = self
	add_child(supports)
	fog = FogOfWar.new(data.play)
	for side: String in ["nato", "russia"]:
		sides[side] = SideState.new(side)
		var at: Array = data.meta.spawns[side]
		bases[side] = data.on_ground(Vector3(at[0], 0, at[1]))
		var marker := PointMarker.new()
		add_child(marker)
		marker.setup(data, bases[side], HQ_RADIUS * 0.7)
		marker.show_state(side, side, 1.0)
	for entry: Dictionary in data.meta.objectives:
		var point := CapturePoint.new()
		point.id = entry.id
		point.title = entry.name
		point.position = data.on_ground(Vector3(entry.x, 0, entry.z))
		points.append(point)
		var marker := PointMarker.new()
		add_child(marker)
		marker.setup(data, point.position, CapturePoint.RADIUS)
		_markers.append(marker)
	deployment = Deployment.new(self)
	if saved:
		_from_save(saved)
	else:
		for side: String in ["nato", "russia"]:
			sides[side].supply = Deployment.BUDGET
			sides[side].accept(plan.get("rewards", {}).get(side, {}))
		if plan.get("mission", false):
			mission = Mission.begin(self, data.meta.id, plan.defender)
		elif plan.get("defender", "") != "":
			_dig_in(plan.defender)
	for side: String in ["nato", "russia"]:
		if side != player:
			commanders.append(commander(side, difficulty))
	if not saved:
		preparing = true
		if player == "":
			start()
		else:
			_welcome(plan.get("veterans", []))
	if player == "":
		fog.reveal_all()


func commander(side: String, level: int) -> Commander:
	if mission is RaidMission and mission.side != side:
		return Warden.new(self, side, level)
	return Ace.new(self, side) if level == 2 else Commander.new(self, side, level)


func _welcome(veterans: Array) -> void:
	var here := []
	var slots := navigator.formation(bases[player], veterans.size(), 15.0)
	for i in veterans.size():
		if mission and mission.refuses(veterans[i].id) != "":
			_at_home.append(veterans[i])
			continue
		here.append(veterans[i])
		var unit := spawn(veterans[i].id, slots[i])
		unit.rank = veterans[i].rank
		unit.dealt = veterans[i].dealt
	sides[player].supply += Deployment.budget(player, here, sides[player].rewards) - Deployment.BUDGET


## Everyone has set up: the clock starts.
func start() -> void:
	if not preparing:
		return
	preparing = false
	for commander in commanders:
		commander.set_up()
	for unit in units:
		_block(unit, true)
		if unit.def.role != "store":
			_book(unit, unit.rank > 0)
	if mission:
		mission.start()
	started.emit()


## Writes down what a new vehicle or defence has cost. Veterans come for free.
func _book(unit: Unit, veteran := false) -> void:
	sides[unit.faction].ledger.buy(unit.id, 0.0 if veteran else sides[unit.faction].price(unit.id))


## Battles stored before there was a ledger only know what is still there.
func take_stock() -> void:
	for unit in units:
		_book(unit)


## Work on a defence begins while the battle goes on.
func build(unit: Unit) -> void:
	unit.start_building()
	_book(unit)
	_block(unit, true)
	_make_way(unit)


## Turns something that is still being built around a flag.
func turn(unit: Unit, angle: float, flag: CapturePoint) -> void:
	_block(unit, false)
	deployment.turn(unit, angle, flag)
	_block(unit, true)


## The work is done.
func complete(unit: Unit) -> void:
	if unit.def.has("holds"):
		_block(unit, true)
		_make_way(unit)
	if unit.spotted:
		fx.dust(unit.position + Vector3.UP, 2.2, Vector3.UP * 1.5, kicked_up(Color(0.6, 0.5, 0.42)))
	built.emit(unit)


## Vehicles that were about to drive through a new defence of their own side look for another way.
func _make_way(defence: Unit) -> void:
	for unit in units:
		if unit.alive and unit.faction == defence.faction and unit.crosses(defence.position, defence.def.width * 0.6 * UnitCatalog.SCALE):
			unit.find_another_way()


## Vehicles avoid the ground under a defence as long as it stands. Tank traps are in nobody's way until they are ready.
func _block(unit: Unit, on: bool) -> void:
	if not unit.fixed or (unit.building > 0.0 and unit.def.has("holds")):
		return
	var size := Vector2(unit.def.width, unit.def.length) * UnitCatalog.SCALE
	var cost := Navigator.TRAPS if unit.def.has("holds") else Navigator.POSITION
	if on:
		navigator.cover(unit.position, unit.heading, size, cost)
	else:
		navigator.uncover(unit.position, unit.heading, size, cost)


func _dig_in(side: String) -> void:
	_hand_over(side, _from_base(side).slice(0, DUG_IN))
	sides[UnitCatalog.opponent(side)].supply += ASSAULT_SUPPLY


## A side already has a point and all the flags on the way to it.
func hold_up_to(point: CapturePoint, side: String) -> void:
	var order := _from_base(side)
	_hand_over(side, order.slice(0, order.find(point) + 1))


## The points, the nearest to the headquarters of a side first.
func _from_base(side: String) -> Array[CapturePoint]:
	var order: Array[CapturePoint] = points.duplicate()
	order.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool:
		return a.position.distance_squared_to(bases[side]) < b.position.distance_squared_to(bases[side]))
	return order


func _hand_over(side: String, flags: Array[CapturePoint]) -> void:
	for flag in flags:
		flag.from_save({"owner": side, "taking": side, "progress": 1.0})
	_show_flags()


func _show_flags() -> void:
	for i in _markers.size():
		_markers[i].show_state(points[i].owner, points[i].taking, points[i].progress)


## The vehicles of a side that are still there, have got out or never came along, for Campaign.keep_veterans().
func survivors(side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for unit in units:
		if unit.alive and unit.faction == side and unit.fights():
			out.append({"id": unit.id, "rank": unit.rank, "dealt": unit.dealt})
	if mission:
		out.append_array(mission.rescued(side))
	if side == player:
		out.append_array(_at_home)
	return out


## The vehicles with a rank that a side has lost, for the hospitals of the campaign.
func fallen(side: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in _fallen:
		if entry.faction == side:
			out.append({"id": entry.id, "rank": entry.rank, "dealt": entry.dealt})
	return out


## Everything needed to go on later. Wrecks, smoke and shots that are about to hit are left out.
func to_save() -> Dictionary:
	var living := units.filter(func(unit: Unit) -> bool: return unit.alive)
	var numbers := {}
	for i in living.size():
		numbers[living[i]] = i
	var states := {}
	for side: String in sides:
		states[side] = sides[side].to_save()
	return {
		"clock": clock, "preparing": preparing, "weather": weather.to_save(), "sides": states, "deploy_wait": _deploy_wait.duplicate(),
		"points": points.map(func(point: CapturePoint) -> Dictionary: return point.to_save()),
		"units": living.map(func(unit: Unit) -> Dictionary: return unit.to_save(numbers)),
		"supports": supports.to_save(), "shells": shells.to_save(numbers),
		"buildings": world.damage.to_save(), "props": world.props.to_save(), "mission": mission.to_save() if mission else {}, "at_home": _at_home.duplicate(true), "fallen": _fallen.duplicate(true),
	}


func _from_save(saved: Dictionary) -> void:
	clock = saved.clock
	preparing = saved.get("preparing", false)
	_deploy_wait = saved.deploy_wait.duplicate()
	_at_home.assign(saved.get("at_home", []))
	_fallen.assign(saved.get("fallen", []))
	for side: String in sides:
		sides[side].from_save(saved.sides[side])
	for i in points.size():
		points[i].from_save(saved.points[i])
	_show_flags()
	world.damage.from_save(saved.buildings)
	for id: int in world.damage.collapsed:
		navigator.open_building(id)
	world.props.from_save(saved.props)
	for entry: Dictionary in saved.units:
		spawn(entry.id, entry.at, entry.heading).from_save(entry)
	for i in units.size():
		units[i].resume_orders(saved.units[i].tasks, units)
	if saved.get("mission", {}):
		mission = Mission.from_save(self, saved.mission)
	supports.from_save(saved.supports)
	shells.from_save(saved.shells, units)
	if not preparing:
		for unit in units:
			_block(unit, true)
		if not saved.sides.nato.has("ledger"):
			take_stock()


## Vehicles that burn where they were destroyed.
func wrecks() -> Array[Unit]:
	var out: Array[Unit] = []
	for wreck in _wrecks:
		if not wreck.falling:
			out.append(wreck.unit)
	return out


func remove(unit: Unit) -> void:
	units.erase(unit)
	unit_removed.emit(unit)
	unit.queue_free()


## It is no longer part of the battle and drives off across the edge of the map.
func let_go(unit: Unit) -> void:
	units.erase(unit)
	unit.alive = false
	unit.set_selected(false)
	unit_removed.emit(unit)
	_leaving.append({"unit": unit, "time": LEAVES})


func _tick_leaving(delta: float) -> void:
	for entry: Dictionary in _leaving.duplicate():
		var unit: Unit = entry.unit
		entry.time -= delta
		unit.drive_off(delta)
		if entry.time <= 0.0:
			_leaving.erase(entry)
			unit.queue_free()


func spawn(id: String, at: Vector3, facing := INF) -> Unit:
	var unit := Unit.new()
	add_child(unit)
	var side: String = UnitCatalog.UNITS[id].faction
	unit.setup(self, id, at, facing if facing != INF else -PI / 2 if side == "nato" else PI / 2)
	unit.spotted = side == player or player == ""
	unit.visible = true
	units.append(unit)
	unit_added.emit(unit)
	return unit


func _process(delta: float) -> void:
	if data == null:
		return
	delta = minf(delta, 0.05)
	if preparing:
		for unit in units:
			unit.wait(delta)
		fog.tick(delta, _eyes() + deployment.eyes(player))
		return
	clock += delta
	weather.tick(delta)
	navigator.tick()
	world.damage.tick(delta)
	for unit: Unit in units.duplicate():
		if unit.alive:
			unit.tick(delta)
	shells.tick(delta)
	supports.tick(delta)
	tick_walls(delta)
	bury_the_dead()
	_tick_leaving(delta)
	_tick_wrecks(delta)
	if not over:
		_tick_points(delta)
		for commander in commanders:
			commander.tick(delta)
		deployment.tick()
	for side: String in _deploy_wait:
		_deploy_wait[side] = maxf(_deploy_wait[side] - delta, 0.0)
	if player != "":
		for unit in units:
			unit.spotted = unit.faction == player or unit.seen_until[player] > clock
		fog.tick(delta, _eyes())


func _exit_tree() -> void:
	if navigator:
		navigator.finish()


func _eyes() -> Array:
	var sight := weather.sight()
	var eyes := [[bases[player], 130.0 * sight]]
	for unit in units:
		if unit.faction == player and not unit.inert and unit.building <= 0.0:
			eyes.append([unit.position, unit.def.vision * sight])
	for point in points:
		if point.owner == player:
			eyes.append([point.position, 95.0 * sight])
	eyes.append_array(supports.eyes(player))
	return eyes


# --- Points and victory -----------------------------------------------------

func _tick_points(delta: float) -> void:
	var held := held_points()
	for side: String in sides:
		if mission == null or mission.pays(side):
			sides[side].earn(held[side], delta)
		sides[side].rest(delta)
	for point in points:
		var change := point.advance(crews(point), delta)
		if change != "":
			point_changed.emit(point, change)
			if change != "neutral":
				notice.emit(Words.t("%s captured %s") % [UnitCatalog.side_name(change), point.title], change)
				if player != "":
					sound.ui("captured" if change == player else "lost")
	_show_flags()
	if mission:
		mission.tick(delta)
		return
	SideState.bleed(sides.nato, sides.russia, held.nato, held.russia, delta)
	for side: String in sides:
		var crushed: bool = sides[side].tickets <= 0.0
		if crushed:
			finish(UnitCatalog.opponent(side))
			return


## Vehicles of each side that count at a point. Helicopters, defences and trucks do not.
func crews(point: CapturePoint) -> Dictionary:
	var out := {"nato": 0, "russia": 0}
	for unit in units:
		if unit.alive and not unit.airborne and unit.fights() and Vector2(unit.position.x - point.position.x, unit.position.z - point.position.z).length() < CapturePoint.RADIUS:
			out[unit.faction] += 1
	return out


func held_points() -> Dictionary:
	var out := {"nato": 0, "russia": 0}
	for point in points:
		if point.owner != "":
			out[point.owner] += 1
	return out


func finish(winner: String) -> void:
	over = true
	ended.emit(winner)


# --- Reinforcements ---------------------------------------------------------

func count(side: String) -> int:
	var total := 0
	for unit in units:
		if unit.faction == side and unit.alive and unit.fights():
			total += 1
	return total


func can_deploy(id: String) -> bool:
	var def: Dictionary = UnitCatalog.UNITS[id]
	return not over and not preparing and sides[def.faction].supply >= sides[def.faction].price(id) and count(def.faction) < SideState.UNIT_LIMIT and _deploy_wait[def.faction] <= 0.0 \
		and (mission == null or mission.lets_deploy(def.faction))


func deploy(id: String) -> Unit:
	if not can_deploy(id):
		return null
	var def: Dictionary = UnitCatalog.UNITS[id]
	sides[def.faction].spend(sides[def.faction].price(id))
	_deploy_wait[def.faction] = DEPLOY_DELAY
	var at: Vector3 = bases[def.faction]
	for slot in navigator.formation(at, 24, 14.0):
		var free := true
		for unit in units:
			if unit.position.distance_to(slot) < 11.0:
				free = false
				break
		if free:
			at = slot
			break
	var unit := spawn(id, at)
	_book(unit)
	return unit


# --- Seeing -----------------------------------------------------------------

func sees(side: String, unit: Unit) -> bool:
	return unit.faction == side or unit.seen_until[side] > clock


func in_view(from: Vector3, to: Vector3) -> bool:
	return data.building_between(from, to, world.damage.collapsed) == 0 and not data.hill_between(from, to)


func clear_shot(shooter: Unit, enemy: Unit) -> bool:
	var key := shooter.get_instance_id() * 100003 + enemy.get_instance_id()
	var known: Array = _lines.get(key, [])
	if not known.is_empty() and known[0] > clock:
		return known[1]
	if _lines.size() > 1500:
		_lines.clear()
	var open := in_view(shooter.position + Vector3.UP * shooter.aim_height(), enemy.aim_point())
	_lines[key] = [clock + 0.25, open]
	return open


## Refresh which enemies this unit can see right now.
func look_around(unit: Unit) -> void:
	var rival := UnitCatalog.opponent(unit.faction)
	for enemy in units:
		if enemy.faction != rival or not enemy.alive or enemy.seen_until[unit.faction] > clock + SEEN_FOR * 0.6:
			continue
		var distance := unit.position.distance_to(enemy.position)
		var on_radar: bool = enemy.airborne and distance < unit.def.get("radar", 0.0)
		var reach: float = unit.def.vision * weather.sight(data.lamp_at(enemy.position)) * (enemy.def.get("hidden", 1.0) if not enemy.revealed else 1.0)
		if on_radar or (distance < reach and (distance < 40.0 or clear_shot(unit, enemy))):
			enemy.seen_until[unit.faction] = FOR_GOOD if enemy.inert else clock + SEEN_FOR


func pick_target(unit: Unit) -> Unit:
	var best: Unit = null
	var best_score := INF
	for enemy in units:
		if enemy.faction == unit.faction or not enemy.alive or not enemy.is_worth_a_shot() or not sees(unit.faction, enemy):
			continue
		var weapon := unit.weapon_for(enemy)
		if weapon.is_empty():
			continue
		var distance := unit.position.distance_to(enemy.position)
		if distance > weapon.range or distance < weapon.get("minimum", 0.0):
			continue
		var score := distance + enemy.health / enemy.max_health * 40.0
		var travel := (enemy.position - unit.position).normalized()
		var plate := Ballistics.plate(enemy.def.armour, Ballistics.facing(enemy.forward(), travel))
		if not unit.def.weapons.any(func(w: Dictionary) -> bool: return Ballistics.damage(1.0, w.penetration, plate) > 0.0):
			score += 160.0
		if unit.airborne and enemy.def.has("radar"):
			score -= 60.0
		if enemy.def.role == "store":
			score += LAST_TARGET
		if enemy == unit.target:
			score -= 35.0
		if score < best_score and (weapon.kind in ["howitzer", "sam"] or clear_shot(unit, enemy)):
			best_score = score
			best = enemy
	return best


# --- Shooting ---------------------------------------------------------------

func fire(unit: Unit, weapon: Dictionary, target: Unit) -> void:
	var from := unit.view.launch_position() if weapon.kind == "missile" else unit.view.muzzle_position()
	var distance := from.distance_to(target.position)
	var aim := target.aim_point()
	if not weapon.kind in ["missile", "sam"]:
		aim += (target.flight.velocity if target.airborne else target.forward() * target.speed) * (distance / weapon.velocity)
		var error := deg_to_rad(weapon.spread) * distance * (1.0 + minf(absf(unit.speed) / 14.0, 0.9)) / (1.0 + unit.rank * 0.15)
		if weapon.kind == "howitzer":
			error = weapon.spread * (0.5 + distance / weapon.range)
			aim = data.on_ground(aim)
		error *= weather.scatter()
		aim += Vector3(randfn(0.0, 0.5), randfn(0.0, 0.18) if weapon.kind != "howitzer" else 0.0, randfn(0.0, 0.5)) * error
	shells.launch(unit, weapon, from, aim, target, weapon.kind == "sam" and randf() < FLARES_WORK)
	unit.revealed = true
	unit.seen_until[UnitCatalog.opponent(unit.faction)] = maxf(unit.seen_until[UnitCatalog.opponent(unit.faction)],
		clock + (2.4 if _heard(unit) else 0.0))
	if not unit.spotted:
		return
	var way := (aim - from).normalized() if weapon.kind != "howitzer" else (unit.forward() + Vector3.UP).normalized()
	match String(weapon.kind):
		"cannon":
			fx.muzzle(from, way, 1.25)
			sound.at("cannon", from, 0.0)
		"howitzer":
			fx.muzzle(from, way, 1.6)
			sound.at("howitzer", from, 2.0)
		"missile", "sam":
			fx.muzzle(from, way, 0.6)
			sound.at("missile", from, -2.0)
		_:
			fx.muzzle(from, way, 0.36)
			sound.at("autocannon", from, -7.0)


func fire_at_flyer(unit: Unit, weapon: Dictionary, flyer: Flyer) -> void:
	var from := unit.view.muzzle_position()
	shells.launch(unit, weapon, from, flyer.aim_point(), flyer, randf() < FLARES_WORK)
	if unit.spotted:
		fx.muzzle(from, Vector3.UP, 0.7)
		sound.at("missile", from, 0.0)


## A SAM reached its target.
func intercept(victim: Object, weapon: Dictionary, shooter: Unit, at: Vector3, travel: Vector3) -> void:
	if victim is Unit:
		strike(victim, weapon, shooter, "", travel, at, 0.0)
	elif victim is Flyer:
		fx.explosion(at, 1.1, false)
		sound.at("explosion", at, 1.0)
		supports.shot_at(victim, weapon.damage, shooter)


## A shot gives the position away to anyone reasonably close.
func _heard(unit: Unit) -> bool:
	for enemy in units:
		if enemy.faction != unit.faction and enemy.position.distance_to(unit.position) < enemy.def.vision * 1.15:
			return true
	return false


func strike(unit: Unit, weapon: Dictionary, shooter: Unit, _side: String, travel: Vector3, at: Vector3, distance: float) -> void:
	if weapon.has("splash"):
		burst(at, weapon, shooter, _side)
		return
	var side := Ballistics.facing(unit.forward(), travel)
	var penetration: float = weapon.penetration if weapon.kind == "missile" else Ballistics.penetration_at(weapon.penetration, distance, weapon.range)
	var amount := Ballistics.damage(weapon.damage, penetration, Ballistics.plate(unit.def.armour, side))
	var wall := _shelter(unit, travel)
	if wall:
		var bare := minf(amount, unit.health)
		amount *= wall.def.cover
		sides[wall.faction].ledger.deal(wall.id, _worth(unit, bare - minf(amount, unit.health)))
	var big: bool = weapon.kind != "autocannon"
	if unit.spotted:
		if amount <= 0.0:
			fx.sparks(at, 9 if big else 3, 20.0, Color(1.0, 0.9, 0.6))
			sound.at("ricochet", at, -4.0 if big else -14.0)
			if big and _concerns_player(unit, shooter):
				floated.emit(at, Words.t("BOUNCE"), Color(0.85, 0.85, 0.95))
		else:
			fx.sparks(at, 16 if big else 4, 18.0)
			if big:
				fx.explosion(at, 0.75, false)
				sound.at("hit", at, 0.0)
				if _concerns_player(unit, shooter):
					var why := "COVER" if wall else "FLANK" if side != Ballistics.Facing.FRONT and not unit.inert else ""
					floated.emit(at, "-%d%s" % [int(amount), "  " + Words.t(why) if why else ""],
						Color(1.0, 0.78, 0.35) if unit.faction != player else Color(1.0, 0.45, 0.4))
	_wound(unit, amount, shooter)


## The sandbags that a vehicle stands behind, or null.
func _shelter(unit: Unit, travel: Vector3) -> Unit:
	if unit.inert or unit.airborne or absf(unit.speed) > 0.5:
		return null
	for wall in units:
		if wall.alive and wall.def.has("cover") and wall.building <= 0.0 and wall.stops(unit.position, -travel, BEHIND):
			return wall
	return null


## Damage as a share of the price.
func _worth(unit: Unit, damage: float) -> float:
	return damage / unit.max_health * unit.def.cost


## Vehicles flatten the sandbags of the enemy, and its tank traps while they are being built. Those that are ready hold up either side.
func tick_walls(delta: float) -> void:
	for wall in units:
		if not wall.inert or not wall.alive:
			continue
		for unit in units:
			if unit.fixed or unit.airborne or not unit.alive or absf(unit.speed) < 0.3 or not wall.touches(unit):
				continue
			if wall.def.has("holds") and wall.building <= 0.0:
				_wound(wall, BREAK_THROUGH * delta, unit)
			elif unit.faction != wall.faction:
				_wound(wall, wall.health, unit)


func _concerns_player(unit: Unit, shooter: Unit) -> bool:
	return player != "" and (unit.faction == player or (is_instance_valid(shooter) and shooter.faction == player))


## Returns the health that it takes.
func _wound(unit: Unit, amount: float, shooter: Unit) -> float:
	if amount <= 0.0 or not unit.alive or unit.delivered:
		return 0.0
	var real := minf(amount, unit.health)
	unit.suffer(amount, shooter)
	if is_instance_valid(shooter) and shooter.faction != unit.faction and not unit.inert:
		shooter.credit(real)
		sides[shooter.faction].damage_dealt += real
		sides[shooter.faction].ledger.deal(shooter.id, _worth(unit, real))
	if not unit.alive:
		unit.set_meta("killer", shooter if is_instance_valid(shooter) else null)
	return real


func burst(at: Vector3, weapon: Dictionary, shooter: Unit, side: String) -> void:
	var radius: float = weapon.get("splash", 6.0)
	at = data.on_ground(at)
	if player == "" or _visible_spot(at) or radius >= HUGE:
		fx.explosion(at, radius / 8.5)
		sound.at(weapon.get("sound", "explosion"), at, 2.0)
	for unit in units:
		if not unit.alive or (unit.faction == side and weapon.get("safe", false)):
			continue
		var gap := maxf(unit.position.distance_to(at) - unit.radius * 0.6, 0.0)
		var amount := Ballistics.splash(weapon.damage, gap, radius)
		if amount > 0.0:
			var real := _wound(unit, Ballistics.damage(amount, weapon.penetration, unit.def.armour.rear), shooter)
			if weapon.has("strike") and unit.faction != side and not unit.inert:
				sides[side].ledger.deal(weapon.strike, _worth(unit, real))
	world.props.crush(at, radius * 0.7, Vector3.ZERO)
	_shake_buildings(at, weapon.damage * 0.45, radius)


## Hits the buildings around an explosion at a few places. Huge ones do it close together and evenly all around,
## so that no house is left out, and hurt those further away less.
func _shake_buildings(at: Vector3, amount: float, radius: float) -> void:
	var huge := radius >= HUGE
	var rings := {0.3: 8, 0.55: 14, 0.8: 21} if huge else {0.6: 4}
	_damage_building(data.building_at(at), amount)
	for share: float in rings:
		var count: int = rings[share]
		for n in count:
			var a := TAU * n / count if huge else TAU * (n + 1) / (count + 1)
			_damage_building(data.building_at(at + Vector3(cos(a), 0, sin(a)) * radius * share), Ballistics.splash(amount * 0.6, share, 1.0) if huge else amount)


func _visible_spot(at: Vector3) -> bool:
	for eye: Array in _eyes():
		if eye[0].distance_to(at) < eye[1] + 60.0:
			return true
	return false


func miss(at: Vector3, weapon: Dictionary) -> void:
	if weapon.has("splash"):
		return
	if weapon.kind == "autocannon":
		fx.dust(at, 0.9, Vector3.UP * 3.0, kicked_up(Color(0.6, 0.5, 0.48)))
	else:
		fx.explosion(at, 0.7)
		sound.at("impact", at, -3.0)


func hit_building(id: int, at: Vector3, weapon: Dictionary) -> void:
	if weapon.kind == "autocannon":
		fx.dust(at, 0.8, Vector3.UP * 1.5, Color(0.72, 0.62, 0.60))
	else:
		fx.explosion(at, 0.8, false)
		fx.debris(at, 8, 9.0, Color(0.55, 0.45, 0.42), 0.6)
		sound.at("impact", at, 0.0)
	_damage_building(id, weapon.damage)


func _damage_building(id: int, amount: float) -> void:
	if not world.damage.hit(id, amount):
		return
	var centre := Vector3(data.building_value(id, MapData.Building.X), data.building_value(id, MapData.Building.GROUND), data.building_value(id, MapData.Building.Z))
	fx.collapse(centre, data.building_value(id, MapData.Building.RADIUS), data.building_value(id, MapData.Building.TOP))
	sound.at("collapse", centre, 4.0)
	navigator.open_building(id)


func crush(unit: Unit, at: Vector3) -> void:
	for hit in world.props.crush(at, unit.def.width * 0.5 * UnitCatalog.SCALE, unit.forward() * signf(unit.speed)):
		if not unit.spotted:
			continue
		var kind: String = hit.kind
		if kind.begins_with("car"):
			fx.sparks(hit.position + Vector3.UP, 8, 9.0)
			fx.debris(hit.position + Vector3.UP, 6, 7.0, Color(0.5, 0.5, 0.56), 0.35)
			sound.at("crush", hit.position, -2.0)
		elif kind.begins_with("tree") or kind == "bush":
			for i in 5:
				fx.dust(hit.position + Vector3.UP * (1.0 + i * 0.7), 1.1, Vector3.UP * 1.5, Color(0.16, 0.36, 0.15))
			sound.at("branch", hit.position, -9.0)
		else:
			fx.sparks(hit.position + Vector3.UP * 3.0, 10, 8.0, Color(1.0, 0.85, 0.5))
			sound.at("crush", hit.position, -8.0)


## Dust turns into spray on wet ground and into powder on snow.
func kicked_up(dust: Color) -> Color:
	return dust.lerp(Color(0.47, 0.45, 0.54), weather.wet * 0.7).lerp(Color(0.88, 0.90, 0.96), smoothstep(0.1, 0.6, weather.cover) * 0.9)


# --- Movement help ----------------------------------------------------------

func separation(unit: Unit) -> Vector3:
	var push := Vector3.ZERO
	for other in units:
		if other == unit or not other.alive or other.inert or other.airborne != unit.airborne:
			continue
		var away := unit.position - other.position
		away.y = 0.0
		var limit := unit.radius + other.radius + APART
		var distance := away.length()
		if distance < limit:
			if distance < 0.05:
				away = Vector3(randf() - 0.5, 0, randf() - 0.5)
				distance = maxf(away.length(), 0.01)
			var yield_ := 1.0 if unit.is_moving() == other.is_moving() else (0.55 if unit.is_moving() else 1.5)
			if unit.right_of_way() != other.right_of_way() and unit.faction == other.faction and not other.fixed:
				yield_ = 0.25 if unit.right_of_way() > other.right_of_way() else 3.0  # Trucks go first, and whoever backs out goes last.
			push += away / distance * (limit - distance) * 2.6 * yield_
	return push.limit_length(9.0)


func is_friendly_ground(unit: Unit) -> bool:
	if unit.position.distance_to(bases[unit.faction]) < HQ_RADIUS:
		return true
	for point in points:
		if point.owner == unit.faction and point.position.distance_to(unit.position) < CapturePoint.RADIUS * 1.3:
			return true
	return false


# --- Losses -----------------------------------------------------------------

func bury_the_dead() -> void:
	for i in range(units.size() - 1, -1, -1):
		var unit := units[i]
		if unit.alive:
			continue
		units.remove_at(i)
		_block(unit, false)
		if not unit.cargo and unit.def.role != "store":  # Nobody bought the trucks of a convoy and the target of a raid.
			sides[unit.faction].ledger.lose(unit.id)
		if unit.inert:
			_break_up(unit)
			continue
		if unit.rank > 0 and unit.fights():
			_fallen.append({"faction": unit.faction, "id": unit.id, "rank": unit.rank, "dealt": unit.dealt})
		var killer: Unit = unit.get_meta("killer") if unit.has_meta("killer") and is_instance_valid(unit.get_meta("killer")) else null
		if not unit.fixed:
			sides[unit.faction].lose_unit(unit.def.cost)
			sides[UnitCatalog.opponent(unit.faction)].kills += 1
		if unit.airborne:
			sides[UnitCatalog.opponent(unit.faction)].helicopters += 1
		unit_lost.emit(unit, killer)
		_wreck(unit)
		if unit.def.role == "store":
			burst(unit.position, RaidMission.BLAST, killer, "")
			fx.blaze(unit.position, RaidMission.BLAZE)


## Sandbags and tank traps leave no wreck.
func _break_up(wall: Unit) -> void:
	if wall.spotted:
		var steel: bool = wall.def.has("holds")
		var along: Vector3 = wall.forward().cross(Vector3.UP) * wall.def.width * 0.3 * UnitCatalog.SCALE
		for n: int in [-1, 0, 1]:
			var at: Vector3 = wall.position + along * n + Vector3.UP
			fx.debris(at, 7, 8.0, Color(0.30, 0.25, 0.27) if steel else Color(0.62, 0.52, 0.36), 0.5)
			fx.dust(at, 1.6, Vector3.UP * 1.4, kicked_up(Color(0.6, 0.5, 0.42)))
		sound.at("crush", wall.position, 0.0)
	unit_removed.emit(wall)
	wall.queue_free()


func _wreck(unit: Unit) -> void:
	unit.set_selected(false)
	unit.lights_out()
	unit.view.paint("burnt", 1.0)
	unit.view.paint("flash", 0.0)
	var at := unit.position + Vector3.UP * 2.0
	if unit.spotted:
		fx.explosion(at, 1.9)
		sound.at("destroyed", at, 4.0)
	var turret := unit.view.turret if not unit.airborne else null
	if turret and randf() < 0.75:
		turret.reparent(self)
		_turrets.append({"node": turret, "velocity": Vector3(randf_range(-4, 4), randf_range(15, 24), randf_range(-4, 4)),
			"spin": Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)), "rest": false})
	_wrecks.append({"unit": unit, "turret": turret, "age": 0.0, "puff": 0.0, "seen": unit.spotted,
		"falling": unit.airborne, "drop": unit.flight.velocity if unit.airborne else Vector3.ZERO})


func _tick_crash(w: Dictionary, unit: Unit, delta: float) -> void:
	w.drop.y -= 15.0 * delta
	unit.position += w.drop * delta
	unit.rotate(Vector3.UP, 4.2 * delta)
	unit.view.animate(delta * 0.4, 0.0, 0.0)
	if w.seen and randf() < delta * 30.0:
		fx.flame(unit.position, 1.0)
	var id := data.building_at(unit.position)
	if unit.position.y <= unit.flight.roof(unit.position, world.damage.collapsed) + 1.5:
		w.falling = false
		w.age = 0.0
		if w.seen:
			fx.explosion(unit.position, 2.0)
			sound.at("destroyed", unit.position, 4.0)
		if id > 0:
			_damage_building(id, 420.0)
		world.props.crush(unit.position, 6.0, Vector3.ZERO)


func _tick_wrecks(delta: float) -> void:
	for t in _turrets:
		if t.rest or not is_instance_valid(t.node):
			continue
		var node: Node3D = t.node
		t.velocity.y -= 24.0 * delta
		node.position += t.velocity * delta
		node.rotate(Vector3.RIGHT, t.spin.x * delta)
		node.rotate(Vector3.FORWARD, t.spin.z * delta)
		if randf() < delta * 24.0:
			fx.flame(node.position, 0.8)
		var floor_ := data.height(node.position.x, node.position.z) + 1.0
		if node.position.y < floor_ and t.velocity.y < 0.0:
			node.position.y = floor_
			if t.velocity.y < -7.0:
				t.velocity = Vector3(t.velocity.x * 0.5, -t.velocity.y * 0.25, t.velocity.z * 0.5)
				t.spin *= 0.4
				fx.explosion(node.position, 0.5)
				sound.at("impact", node.position, -4.0)
			else:
				t.rest = true
	for i in range(_wrecks.size() - 1, -1, -1):
		var w := _wrecks[i]
		w.age += delta
		w.puff -= delta
		var unit: Unit = w.unit
		if w.falling:
			_tick_crash(w, unit, delta)
		if w.puff <= 0.0 and w.age < WRECK_TIME - 6.0 and w.seen:
			w.puff = 0.16 + w.age * 0.006
			fx.smoke(unit.position + Vector3.UP * 3.4, 1.7, Color(0.27, 0.23, 0.30), 6.5)
			if w.age < 18.0:
				fx.flame(unit.position + Vector3.UP * 2.6, 1.15)
		if w.age > WRECK_TIME - 5.0:
			unit.position.y -= delta * 1.1
			if is_instance_valid(w.turret) and w.turret.get_parent() == self:
				w.turret.position.y -= delta * 1.1
		if w.age > WRECK_TIME:
			if is_instance_valid(w.turret):
				w.turret.queue_free()
			unit.queue_free()
			_wrecks.remove_at(i)
	_turrets = _turrets.filter(func(t: Dictionary) -> bool: return is_instance_valid(t.node) and not t.rest)
