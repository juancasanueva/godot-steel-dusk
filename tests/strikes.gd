extends Node3D
## How often does a mobile SAM save a parked group from an air strike?
##   godot --headless --fixed-fps 20 --path . res://tests/strikes.tscn -- fulda 30

const TANKS := {"nato": "leopard2a7", "russia": "t90m"}
const SAMS := {"nato": "iris_t", "russia": "pantsir"}


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	seed(7)
	var file := MapFile.open(args[0])
	var world := MapWorld.new()
	add_child(world)
	await world.load_map(file, MapData.from_file(file))
	for side: String in TANKS:
		for guarded: bool in [false, true]:
			await _measure(world, side, guarded, int(args[1]))
	get_tree().quit()


func _measure(world: MapWorld, side: String, guarded: bool, trials: int) -> void:
	var audio := AudioBank.new()
	add_child(audio)
	var battle := Battle.new()
	add_child(battle)
	battle.begin(world, "", 1, audio)
	battle.commanders.clear()
	var tally := {"stopped": 0, "jets": 0, "tanks": 0}
	battle.notice.connect(func(text: String, _side: String) -> void: tally.jets += int(text.begins_with("Jet shot down")))
	var enemy := UnitCatalog.opponent(side)
	for i in trials:
		for unit: Unit in battle.units.duplicate():
			battle.units.erase(unit)
			unit.queue_free()
		var spots := battle.navigator.formation(battle.points[2].position, 5, 13.0)
		var group: Array[Unit] = []
		for n in 4:
			group.append(battle._spawn(TANKS[side], spots[n]))
		if guarded:
			battle._spawn(SAMS[side], spots[4])
		for n in 40:
			await get_tree().process_frame
		battle.sides[enemy].supply = 1000.0
		battle.sides[enemy].cooldowns.clear()
		for each: String in battle.sides:
			battle.sides[each].tickets = 600.0
		if not battle.supports.call_in(enemy, "airstrike", battle.points[2].position):
			push_error("the strike was refused, the numbers below are wrong")
		while not battle.supports.flyers.is_empty():
			await get_tree().process_frame
		var lost := group.filter(func(unit: Unit) -> bool: return not is_instance_valid(unit) or not unit.alive).size()
		tally.tanks += lost
		tally.stopped += int(lost == 0)
	print("%s %s: strikes stopped %d of %d, jets shot down %d, tanks lost per strike %.1f of 4" % [side, "with a SAM" if guarded else "without a SAM", tally.stopped, trials, tally.jets, float(tally.tanks) / trials])
	battle.queue_free()
	audio.queue_free()
	await get_tree().process_frame
