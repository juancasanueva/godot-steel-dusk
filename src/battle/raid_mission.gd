class_name RaidMission
extends Mission
## A small force without reinforcements destroys fuel stores behind enemy lines and leaves through a marked place at the edge of the map.
## The enemy knows nothing at first. Whoever is seen for a while, hits a store or takes a flag raises the alarm. See Warden for what follows.

enum Stage { STRIKE, LEAVE }

## The flag at the stores and the way out for the side that attacks, and how strong the waves of the enemy are then.
const PLACES := {
	"fulda": {"nato": {"point": "D", "out": Vector2(0, -734), "strength": 1.1}, "russia": {"point": "E", "out": Vector2(0, 734), "strength": 0.7}},
	"straubing": {"nato": {"point": "E", "out": Vector2(-20, 734), "strength": 0.6}, "russia": {"point": "A", "out": Vector2(40, 734), "strength": 1.25}},
}
const STORES := 3
const TIME := 480.0  ## Seconds until everybody has to be out.
const SOON := 60.0  ## The end is announced this long before.
const HEAD_START := 500.0  ## Supply that the raiders have on top of the usual budget, because they get nothing later.
const HELICOPTERS := 2  ## As many can come along.
const NOTICES := 12.0  ## Seconds for which the enemy has to see somebody before it raises the alarm.
const FORGETS := 40.0  ## Seconds until it no longer thinks about what it has seen.
const WAVES: Array[Dictionary] = [{"time": 25.0, "supply": 200.0}, {"time": 70.0, "supply": 250.0}, {"time": 120.0, "supply": 300.0}, {"time": 180.0, "supply": 300.0}]  ## Extra supply of the enemy, counted from the alarm.
# Metres.
const OUT := 38.0  ## Whoever comes this close to the way out is safe.
const NEAREST := 44.0  ## Stores stand this far from their flag, or further.
const FARTHEST := 74.0
const SPARES := 60.0  ## The enemy calls no strikes this close to its own stores.
const APART := 40.0  ## Between two stores, so that one does not take the next with it.
const SPOTS := 9
const PAVED := 9  ## Ground that is cheaper to cross is a road, which stays free.
const BLAST := {"kind": "howitzer", "damage": 760, "penetration": 900, "splash": 27.0, "sound": "blast"}  ## Of a store that blows up.
const BLAZE := 4.2  ## The size of its ball of fire.

## For Auto. Half of the vehicles have to come back, so it takes few but strong ones.
const PLANS: Array[Array] = [
	["mbt", "mbt", "mbt", "mbt", "mbt", "ifv"], ["heavy", "mbt", "mbt", "mbt", "mbt", "ifv"], ["mbt", "mbt", "mbt", "mbt", "mbt", "mbt"], ["heavy", "heavy", "mbt", "mbt", "ifv"],
]

var way_out := Vector3.ZERO
var stores: Array[Unit] = []  ## Those that still stand.
var safe: Array[Dictionary] = []  ## The vehicles that got out, like in Battle.survivors().
var needed := 0  ## Vehicles that have to get out.
var alarm := false
var noticed := 0.0  ## Raises the alarm at 1.
var since := 0.0  ## Seconds since the alarm.


func _init(battle: Battle, faction: String, point: String, out: Vector3) -> void:
	super(battle, faction)
	goal = _flag(point)
	way_out = battle.data.on_ground(out)
	left = TIME


## The enemy holds everything.
static func at_place(battle: Battle, place: String, faction: String) -> RaidMission:
	var plan: Dictionary = PLACES[place][faction]
	var out := RaidMission.new(battle, faction, plan.point, Vector3(plan.out.x, 0, plan.out.y))
	out.strength = plan.strength
	battle.sides[faction].supply += HEAD_START
	battle.hold_up_to(battle._from_base(UnitCatalog.opponent(faction))[-1], UnitCatalog.opponent(faction))
	out.place_stores()
	return out


