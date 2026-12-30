extends Commander
## Plays like a person who has found out about guns: takes three flags, digs in there as far as the rules allow, and lets the enemy come.

const WANTED := ["gun", "gun", "nest", "gun", "traps", "traps"]  ## At every flag, in this order.
const FLAGS := 3


func _init(battle: Battle, faction: String) -> void:
	super(battle, faction, 1)
	_level = {"think": 1.6, "income": 1.0, "retreat": true, "supports": 0.7, "missiles": 0.4, "digs": 0.0}
	battle.sides[side].income_factor = _level.income


func _buy() -> void:
	if _battle.count(side) >= 3 and _battle.deployment.defences(side) < Deployment.MOST_DEFENCES and not _battle.deployment.searching():
		for flag in _flags():
			if _battle.deployment.closed(side, flag) != "":
				continue
			var next := _missing(flag)
			if next == "":
				continue
			if _battle.sides[side].supply >= UnitCatalog.UNITS[next].cost and _battle.deployment.knows_road(side, flag):
				_battle.deployment.dig_in(next, side, flag)
			return
	super()


## The flags to hold, those closest to the enemy first.
func _flags() -> Array[CapturePoint]:
	if _battle.mission:
		return [_battle.mission.goal]
	var base: Vector3 = _battle.bases[side]
	var out: Array[CapturePoint] = _battle.points.duplicate()
	out.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool: return a.position.distance_to(base) < b.position.distance_to(base))
	out = out.slice(0, FLAGS)
	out.reverse()
	return out


func _missing(flag: CapturePoint) -> String:
	var there := _battle.units.filter(func(unit: Unit) -> bool: return unit.fixed and unit.faction == side and unit.position.distance_to(flag.position) < Deployment.FIELD + 10.0).map(func(unit: Unit) -> String: return unit.def.role)
	for role: String in WANTED:
		if role in there:
			there.erase(role)
		else:
			return Deployment.of(side, role)
	return ""


## Stays at its three flags as long as they are its own.
func _choose_point(unit: Unit, load_: Dictionary) -> int:
	var flags := _flags()
	var best := -1
	var best_score := INF
	for i in _battle.points.size():
		if not _battle.points[i] in flags:
			continue
		var score: float = unit.position.distance_to(_battle.points[i].position) * 0.4 + load_.get(i, 0) * 130.0 - (300.0 if _needs_us(_battle.points[i]) else 0.0)
		if score < best_score:
			best_score = score
			best = i
	return best
