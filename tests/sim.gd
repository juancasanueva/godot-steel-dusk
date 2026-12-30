extends Node3D
## Unattended battle between two commanders: godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- map seconds [seed [hour weather [defender [level [strength [supply]]]]]]
## With a level (0 to 2) it is the mission of the map: the defender is an average commander, the level is that of its enemy, and it gets the supply on top.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[2]) if args.size() > 2 else 7)
	var file := MapFile.open(args[0])
	var data := MapData.from_file(file)
	var world := MapWorld.new()
	add_child(world)
	await world.load_map(file, data)
	var battle := Battle.new()
	add_child(battle)
	var audio := AudioBank.new()
	add_child(audio)
	var weather: Weather = null
	if args.size() > 4:
		weather = Weather.new(float(args[3]), args[4], args[4] in ["snow", "blizzard"], int(args[2]))
		weather.changing = false
	battle.begin(world, "", 1, audio, weather, {}, {"defender": args[5] if args.size() > 5 else "", "mission": args.size() > 6})
	if args.size() > 6:
		var enemy := UnitCatalog.opponent(args[5])
		battle.commanders[0 if enemy == "nato" else 1] = battle.commander(enemy, int(args[6]))
		if args.size() > 7:
			battle.mission.strength = float(args[7])
		if args.size() > 8:
			battle.sides[args[5]].supply += float(args[8])
	battle.point_changed.connect(func(point: CapturePoint, change: String) -> void: print("%4d s  %s -> %s" % [battle.clock, point.title, change]))
	battle.ended.connect(func(winner: String) -> void: print("%4d s  winner %s" % [battle.clock, winner]))
	var built := {}
	var lost := {}
	battle.unit_added.connect(func(unit: Unit) -> void: built[unit.id] = built.get(unit.id, 0) + 1)
	battle.unit_lost.connect(func(unit: Unit, killer: Unit) -> void:
		var key := "%s by %s" % [unit.id, killer.id if killer else "support"]
		lost[key] = lost.get(key, 0) + 1)
	if battle.mission is ConvoyMission:
		_follow(battle, battle.mission)
	battle.notice.connect(func(text: String, side: String) -> void:
		if text.contains("shot down") or text.contains("convoy") or text.contains("have arrived"):
			print("%4d s  %s (%s)" % [battle.clock, text, side]))
	var limit := float(args[1])
	var worst := 0
	var total := 0
	var frames := 0
	var stands := {}  # Seconds that vehicles stand still although they want to go on.
	var next := 0.0
	while battle.clock < limit and not battle.over:
		var before := Time.get_ticks_usec()
		await get_tree().process_frame
		var spent := Time.get_ticks_usec() - before
		worst = maxi(worst, spent)
		total += spent
		frames += 1
		if battle.clock >= next:
			next += 5.0
			_notice_jams(battle, stands)
	for side: String in battle.sides:
		var s: SideState = battle.sides[side]
		print("%s units %d tickets %d supply %d kills %d losses %d damage %d" % [side, battle.count(side), s.tickets, s.supply, s.kills, s.losses, s.damage_dealt])
		for id: String in UnitCatalog.roster(side) + UnitCatalog.defences(side) + UnitCatalog.SUPPORTS.keys():
			var entry := s.ledger.of(id)
			if entry.used > 0:
				print("  %s: %d for %d, did %d, lost %d" % [id, entry.used, entry.paid, entry.dealt, entry.lost])
	if battle.mission is BridgeMission:
		print("mission left %.1f grace %.1f" % [battle.mission.left, battle.mission.grace])
	elif battle.mission is ConvoyMission:
		print("mission left %.1f arrived %d lost %d on the road %d %s" % [battle.mission.left, battle.mission.arrived, battle.mission.lost, battle.mission.trucks.size(), battle.mission.state()])
	var jams := stands.values().filter(func(entry: Dictionary) -> bool: return entry.most >= 20.0)
	print("jams %d of %d, longest %d s, %s" % [jams.size(), stands.size(), jams.reduce(func(most: float, entry: Dictionary) -> float: return maxf(most, entry.most), 0.0),
		" ".join(jams.map(func(entry: Dictionary) -> String: return "%s %d s at %d %d" % [entry.id, entry.most, entry.at.x, entry.at.z]))])
	print("built ", built)
	print("lost ", lost)
	print("buildings down %d, frame avg %.2f ms, worst %.1f ms, units moving %d" % [world.damage.collapsed.size(), total / 1000.0 / frames, worst / 1000.0,
		battle.units.filter(func(u: Unit) -> bool: return u.is_moving()).size()])
	get_tree().quit()


func _notice_jams(battle: Battle, stands: Dictionary) -> void:
	for unit in battle.units:
		if unit.fixed or unit.airborne or not unit.alive:
			continue
		var entry: Dictionary = stands.get_or_add(unit.get_instance_id(), {"id": unit.id, "from": unit.position, "time": 0.0, "most": 0.0, "at": unit.position})
		if unit.is_moving() and not unit.held and unit.target == null and unit.position.distance_to(entry.from) < 6.0:
			entry.time += 5.0
			if entry.time > entry.most:
				entry.most = entry.time
				entry.at = unit.position
		else:
			entry.from = unit.position
			entry.time = 0.0


## Tells every now and then what the convoy is doing.
func _follow(battle: Battle, mission: ConvoyMission) -> void:
	var next := 0.0
	while not battle.over:
		if battle.clock >= next and not mission.trucks.is_empty():
			next += 15.0
			print("%4d s  %s at %d of %d, %d trucks, flags %s, next %s" % [battle.clock, mission.state(), mission.place_at(mission.trucks[0].position), mission.road.size(), mission.trucks.size(),
				" ".join(battle.points.map(func(point: CapturePoint) -> String: return point.id + {"nato": "+", "russia": "-", "": "."}[point.owner])), mission.focus().id])
		await get_tree().process_frame
