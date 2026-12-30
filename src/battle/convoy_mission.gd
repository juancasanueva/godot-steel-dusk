class_name ConvoyMission
extends Mission
## Trucks drive along a road across the map. Enough of them have to get through before the time is up.
## They keep to the road by themselves, one behind the other. They wait before every flag that their side does not have yet, and when they see an enemy ahead.

## CAREFUL waits for flags and enemies, HALT for the player, and DASH for nobody until the way is clear again.
enum Will { CAREFUL, HALT, DASH }

## The flags on the road of each side, the last one being the goal, and how strong the waves of the enemy are then.
const PLACES := {
	"leer": {"nato": {"road": "BCD", "strength": 1.6}, "russia": {"road": "ECA", "strength": 1.5}},
	"wismar": {"nato": {"road": "ACD", "strength": 1.5}, "russia": {"road": "ECB", "strength": 0.8}},
}
const TRUCKS := 6
const NEEDED := 3
const TIME := 480.0  ## Seconds until the convoy has to be there.
const GATHERS := 45.0  ## Seconds until it leaves.
const SOON := 60.0  ## The end is announced this long before.
const HEAD_START := 900.0  ## Supply that its side has on top of the usual budget. The waves of the enemy make up for it later.
const WAVES: Array[Dictionary] = [{"time": 90.0, "supply": 200.0}, {"time": 170.0, "supply": 300.0}, {"time": 250.0, "supply": 400.0}]  ## Extra supply of the enemy.
# Metres.
const GAP := 17.0  ## Between two trucks.
const CLOSE := 11.0  ## The same while they flee.
const AHEAD := 150.0  ## The part of the road that has to be clear.
const WARNED := 36.0  ## They stop this far before the circle of a strike.
const BEFORE := 100.0  ## They wait this far before a flag.
const SHAKEN := 15.0  ## Strikes do damage this far outside their circle.
const ARRIVED := 26.0
const TWICE := 9.0  ## Parts of the road that are closer to each other lead nowhere.
const LOOK := 0.25  ## Seconds between two looks at the road.

var road := PackedVector3Array()  ## Deployment.STEP metres between two places.
var flags: Array[CapturePoint] = []  ## Those that the road passes.
var trucks: Array[Unit] = []  ## On the road, the first one in front.
var arrived := 0
var lost := 0
var leaves := GATHERS  ## Seconds until the convoy sets off.
var will := Will.CAREFUL
var danger := false  ## Whether it sees an enemy ahead.
var shut := false  ## Whether it has come to a flag that is not in the hands of its side.

var _look := 0.0
var _at := {}  ## Flag to its place on the road.


func _init(battle: Battle, faction: String, along: String, way := PackedVector3Array()) -> void:
	super(battle, faction)
	left = TIME
	for id in along:
		flags.append(_flag(id))
	goal = flags[-1]
	road = way if not way.is_empty() else _plan()
	for flag in flags:
		_at[flag] = place_at(flag.position)


static func at_place(battle: Battle, place: String, faction: String) -> ConvoyMission:
	var out := ConvoyMission.new(battle, faction, PLACES[place][faction].road)
	out.strength = PLACES[place][faction].strength
	battle.sides[faction].supply += HEAD_START
	return out


## The way from the headquarters past every flag, without the detours into dead ends that this brings along.
func _plan() -> PackedVector3Array:
	var way := PackedVector3Array()
	var from: Vector3 = _battle.bases[side]
	for flag in flags:
		way.append_array(_battle.navigator.find_path(from, flag.position))
		from = flag.position
	way = Deployment.paced(way)
	var out := PackedVector3Array()
	var i := 0
	while i < way.size():
		out.append(way[i])
		var next := i + 1
		for k in range(way.size() - 1, i + 1, -1):
			if way[k].distance_to(way[i]) < TWICE:
				next = k
				break
		i = next
	return out


# --- What the player reads --------------------------------------------------

func title() -> String:
	return "Bring the convoy through"


func task() -> String:
	return Words.t("Open the road to %s for the convoy") % goal.title