## Around the flag, away from each other and as far off the roads as the place allows.
func place_stores() -> void:
	var enemy := UnitCatalog.opponent(side)
	var id := Deployment.of(enemy, "store")
	var sites := {}  ## Place to how much of it is a road or touches a house.
	for ring in range(int(NEAREST), int(FARTHEST), 3):
		for n in 48:
			var at := goal.position + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 48) * ring
			if _battle.deployment.obstacle(id, at, INF, [], goal) == "":
				sites[at] = _covers(at, Deployment.outline(UnitCatalog.UNITS[id], at, _battle.deployment.ahead(enemy, at)))
	var taken: Array[Vector3] = [_battle.bases[side]]
	while stores.size() < STORES and not sites.is_empty():
		var best := _best_site(sites, taken)
		sites.erase(best)
		taken.append(best)
		stores.append(_battle.spawn(id, best, _battle.deployment.ahead(enemy, best)))
	_show_stores()


## The loneliest of the sites that cover the least road and are far enough from the other stores, or the loneliest of all.
static func _best_site(sites: Dictionary, taken: Array[Vector3]) -> Vector3:
	var best := Vector3.INF
	for limit in SPOTS + 1:
		for at: Vector3 in sites:
			if sites[at] <= limit and (best == Vector3.INF or _alone(at, taken) > _alone(best, taken)):
				best = at
		if best != Vector3.INF and _alone(best, taken) >= APART:
			break
	return best


## How many of nine places under a store with these corners are a road or a house.
func _covers(at: Vector3, corners: PackedVector2Array) -> int:
	var spots: Array[Vector3] = [at]
	for i in corners.size():
		for corner in [corners[i], (corners[i] + corners[i - 1]) * 0.5]:
			spots.append(Vector3(corner.x, 0, corner.y))
	return spots.filter(func(spot: Vector3) -> bool: return _battle.data.cost_at(spot) <= PAVED or _battle.data.building_at(spot) != 0).size()


static func _alone(at: Vector3, taken: Array[Vector3]) -> float:
	return taken.reduce(func(least: float, other: Vector3) -> float: return minf(least, at.distance_to(other)), INF)


## The raiders know where the stores are.
func _show_stores() -> void:
	for store in stores:
		store.seen_until[side] = Battle.FOR_GOOD
		store.spotted = true


# --- What the player reads --------------------------------------------------

func title() -> String:
	return "Raid behind enemy lines"


func task() -> String:
	return Words.t("Destroy the fuel stores at %s") % goal.title


func briefing() -> Array[String]:
	return [Words.t("Destroy the three fuel stores at %s and leave through the marked place at the edge of the map. You have %d minutes, and at least half of your vehicles have to get out.") % [goal.title, roundi(TIME / 60.0)],
		"You get no supply and no reinforcements. The enemy does not know that you are coming. Choose your way well and stay out of sight, because after the alarm it hunts you."]


func outcome(_winner: String) -> String:
	return Words.t("%d of %d fuel stores destroyed, vehicles that got out: %d") % [STORES - stores.size(), STORES, safe.size()]


static func tell(saved: Dictionary) -> String:
	return Words.t("Raid in progress. %d of %d fuel stores destroyed.") % [saved.destroyed, STORES]


# --- Storing ----------------------------------------------------------------

func to_save() -> Dictionary:
	return super().merged({"kind": "raid", "point": goal.id, "out": way_out, "needed": needed, "alarm": alarm, "noticed": noticed, "since": since,
		"safe": safe.duplicate(true), "destroyed": STORES - stores.size()})


static func stored(battle: Battle, saved: Dictionary) -> RaidMission:
	var out := RaidMission.new(battle, saved.side, saved.point, saved.out)
	out.needed = saved.needed
	out.alarm = saved.alarm
	out.noticed = saved.noticed
	out.since = saved.since
	out.safe.assign(saved.safe.duplicate(true))
	out.stores = battle.units.filter(func(unit: Unit) -> bool: return unit.def.role == "store")
	out._show_stores()
	return out


# --- Rules ------------------------------------------------------------------

func length() -> float:
	return TIME


func stage() -> Stage:
	return Stage.LEAVE if stores.is_empty() else Stage.STRIKE


func wants(point: CapturePoint) -> bool:
	return point == goal and stage() == Stage.STRIKE


func plans() -> Array[Array]:
	return PLANS


## Raiders get nothing at all, and the enemy only some waves after the alarm.
func pays(_faction: String) -> bool:
	return false


