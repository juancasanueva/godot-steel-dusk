extends Node3D
## Unattended battle between two commanders: godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- map seconds [seed [hour weather [defender [level [strength [supply]]]]]] [rewards=side:place,place]
## With a level (0 to 2) it is the mission of the map: the defender is an average commander, the level is that of its enemy, and it gets the supply on top.
## The rewards are those that a side gets for holding these places of the campaign.


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var rewards := rewards_in(args)
	args = Array(args).filter(func(arg: String) -> bool: return not arg.begins_with("rewards="))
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
	var raid := args.size() > 6 and Mission.at(args[0]) == "raid"
	battle.begin(world, "", int(args[6]) if raid else 1, audio, weather, {}, {"defender": args[5] if args.size() > 5 else "", "mission": args.size() > 6, "rewards": rewards})
	if raid:
		_lead_a_raid(battle, args)
	elif args.size() > 6:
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
	elif battle.mission is RaidMission:
		_watch_the_raid(battle, battle.mission)
	battle.notice.connect(func(text: String, side: String) -> void:
		if text.contains("shot down") or text.contains("convoy") or text.contains("have arrived") or text.contains("fuel stores") or text.contains("raid") or text.contains("Vehicles out"):
			print("%4d s  %s (%s)" % [battle.clock, text, side]))
	var limit := float(args[1])
	var worst := 0
	var total := 0
	var frames := 0
	var stands := {}  # Seconds that vehicles stand still although they want to go on.
	var next := 0.0
	while battle.clock < limit and not battle.over:
		var before := Time.get_ticks_usec()
		# A battle runs much faster here than for a player, but the search for a way takes as long as ever.
		while battle.navigator._task != -1 and not WorkerThreadPool.is_task_completed(battle.navigator._task):
			OS.delay_usec(50)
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
	elif battle.mission is RaidMission:
		print("mission left %.1f stores %d safe %d of %d alive %d alarm at %.0f" % [battle.mission.left, battle.mission.stores.size(), battle.mission.safe.size(), battle.mission.needed, battle.mission.raiders().size(), battle.clock - battle.mission.since if battle.mission.alarm else -1.0])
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


## The rewards for each side, from texts like "rewards=nato:hamburg,cologne".
static func rewards_in(args: PackedStringArray) -> Dictionary:
	var out := {}
	for arg in args:
		if arg.begins_with("rewards="):
			var places: Array[String] = []
			places.assign(arg.get_slice(":", 1).split(","))
			out[arg.trim_prefix("rewards=").get_slice(":", 0)] = Rewards.of(places)
	return out


## A Raider leads the raid. RAID can name its vehicles, separated by commas, instead of those that Auto chooses. With STILL nobody leads it, and it stays where it is.
func _lead_a_raid(battle: Battle, args: PackedStringArray) -> void:
	var side: String = args[5]
	if args.size() > 7:
		battle.mission.strength = float(args[7])
	if args.size() > 8:
		battle.sides[side].supply += float(args[8])
	if OS.has_environment("RAID"):
		battle.preparing = true
		battle.deployment.clear(side)
		var slots := battle.navigator.formation(battle.bases[side], 20, 12.0)
		for role in OS.get_environment("RAID").split(","):
			for slot in slots:
				if battle.deployment.place(Deployment.of(side, role), slot):
					break
		battle.preparing = false
		battle.mission.start()
	battle.commanders[0 if side == "nato" else 1] = Raider.new(battle, side, 1)
	if OS.has_environment("STILL"):
		battle.commanders.remove_at(0 if side == "nato" else 1)
	print("raiders ", ", ".join(battle.mission.raiders().map(func(unit: Unit) -> String: return unit.id)), ", supply left %d" % battle.sides[side].supply)


## Tells every now and then how the raid goes.
func _watch_the_raid(battle: Battle, mission: RaidMission) -> void:
	var next := 0.0
	var seen := {}
	while not battle.over:
		if not mission.alarm:
			for unit in mission.raiders():
				if battle.sees(UnitCatalog.opponent(mission.side), unit):
					for enemy in battle.units:
						if enemy.faction != mission.side and enemy.position.distance_to(unit.position) < enemy.def.vision:
							seen[enemy.id] = seen.get(enemy.id, 0) + 1
		elif not seen.is_empty():
			print("noticed by ", seen)
			seen.clear()
		if battle.clock >= next:
			next += 15.0
			print("%4d s  %d raiders, %d safe, %d stores, noticed %.2f, %d enemies, supply %d" % [battle.clock, mission.raiders().size(), mission.safe.size(), mission.stores.size(), mission.noticed,
				battle.count(UnitCatalog.opponent(mission.side)), battle.sides[UnitCatalog.opponent(mission.side)].supply])
		await get_tree().process_frame


## Tells every now and then what the convoy is doing.
func _follow(battle: Battle, mission: ConvoyMission) -> void:
	var next := 0.0
	while not battle.over:
		if battle.clock >= next and not mission.trucks.is_empty():
			next += 15.0
			print("%4d s  %s at %d of %d, %d trucks, flags %s, next %s" % [battle.clock, mission.state(), mission.place_at(mission.trucks[0].position), mission.road.size(), mission.trucks.size(),
				" ".join(battle.points.map(func(point: CapturePoint) -> String: return point.id + {"nato": "+", "russia": "-", "": "."}[point.owner])), mission.focus().id])
		await get_tree().process_frame