func briefing() -> Array[String]:
	return [Words.t("%d trucks with supplies have to reach %s within %d minutes. %d of them are enough.") % [TRUCKS, goal.title, roundi(TIME / 60.0), NEEDED],
		"The trucks drive by themselves but have no weapons. They wait before every flag on their road until it is yours, and when they see enemies ahead."]


func outcome(_winner: String) -> String:
	return Words.t("%d of %d trucks have arrived") % [arrived, TRUCKS]


static func tell(saved: Dictionary) -> String:
	return Words.t("Mission in progress. %d of %d trucks have arrived, %d are lost.") % [saved.arrived, TRUCKS, saved.lost]


# --- Storing ----------------------------------------------------------------

func to_save() -> Dictionary:
	return super().merged({"kind": "convoy", "flags": "".join(flags.map(func(flag: CapturePoint) -> String: return flag.id)), "road": road,
		"arrived": arrived, "lost": lost, "leaves": leaves, "will": will})


static func stored(battle: Battle, saved: Dictionary) -> ConvoyMission:
	var out := ConvoyMission.new(battle, saved.side, saved.flags, saved.road)
	out.arrived = saved.arrived
	out.lost = saved.lost
	out.leaves = saved.leaves
	out.will = saved.will
	for unit in battle.units:
		if unit.cargo and _gap(unit, out.goal.position) < ARRIVED:
			unit.delivered = true
		elif unit.cargo:
			unit.held = true
			out.trucks.append(unit)
			if out.leaves <= 0.0:
				unit.follow(out.road)
	out._line_up()
	return out


# --- Rules ------------------------------------------------------------------

func length() -> float:
	return TIME


func waves() -> Array[Dictionary]:
	return WAVES


## A strong commander is hard enough to get past without more supply than others.
func _share(factor: float) -> float:
	return minf(factor, 1.0)


## The next flag on the road that is not in its hands.
func focus() -> CapturePoint:
	var place := place_at(trucks[0].position) if not trucks.is_empty() else 0
	for flag in flags:
		if not flag.belongs_to(side) and _at[flag] > place:
			return flag
	return goal


## Trucks cannot drive around a defence that stands on their road.
func blocks(def: Dictionary, at: Vector3) -> bool:
	var place := place_at(at)
	var spot := Vector2(at.x, at.z)
	var gap := INF
	for i in range(maxi(place - 1, 0), mini(place + 1, road.size() - 1)):
		gap = minf(gap, Geometry2D.get_closest_point_to_segment(spot, Vector2(road[i].x, road[i].z), Vector2(road[i + 1].x, road[i + 1].z)).distance_to(spot))
	return gap < Unit.girth(def) + Unit.girth(UnitCatalog.UNITS[Deployment.of(side, "truck")]) + Battle.APART


## The trucks gather on the first part of the road.
func start() -> void:
	var id := Deployment.of(side, "truck")
	for i in TRUCKS:
		var place := clampi(roundi((TRUCKS - i) * GAP / Deployment.STEP), 0, road.size() - 2)
		var way := road[place + 1] - road[place]
		var facing := atan2(-way.x, -way.z)
		var spot := _battle.deployment.fit(id, road[place], facing, [], GAP)
		var truck := _battle.spawn(id, spot if spot != Vector3.INF else road[place], facing)
		truck.held = true
		trucks.append(truck)


func tick(delta: float) -> void:
	var before := _count_down(delta)
	if _passes(before, SOON):
		_battle.notice.emit("One minute left for the convoy", side)
	if leaves > 0.0:
		leaves -= delta
		if leaves <= 0.0:
			_set_off()
	_count()
	_look -= delta
	if _look <= 0.0 and leaves <= 0.0 and not trucks.is_empty():
		_look = LOOK
		_line_up()
		_drive()
	if trucks.is_empty() or left <= 0.0 or arrived + trucks.size() < NEEDED:
		_battle.finish(side if arrived >= NEEDED else UnitCatalog.opponent(side))


func _set_off() -> void:
	leaves = 0.0
	_battle.notice.emit("The convoy sets off", side)
	for truck in trucks:
		truck.follow(road)