func lets_deploy(faction: String) -> bool:
	return faction != side and alarm


func forbids_building(faction: String) -> String:
	return "No time to build on a raid" if faction == side else ""


func refuses(id: String) -> String:
	var def: Dictionary = UnitCatalog.UNITS[id]
	if def.faction != side:
		return ""
	if def.get("fixed", false):
		return forbids_building(side)
	if def.role == "artillery":
		return "Too slow for a raid"
	if def.role == "helicopter" and _battle.deployment.placed(id) >= HELICOPTERS:
		return "No more helicopters on a raid"
	return ""


## The raiders have to come close to the stores, and the enemy does not shell its own.
func forbids_strike(faction: String, at: Vector3) -> String:
	var reach := Supports.SAFE_RADIUS if faction == side else SPARES
	return "Destroy the fuel stores from close by: choose another place" if stores.any(func(store: Unit) -> bool: return store.alive and _gap(store, at) < reach) else ""


func rescued(faction: String) -> Array[Dictionary]:
	return safe if faction == side else [] as Array[Dictionary]


## The vehicles that are still on the way.
func raiders() -> Array[Unit]:
	return _battle.units.filter(func(unit: Unit) -> bool: return unit.alive and unit.faction == side and unit.fights())


## The enemies that the raiders have found and how far each of them can see, as long as the raid is a secret.
func danger() -> Dictionary:
	var out := {}
	if not alarm:
		for unit in _battle.units:
			if unit.alive and unit.spotted and unit.faction != side and unit.def.vision > 0.0:
				out[unit] = unit.def.vision * _battle.weather.sight(_battle.data.lamp_at(unit.position))
	return out


func start() -> void:
	needed = maxi(ceili(raiders().size() / 2.0), 1)


func tick(delta: float) -> void:
	if _passes(_count_down(delta), SOON):
		_battle.notice.emit("One minute left to get out", side)
	_count_stores()
	if alarm:
		_send_help(delta)
	else:
		_watch(delta)
	if stage() == Stage.LEAVE:
		_let_out()
	if stage() == Stage.LEAVE and safe.size() >= needed:
		_battle.finish(side)
	elif left <= 0.0 or safe.size() + raiders().size() < needed:
		_battle.finish(UnitCatalog.opponent(side))


func _count_stores() -> void:
	for store: Unit in stores.duplicate():
		if store.alive:
			continue
		stores.erase(store)
		_battle.notice.emit(Words.t("%d of %d fuel stores destroyed") % [STORES - stores.size(), STORES] if not stores.is_empty() else "The fuel stores are gone. Get out!", side)


## The enemy raises the alarm when it has seen enough or when nobody can overlook the raid any more.
func _watch(delta: float) -> void:
	var enemy := UnitCatalog.opponent(side)
	var seen := raiders().any(func(unit: Unit) -> bool: return _battle.sees(enemy, unit))
	noticed = clampf(noticed + (delta / NOTICES if seen else -delta / FORGETS), 0.0, 1.0)
	if noticed >= 1.0 or stores.size() < STORES or stores.any(func(store: Unit) -> bool: return store.health < store.max_health) \
			or _battle.points.any(func(point: CapturePoint) -> bool: return point.owner != enemy):
		raise_alarm()


func raise_alarm() -> void:
	alarm = true
	noticed = 1.0
	_battle.notice.emit(Words.t("Alarm! %s knows about the raid") % UnitCatalog.side_name(UnitCatalog.opponent(side)), UnitCatalog.opponent(side))
	if _battle.player != "":
		_battle.sound.ui("siren", -13.0)


func _send_help(delta: float) -> void:
	var before := since
	since += delta
	for wave in WAVES:
		if before < wave.time and since >= wave.time:
			_reinforce(wave.supply)


## Every commander gets the same, because the levels differ in what stands at the flags and in how they fight.
func _share(_factor: float) -> float:
	return 1.0


func _let_out() -> void:
	for unit in raiders():
		if _gap(unit, way_out) < OUT:
			safe.append({"id": unit.id, "rank": unit.rank, "dealt": unit.dealt})
			_battle.let_go(unit)
			_battle.notice.emit(Words.t("Vehicles out: %d, needed: %d") % [safe.size(), needed], side)
