extends TestCase
## Rules of the campaign: which places can be attacked and how the front line moves.

const PATH := "user://test_campaign.cfg"
## west - a - b - c - east, with d beside a and b.
const LAND := {"places": [{"id": "a", "x": 0.0, "z": 0.0}, {"id": "b", "x": 1.0, "z": 0.0}, {"id": "c", "x": 2.0, "z": 0.0}, {"id": "d", "x": 0.5, "z": 1.0}],
	"sides": {"west": "nato", "east": "russia", "neutral": ""},
	"neighbours": {"west": ["a", "neutral"], "a": ["west", "b", "d"], "b": ["a", "c", "d"], "c": ["b", "east"], "d": ["a", "b", "neutral"],
		"east": ["c"], "neutral": ["west", "d"]}}


func _fresh(side := "nato") -> Campaign:
	DirAccess.remove_absolute(PATH)
	return Campaign.new(LAND, side, PATH)


func test_everything_starts_in_enemy_hands() -> void:
	for side: String in ["nato", "russia"]:
		var campaign := _fresh(side)
		for id: String in ["a", "b", "c", "d"]:
			equal(campaign.holder(id), UnitCatalog.opponent(side), id)
		equal(campaign.holder("west"), "nato", "west")
		equal(campaign.holder("east"), "russia", "east")
		equal(campaign.holder("neutral"), "", "bystanders")


func test_only_places_next_to_your_own_ground_can_be_attacked() -> void:
	var nato := _fresh()
	equal(nato.targets(), ["a"] as Array[String], "first targets of NATO")
	equal(_fresh("russia").targets(), ["c"] as Array[String], "first targets of Russia")
	check(not nato.can_attack("b"), "b lies behind the front")
	check(not nato.can_attack("east"), "the enemy homeland is not a battlefield")
	check(not nato.can_attack("nowhere"), "unknown places cannot be attacked")


func test_a_victory_moves_the_front() -> void:
	var campaign := _fresh()
	campaign.conquer("a")
	equal(campaign.holder("a"), "nato", "the conquered place")
	equal(campaign.targets(), ["b", "d"] as Array[String], "next targets")
	check(not campaign.can_attack("a"), "own ground cannot be attacked")


func test_places_behind_the_front_cannot_be_taken() -> void:
	var campaign := _fresh()
	campaign.conquer("c")
	equal(campaign.holder("c"), "russia", "c")


func test_the_front_runs_between_the_two_sides_only() -> void:
	var campaign := _fresh()
	campaign.conquer("a")
	check(campaign.is_front("a", "b"), "between a and b")
	check(campaign.is_front("d", "a"), "between d and a, in any order")
	check(not campaign.is_front("west", "a"), "behind your own lines")
	check(not campaign.is_front("b", "c"), "behind the enemy lines")
	check(not campaign.is_front("d", "neutral"), "bystanders have no front")


func test_the_campaign_is_won_with_the_last_place() -> void:
	var campaign := _fresh()
	for id: String in ["a", "d", "b"]:
		campaign.conquer(id)
		check(not campaign.won(), "not won after " + id)
	campaign.conquer("c")
	check(campaign.won(), "won with every place taken")
	equal(campaign.targets().size(), 0, "targets left")


func test_progress_is_kept_for_each_side() -> void:
	_fresh().conquer("a")
	var russia := Campaign.new(LAND, "russia", PATH)
	equal(russia.taken(), 0, "Russia starts its own campaign")
	russia.conquer("c")
	equal(Campaign.new(LAND, "nato", PATH).holder("a"), "nato", "NATO progress after a restart")
	equal(Campaign.new(LAND, "russia", PATH).holder("c"), "russia", "Russian progress after a restart")


func test_starting_over_only_clears_one_side() -> void:
	var nato := _fresh()
	nato.conquer("a")
	Campaign.new(LAND, "russia", PATH).conquer("c")
	nato.reset()
	equal(Campaign.new(LAND, "nato", PATH).taken(), 0, "NATO")
	equal(Campaign.new(LAND, "russia", PATH).taken(), 1, "Russia")


func test_a_damaged_or_older_save_does_not_break_the_campaign() -> void:
	DirAccess.remove_absolute(PATH)
	var file := ConfigFile.new()
	file.set_value("campaign", "nato", ["a", "gone", 7, "a"])
	file.set_value("campaign", "russia", "nonsense")
	file.save(PATH)
	var nato := Campaign.new(LAND, "nato", PATH)
	equal(nato.taken(), 1, "only known places count, once")
	equal(Campaign.new(LAND, "russia", PATH).taken(), 0, "unreadable progress starts over")


func test_a_blocked_place_names_the_way_to_it() -> void:
	var campaign := _fresh()
	equal(campaign.way_to("c"), ["b"] as Array[String], "what to take before c")
	equal(campaign.way_to("a"), [] as Array[String], "a is open")


func test_the_suggested_target_is_open() -> void:
	var campaign := _fresh()
	equal(campaign.suggest("c"), "a", "blocked wishes fall back to a target")
	equal(campaign.suggest("a"), "a", "open wishes are kept")
	campaign.conquer("a")
	equal(campaign.suggest("a"), "b", "after a victory the nearest target comes next")


func test_an_unreadable_save_is_kept_beside_the_new_one() -> void:
	var damaged := "[campaign]\n\nnato=[\"a\", \"b"
	var kept := PATH + ".damaged"
	DirAccess.remove_absolute(kept)
	FileAccess.open(PATH, FileAccess.WRITE).store_string(damaged)
	Campaign.new(LAND, "nato", PATH).conquer("a")
	equal(FileAccess.get_file_as_string(kept), damaged, "the old file")
	equal(Campaign.new(LAND, "nato", PATH).taken(), 1, "the new campaign")
	check(not FileAccess.file_exists(PATH + ".new"), "no half-written file stays behind")
	DirAccess.remove_absolute(kept)
