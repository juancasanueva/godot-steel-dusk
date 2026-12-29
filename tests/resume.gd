extends Node3D
## Stores a running battle, loads it into a fresh world and compares the two:
##   godot --headless --path . res://tests/resume.tscn [-- map seconds seed]

const PATH := "user://test_resume.sav"

var failures := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0] if args.size() > 0 else "leer"
	var limit := float(args[1]) if args.size() > 1 else 150.0
	seed(int(args[2]) if args.size() > 2 else 7)
	var first := await _battle(id)
	await _run(first, limit)
	for side: String in ["nato", "russia"]:
		first.sides[side].supply = 1500.0
		first.sides[side].cooldowns.clear()
		for kind: String in ["drone", "barrage", "airstrike"]:
			first.supports.call_in(side, kind, first.points[2].position)
	first.world.damage.hit(first.data.building_at(_roof(first)), 9000.0)
	await _run(first, 2.7)
	var before := first.to_save()
	print("%d vehicles, %d with orders, %d flyers, %d shells, %d buildings hit, %d down, %d props flattened" % [before.units.size(),
		before.units.filter(func(u: Dictionary) -> bool: return not u.tasks.is_empty()).size(), before.supports.flyers.size(), before.shells.size(),
		before.buildings.size(), first.world.damage.collapsed.size(), before.props.size() / 4])
	_expect(before.units.size() > 4 and before.supports.flyers.size() > 1 and before.supports.events.size() > 1 and before.props.size() > 0 and before.buildings.size() > 0, "there is something to store")
	var started := Time.get_ticks_usec()
	_expect(BattleSave.keep({"map": id, "battle": before}, PATH), "it can be stored")
	print("%.1f kB in %.1f ms" % [FileAccess.get_file_as_bytes(PATH).size() / 1024.0, (Time.get_ticks_usec() - started) / 1000.0])
	var down: Dictionary = first.world.damage.collapsed.duplicate()
	var standing := _standing(first)
	_free(first)
	await get_tree().process_frame

	var saved := BattleSave.waiting(PATH)
	BattleSave.erase(PATH)
	var second := await _battle(id, saved.battle)
	_compare(second.to_save(), before, "battle")
	_expect(second.world.damage.collapsed == down, "the same buildings are down")
	_expect(_standing(second) == standing, "the same trees and cars are standing")
	var dealt: float = second.sides.nato.damage_dealt + second.sides.russia.damage_dealt
	await _run(second, 120.0)  # a quiet minute happens in any battle
	_expect(second.over or second.sides.nato.damage_dealt + second.sides.russia.damage_dealt > dealt, "the fight goes on")
	print("resume checked, %d failed" % failures)
	get_tree().quit(mini(failures, 1))


func _battle(id: String, saved := {}) -> Battle:
	var file := MapFile.open(id)
	var world := MapWorld.new()
	add_child(world)
	await world.load_map(file, MapData.from_file(file))
	var audio := AudioBank.new()
	add_child(audio)
	var battle := Battle.new()
	add_child(battle)
	battle.set_process(false)
	battle.begin(world, "", 1, audio, Weather.new(21.0, "rain", false, 3), saved)
	return battle


func _run(battle: Battle, seconds: float) -> void:
	var until := battle.clock + seconds
	while battle.clock < until and not battle.over:
		for i in 6:
			battle._process(0.05)
		await get_tree().process_frame


func _free(battle: Battle) -> void:
	battle.world.queue_free()
	battle.sound.queue_free()
	battle.queue_free()


## Some building near the middle.
func _roof(battle: Battle) -> Vector3:
	for ring in range(1, 60):
		for turn in 12:
			var at := Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 12.0) * ring * 6.0
			if battle.data.building_at(at) > 0:
				return at
	return Vector3.ZERO


func _standing(battle: Battle) -> int:
	var total := 0
	for bucket: Array in battle.world.props._buckets.values():
		total += bucket.size()
	return total


func _compare(now: Variant, then: Variant, where: String) -> void:
	if now is Dictionary and then is Dictionary:
		_expect(now.keys() == then.keys(), where + " has the same entries", true)
		for key: Variant in then:
			_compare(now.get(key), then[key], "%s.%s" % [where, key])
	elif now is Array and then is Array:
		_expect(now.size() == then.size(), "%s has %d entries, not %d" % [where, then.size(), now.size()], true)
		for i in mini(now.size(), then.size()):
			_compare(now[i], then[i], "%s[%d]" % [where, i])
	elif now is float and then is float:
		_expect(absf(now - then) < 0.01, "%s is %s, was %s" % [where, now, then], true)
	elif now is Vector3 and then is Vector3:
		_expect(now.distance_to(then) < 0.05, "%s is %s, was %s" % [where, now, then], true)
	else:
		_expect(now == then, "%s is %s, was %s" % [where, now, then], true)


func _expect(right: bool, what: String, quiet := false) -> void:
	if not right or not quiet:
		print("%s  %s" % ["ok  " if right else "FAIL", what])
	failures += int(not right)
