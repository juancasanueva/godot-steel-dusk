class_name BattleCase
extends TestCase
## A small battle without a scene, for testing its rules.

const WEST := Vector3(-80, 0, 0)
const EAST := Vector3(80, 0, 0)


## A flat battlefield of 192 m with bases in the west and east, and one control point beside each base and one in the middle.
func make_battle(size := 64) -> Battle:
	var data := MapData.new()
	var heights := PackedFloat32Array()
	heights.resize(25 * 25)
	var nav := PackedByteArray()
	nav.resize(size * size)
	nav.fill(8)
	for y in range(20, 24):
		nav[y * size + 10] = 0
	var ids := PackedByteArray()
	ids.resize(size * size * 2)
	data.setup({"half": 96.0, "play": 96.0, "nav_size": size, "nav_cell": 192.0 / size, "height_step": 8.0, "name": "Test"}, heights, nav, ids, PackedFloat32Array([0, 0, 0, 0, 0, 0]))
	return _battle_on(data, WEST, EAST, [Vector3(-60, 0, 60), Vector3(0, 0, 60), Vector3(60, 0, 60)])


## A battle on one of the maps of the game.
func make_battle_at(id: String) -> Battle:
	var data := MapData.from_file(MapFile.open(id))
	var spots: Array = data.meta.objectives.map(func(entry: Dictionary) -> Vector3: return data.on_ground(Vector3(entry.x, 0, entry.z)))
	var spawns: Dictionary = data.meta.spawns
	return _battle_on(data, data.on_ground(Vector3(spawns.nato[0], 0, spawns.nato[1])), data.on_ground(Vector3(spawns.russia[0], 0, spawns.russia[1])), spots)


func _battle_on(data: MapData, west: Vector3, east: Vector3, spots: Array) -> Battle:
	var battle := Battle.new()
	battle.data = data
	battle.player = "nato"
	battle.navigator = Navigator.new(data)
	battle.world = MapWorld.new()
	battle.world.damage = BuildingDamage.new(data)
	battle.weather = Weather.still()
	battle.bases = {"nato": west, "russia": east}
	for at: Vector3 in spots:
		var point := CapturePoint.new()
		point.position = at
		battle.points.append(point)
	for side: String in ["nato", "russia"]:
		battle.sides[side] = SideState.new(side)
	battle.deployment = Deployment.new(battle)
	battle.supports = Supports.new()
	battle.supports.battle = battle
	battle.preparing = true
	return battle


## A battle that can call in strikes, without anything to see or hear. On a map of the game when it gets the name of one.
func make_battle_with_strikes(map := "") -> Battle:
	var battle := make_battle() if map == "" else make_battle_at(map)
	battle.start()
	if map == "":
		battle.bases.russia = Vector3(400, 0, 0)
	battle.sound = AudioBank.new()
	battle.fx = Fx.new()
	battle.fx.data = battle.data
	(Engine.get_main_loop() as SceneTree).root.add_child(battle.fx)
	battle.fx._ready()  # The tree of the test runner has not started yet.
	battle.world.props = PropField.new()
	battle.world.add_child(battle.world.props)
	for side: String in battle.sides:
		battle.sides[side].supply = 2000.0
	return battle


func finish_strikes(battle: Battle) -> void:
	battle.sound.free()
	battle.fx.free()
	finish(battle)


func finish(battle: Battle) -> void:
	battle.navigator.finish()
	battle.supports.free()
	battle.world.free()
	battle.free()

## Whether a gun can hit something on the last part of a road.
func covers(battle: Battle, gun: Unit, road: PackedVector3Array) -> bool:
	for i in range(1, road.size()):
		for part in 10:
			var at := road[i - 1].lerp(road[i], part / 10.0)
			if at.distance_to(road[-1]) > 25.0 and at.distance_to(gun.position) < gun.def.weapons[0].range and battle.in_view(gun.position + Vector3.UP * 3.0, at + Vector3.UP * 2.5):
				return true
	return false
