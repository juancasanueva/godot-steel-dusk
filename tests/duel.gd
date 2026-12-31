extends Node3D
## The enemy against a player who digs in at three flags: godot --headless --fixed-fps 20 --path . res://tests/duel.tscn -- map seed side level [digs|drives|mission [income [log]]] [rewards=side:place,place]
## With `drives` the player attacks everywhere instead, with `mission` they hold the bridge.
## `side` is that of the player, `level` (0 to 2) that of the enemy. More `income` than 1 stands for a player who gets more out of the same supply.

const DugIn := preload("res://tests/dug_in.gd")
const Sim := preload("res://tests/sim.gd")
const LIMIT := 1200.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var rewards := Sim.rewards_in(args)
	args = Array(args).filter(func(arg: String) -> bool: return not arg.begins_with("rewards="))
	seed(int(args[1]))
	var side := args[2]
	var enemy := UnitCatalog.opponent(side)
	var file := MapFile.open(args[0])
	var world := MapWorld.new()
	add_child(world)
	await world.load_map(file, MapData.from_file(file))
	var audio := AudioBank.new()
	add_child(audio)
	var battle := Battle.new()
	add_child(battle)
	var mission := args.size() > 4 and args[4] == "mission"
	battle.begin(world, "", int(args[3]), audio, null, {}, {"defender": side if mission else "", "mission": mission, "rewards": rewards})
	var index := 0 if side == "nato" else 1
	battle.commanders[index] = Commander.new(battle, side, 2) if args.size() > 4 and args[4] == "drives" else DugIn.new(battle, side)
	battle.sides[side].income_factor = 1.0
	if args.size() > 5:
		battle.sides[side].income_factor = float(args[5])
	var winners := []
	battle.ended.connect(func(winner: String) -> void: winners.append(winner))
	if args.size() > 6:
		_log(battle, enemy)
	var held := {"nato": 0.0, "russia": 0.0}
	while battle.clock < LIMIT and not battle.over:
		var before := battle.clock
		await get_tree().process_frame
		for point in battle.points:
			if point.owner != "":
				held[point.owner] += battle.clock - before
		# The clock runs much faster than in the game, but the search for a way does not. Nobody has to wait longer because of that.
		while battle.navigator._task != -1 and not WorkerThreadPool.is_task_completed(battle.navigator._task):
			OS.delay_usec(20)
	var mine: SideState = battle.sides[side]
	var theirs: SideState = battle.sides[enemy]
	var works := []
	for role: String in ["gun", "nest", "traps"]:
		var entry := mine.ledger.of(Deployment.of(side, role))
		works.append("%s %d/%d/%.2f" % [role, entry.used, entry.lost, entry.dealt / maxf(entry.paid, 1.0)])
	var strikes := []
	for id: String in UnitCatalog.SUPPORTS:
		var entry := theirs.ledger.of(id)
		strikes.append("%s %d/%.2f" % [id, entry.used, entry.dealt / maxf(entry.paid, 1.0)])
	var vehicles := []
	for id: String in UnitCatalog.roster(enemy):
		var entry := theirs.ledger.of(id)
		vehicles.append("%s %d/%d/%.2f" % [UnitCatalog.UNITS[id].role, entry.used, entry.lost, entry.dealt / maxf(entry.paid, 1.0)])
	print("DUEL %s %s %s level %s: %s after %d, tickets %d to %d, kills %d to %d, flags %.1f to %.1f, paid %d to %d | %s | %s | %s" % [args[0], args[1], side, args[3],
		"open" if winners.is_empty() else "won" if winners[0] == side else "lost", battle.clock, mine.tickets, theirs.tickets, mine.kills, theirs.kills, held[side] / battle.clock, held[enemy] / battle.clock,
		mine.ledger.total("paid"), theirs.ledger.total("paid"), ", ".join(works), ", ".join(strikes), ", ".join(vehicles)])
	get_tree().quit()


## Tells what Ace is doing.
func _log(battle: Battle, enemy: String) -> void:
	var boss := battle.commanders.filter(func(each: Commander) -> bool: return each.side == enemy)[0] as Ace
	battle.point_changed.connect(func(point: CapturePoint, change: String) -> void: print("%4d s  %s -> %s" % [battle.clock, point.id, change]))
	var stage := -1
	while not battle.over:
		if boss.stage != stage:
			stage = boss.stage
			var defenders := battle.units.filter(func(unit: Unit) -> bool: return boss.goal != null and unit.faction != enemy and not unit.inert and unit.position.distance_to(boss.goal.position) < Ace.AROUND)
			print("%4d s  %s %s with %d worth %d, defence known %d, real %d (%s), supply %d, all %d to %d" % [battle.clock, Ace.Stage.keys()[stage], boss.goal.id if boss.goal else "-", boss._group.size(), boss._worth(boss._group),
				boss._defence(boss.goal.position) if boss.goal else 0.0, defenders.reduce(func(sum: float, unit: Unit) -> float: return sum + unit.def.cost, 0.0), " ".join(defenders.map(func(unit: Unit) -> String: return unit.def.role)), battle.sides[enemy].supply,
				battle.count(enemy), battle.count(UnitCatalog.opponent(enemy))])
		await get_tree().process_frame
