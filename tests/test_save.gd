extends TestCase
## The file of an unfinished battle, and the parts that go into it.

const PATH := "user://test_battle.sav"


func _state() -> Dictionary:
	return {"map": "leer", "side": "russia", "difficulty": 2, "window": 1, "battle": {"clock": 61.5, "at": Vector3(1, 2, 3)}}


func test_a_battle_comes_back_as_it_was_stored() -> void:
	check(BattleSave.keep(_state(), PATH), "stored")
	equal(BattleSave.waiting(PATH), _state(), "the stored battle")
	BattleSave.erase(PATH)
	equal(BattleSave.waiting(PATH), {}, "after erasing")
	BattleSave.erase(PATH)


func test_a_damaged_file_is_ignored() -> void:
	BattleSave.keep(_state(), PATH)
	var bytes := FileAccess.get_file_as_bytes(PATH)
	for broken: PackedByteArray in [bytes.slice(0, bytes.size() - 5), bytes.slice(0, 3), PackedByteArray(), _flipped(bytes)]:
		FileAccess.open(PATH, FileAccess.WRITE).store_buffer(broken)
		equal(BattleSave.waiting(PATH), {}, "a damaged file of %d bytes" % broken.size())
	BattleSave.erase(PATH)


func _flipped(bytes: PackedByteArray) -> PackedByteArray:
	var out := bytes.duplicate()
	out[out.size() - 9] = out[out.size() - 9] ^ 0xFF
	return out


func test_a_battle_on_a_map_that_has_changed_since_is_ignored() -> void:
	BattleSave.keep(_state(), PATH, "another build of the map")
	equal(BattleSave.waiting(PATH), {}, "a battle on another build of the map")
	var gone := _state()
	gone.map = "atlantis"
	BattleSave.keep(gone, PATH)
	equal(BattleSave.waiting(PATH), {}, "a battle on a map that is gone")
	BattleSave.erase(PATH)


func test_points_and_sides_come_back() -> void:
	var point := CapturePoint.new()
	point.advance({"nato": 3, "russia": 0}, 4.0)
	var other := CapturePoint.new()
	other.from_save(point.to_save())
	equal(other.to_save(), point.to_save(), "the point")
	equal(other.taking, "nato")
	var side := SideState.new("nato")
	side.spend(100.0)
	side.lose_unit(300.0)
	side.kills = 4
	side.damage_dealt = 812.0
	side.cooldowns.airstrike = 31.0
	var again := SideState.new("nato")
	again.from_save(side.to_save())
	for key: String in ["supply", "tickets", "cooldowns", "kills", "losses", "damage_dealt"]:
		equal(again.get(key), side.get(key), key)
	again.earn(0, 1.0)
	equal(side.cooldowns.airstrike, 31.0, "the save is a copy")


func test_weather_goes_on_where_it_stopped() -> void:
	var first := Weather.new(22.0, "storm", false, 5)
	for i in 900:
		first.tick(0.1)
	var second: Weather = Weather.from_save(first.to_save())
	for i in 4000:
		first.tick(0.1)
		second.tick(0.1)
	equal(second.to_save(), first.to_save(), "both after the same time")
