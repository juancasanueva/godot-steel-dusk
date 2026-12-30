extends TestCase
## A 32 x 32 cell world, 96 m wide, with a wall of building 1 across the middle and one gap.


func world(gap := true) -> MapData:
	var size := 32
	var costs := PackedByteArray()
	costs.resize(size * size)
	costs.fill(12)
	var ids := PackedByteArray()
	ids.resize(size * size * 2)
	for x in size:
		if gap and (x == 26 or x == 27 or x == 28):
			continue
		for y in [15, 16]:
			costs[y * size + x] = 0
			ids.encode_u16((y * size + x) * 2, 1)
	var heights := PackedFloat32Array()
	heights.resize(13 * 13)
	for row in 13:
		for column in 13:
			heights[row * 13 + column] = column * 0.5
	var data := MapData.new()
	data.setup({"half": 48.0, "play": 48.0, "nav_size": size, "nav_cell": 3.0, "height_step": 8.0}, heights, costs, ids,
		PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 12, 20, 250]))
	return data


func test_height_interpolates_and_clamps() -> void:
	var data := world()
	near(data.height(-48, 0), 0.0)
	near(data.height(-44, 0), 0.25)
	near(data.height(9999, 0), 6.0, 0.01)


func test_raycast_lands_on_the_surface() -> void:
	var data := world()
	var hit := data.raycast(Vector3(0, 60, 0), Vector3(0.1, -1, 0.2).normalized())
	near(hit.y, data.height(hit.x, hit.z), 0.05)
	equal(data.raycast(Vector3(0, 60, 0), Vector3.UP), Vector3.INF)


func test_buildings_block_the_line_of_sight() -> void:
	var data := world()
	equal(data.building_between(Vector3(0, 5, -20), Vector3(0, 5, 20), {}), 1)
	equal(data.building_between(Vector3(0, 5, -20), Vector3(0, 5, 20), {1: true}), 0, "rubble does not block")
	equal(data.building_between(Vector3(0, 40, -20), Vector3(0, 40, 20), {}), 0, "over the roof")


func test_path_goes_through_the_gap() -> void:
	var data := world()
	var navigator := Navigator.new(data)
	var path := navigator.find_path(Vector3(-20, 0, -30), Vector3(-20, 0, 30))
	check(path.size() >= 2, "path has points: %s" % [path])
	var crosses := false
	for i in range(1, path.size()):
		for step in 21:
			var p := path[i - 1].lerp(path[i], step / 20.0)
			check(data.cost_at(p) > 0, "path crosses a wall at %s" % p)
			crosses = crosses or (absf(p.z) < 3.0 and p.x > 28.0)
	check(crosses, "uses the gap")
	check(path[-1].distance_to(Vector3(-20, path[-1].y, 30)) < 3.0, "ends at the goal")


func test_goal_inside_a_building_moves_to_the_nearest_open_ground() -> void:
	var navigator := Navigator.new(world())
	var path := navigator.find_path(Vector3(-20, 0, -30), Vector3(-20, 0, -1.5))
	check(not path.is_empty() and path[-1].z < -3.0, "stops in front of the wall: %s" % [path])


func test_collapsed_building_opens_the_way() -> void:
	var data := world(false)
	var navigator := Navigator.new(data)
	equal(navigator.find_path(Vector3(-20, 0, -30), Vector3(-20, 0, 30)).size(), 0, "closed at first")
	navigator.open_building(1)
	check(navigator.find_path(Vector3(-20, 0, -30), Vector3(-20, 0, 30)).size() >= 2, "rubble can be crossed")


func test_formation_slots_are_open_and_apart() -> void:
	var data := world()
	var navigator := Navigator.new(data)
	var slots := navigator.formation(Vector3(0, 0, 12), 9, 8.0)
	equal(slots.size(), 9)
	for i in slots.size():
		check(data.cost_at(slots[i]) > 0, "slot %d is blocked" % i)
		for j in i:
			check(slots[i].distance_to(slots[j]) > 5.0, "slots %d and %d overlap" % [i, j])


## Somebody who asks for a way and may be gone when it is found.
class Traveller extends Node:
	var ways := []

	func ask(navigator: Navigator) -> void:
		navigator.request(Vector3(-20, 0, -30), Vector3(20, 0, -30), func(path: PackedVector3Array) -> void: ways.append(path))


func test_a_way_for_somebody_who_is_gone_is_dropped() -> void:
	var navigator := Navigator.new(world())
	var gone := Traveller.new()
	var here := Traveller.new()
	gone.ask(navigator)
	here.ask(navigator)
	gone.free()
	var others := range(50).map(func(_i: int) -> Node: return Node.new())  # These may get the memory of the one who is gone.
	for wait in 2000:
		navigator.tick()
		if not here.ways.is_empty():
			break
		OS.delay_usec(500)
	equal(here.ways.size(), 1, "ways for the one who is still there")
	here.free()
	for other: Node in others:
		other.free()
	navigator.finish()
