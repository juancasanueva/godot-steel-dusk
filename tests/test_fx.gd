extends TestCase
## What explosions leave behind: smoke over craters and burning pieces.

const TANK_SHELL := 0.6
const HOWITZER := 15.0 / 8.5
const BOMB := 21.0 / 8.5


func effects() -> Fx:
	var costs := PackedByteArray()
	costs.resize(16 * 16)
	costs.fill(12)
	var ids := PackedByteArray()
	ids.resize(16 * 16 * 2)
	var heights := PackedFloat32Array()
	heights.resize(5 * 5)
	heights.fill(3.0)
	var data := MapData.new()
	data.setup({"half": 96.0, "play": 96.0, "nav_size": 16, "nav_cell": 12.0, "height_step": 48.0}, heights, costs, ids, PackedFloat32Array([0, 0, 0, 0, 0, 0]))
	var fx := Fx.new()
	fx.data = data
	(Engine.get_main_loop() as SceneTree).root.add_child(fx)
	fx._ready()  # The tree of the test runner has not started yet.
	return fx


func test_only_heavy_explosions_leave_a_crater_that_smokes() -> void:
	var fx := effects()
	fx.explosion(Vector3(0, 3, 0), TANK_SHELL)
	equal(fx._smoulders.size(), 0, "smoke after a tank shell")
	fx.explosion(Vector3(0, 40, 0), 2.0, false)
	equal(fx._smoulders.size(), 0, "smoke after an explosion in the air")
	fx.explosion(Vector3(0, 3, 0), HOWITZER)
	equal(fx._smoulders.size(), 1, "smoke after a howitzer shell")
	equal(fx._embers.size(), 0, "burning pieces of a howitzer shell")
	fx.explosion(Vector3(20, 3, 0), BOMB)
	check(fx._embers.size() >= 4, "a bomb scatters burning pieces, not %d" % fx._embers.size())
	fx.free()


func test_craters_smoke_for_ten_to_twenty_seconds() -> void:
	for power: float in [HOWITZER, BOMB]:
		var fx := effects()
		fx.explosion(Vector3(0, 3, 0), power)
		for i in 100:
			fx._process(0.1)
		equal(fx._smoulders.size(), 1, "smoke after 10 seconds at %.1f" % power)
		for i in 100:
			fx._process(0.1)
		equal(fx._smoulders.size(), 0, "smoke after 20 seconds at %.1f" % power)
		fx.free()


func test_burning_fuel_smokes_for_a_minute() -> void:
	var fx := effects()
	fx.blaze(Vector3(0, 3, 0), RaidMission.BLAZE)
	equal(fx._fireballs.size(), 1, "a ball of fire rises")
	for i in 500:
		fx._process(0.1)
	equal(fx._smoulders.size(), 1, "smoke after 50 seconds")
	for i in 150:
		fx._process(0.1)
	equal(fx._smoulders.size(), 0, "smoke after 65 seconds")
	fx.free()


func test_burning_pieces_end_on_the_ground() -> void:
	var fx := effects()
	fx.explosion(Vector3(0, 3, 0), BOMB)
	var lowest := INF
	for i in 100:
		for piece in fx._embers:
			lowest = minf(lowest, piece.at.y)
		fx._process(0.05)
	check(lowest >= 3.0, "a piece got down to %.1f" % lowest)
	equal(fx._embers.size(), 0, "pieces after five seconds")
	fx.free()


func test_a_long_bombardment_does_not_smoke_everywhere() -> void:
	var fx := effects()
	for i in Fx.SMOULDERS + 5:
		fx.smoulder(Vector3(i, 3, 0), 2.0, 10.0)
	equal(fx._smoulders.size(), Fx.SMOULDERS, "places that smoke")
	equal(fx._smoulders[0].at.x, 5.0, "the oldest ones stop first")
	fx.free()