func _count() -> void:
	for truck: Unit in trucks.duplicate():
		if not truck.alive:
			trucks.erase(truck)
			lost += 1
		elif _gap(truck, goal.position) < ARRIVED:
			trucks.erase(truck)
			arrived += 1
			truck.held = false
			truck.delivered = true
			truck.command_move(_battle.navigator.formation(goal.position, TRUCKS + 1, 10.0)[arrived])
			_battle.notice.emit(Words.t("%d of %d trucks have arrived") % [arrived, TRUCKS], side)


## Halts the convoy, lets it go on, or sends it through in spite of the enemy ahead.
func press() -> void:
	if leaves > 0.0:
		_set_off()
		return
	match state():
		"drives":
			will = Will.HALT
		"waits", "shut":
			will = Will.DASH
		"halted":
			will = Will.CAREFUL
	_look = 0.0


## What the convoy is doing: "gathers", "drives", "waits" for enemies ahead to go, finds the road "shut" at a flag, or is "halted" by the player.
func state() -> String:
	if leaves > 0.0:
		return "gathers"
	if will == Will.HALT:
		return "halted"
	if will == Will.DASH:
		return "drives"
	return "waits" if danger else "shut" if shut else "drives"


# --- Driving ----------------------------------------------------------------

## The place of the road that is closest to something.
func place_at(at: Vector3) -> int:
	var best := 0
	var least := INF
	for i in road.size():
		var gap := road[i].distance_squared_to(at)
		if gap < least:
			least = gap
			best = i
	return best


func place_of(flag: CapturePoint) -> int:
	return _at[flag]


## The part of the road that it still has before it.
func ahead() -> PackedVector3Array:
	return road.slice(place_at(trucks[0].position)) if not trucks.is_empty() else road


func _line_up() -> void:
	var places := {}
	for truck in trucks:
		places[truck] = place_at(truck.position)
	trucks.sort_custom(func(a: Unit, b: Unit) -> bool: return places[a] > places[b])


## The first truck decides, and the others follow. All of them get out of the circle of a strike and stop before one.
func _drive() -> void:
	danger = _is_covered(trucks[0])
	shut = _is_shut()
	if will == Will.DASH and not danger and not shut:
		will = Will.CAREFUL
	var flees := -1  # The last truck in the circle of a strike. Those in front of it have to make room.
	for i in trucks.size():
		if _battle.supports.is_marked(trucks[i].position, SHAKEN):
			flees = i
	for i in trucks.size():
		var truck := trucks[i]
		var gap := truck.position.distance_to(trucks[i - 1].position) if i > 0 else INF
		if i <= flees:
			truck.held = gap < CLOSE
		else:
			truck.held = gap < GAP or (i == 0 and state() != "drives") or _strike_ahead(truck)


func _is_shut() -> bool:
	var next := focus()
	return not next.belongs_to(side) and _at[next] - place_at(trucks[0].position) < BEFORE / Deployment.STEP


func _strike_ahead(truck: Unit) -> bool:
	var place := place_at(truck.position)
	for i in range(place + 1, mini(place + int(WARNED / Deployment.STEP) + 1, road.size())):
		if _battle.supports.is_marked(road[i], SHAKEN):
			return true
	return false


## Whether it sees an enemy in front that can hit the next part of the road.
func _is_covered(truck: Unit) -> bool:
	var place := place_at(truck.position)
	for enemy in _battle.units:
		if enemy.faction == side or not enemy.alive or enemy.airborne or enemy.building > 0.0 or not _battle.sees(side, enemy):
			continue
		var weapon := UnitCatalog.weapon_against(enemy.def, false)
		if weapon.is_empty() or weapon.kind == "howitzer":
			continue
		for i in range(place + 2, mini(place + int(AHEAD / Deployment.STEP), road.size()), 3):
			var way := road[i] - truck.position
			if way.dot(enemy.position - truck.position) > 0.0 and road[i].distance_to(enemy.position) < weapon.range \
					and _battle.in_view(enemy.position + Vector3.UP * enemy.aim_height(), road[i] + Vector3.UP * 2.5):
				return true
	return false
