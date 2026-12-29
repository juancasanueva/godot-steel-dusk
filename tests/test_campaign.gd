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


# --- Counter-attacks --------------------------------------------------------

func _two_taken() -> Campaign:
	var campaign := _fresh()
	campaign.settle("a", true, 0.0)
	campaign.settle("b", true, 0.0)
	return campaign


func test_the_enemy_strikes_back_at_a_place_on_the_front() -> void:
	var campaign := _two_taken()
	var report := campaign.settle("c", false, 1.0)
	check(campaign.threat in ["a", "b"], "a taken place beside the enemy is threatened: " + campaign.threat)
	equal(report.threat, campaign.threat, "the report names it")
	check(campaign.can_fight(campaign.threat), "it can be defended")
	check(not campaign.can_attack(campaign.threat), "but that is no attack")
	equal(Campaign.new(LAND, "nato", PATH).threat, campaign.threat, "the threat survives closing the game")


func test_the_place_just_fought_over_is_not_threatened() -> void:
	for i in 20:
		var campaign := _fresh()
		campaign.settle("a", true, 0.0)
		campaign.settle("b", true, 1.0)
		equal(campaign.threat, "a", "the other place")


func test_a_chance_of_nothing_never_brings_a_counter_attack() -> void:
	equal(_two_taken().threat, "", "threat")


func test_the_enemy_leaves_a_small_foothold_alone() -> void:
	var campaign := _fresh()
	campaign.settle("a", true, 1.0)
	campaign.settle("b", false, 1.0)
	equal(campaign.threat, "", "with one place taken")


func test_places_behind_the_front_are_not_threatened() -> void:
	var campaign := _two_taken()
	campaign.settle("d", true, 0.0)
	campaign.settle("c", false, 1.0)
	equal(campaign.threat, "b", "only b touches the enemy")


func test_a_defended_place_stays_and_the_enemy_rests() -> void:
	var campaign := _two_taken()
	campaign.settle("c", false, 1.0)
	var place := campaign.threat
	var report := campaign.settle(place, true, 1.0)
	equal(campaign.holder(place), "nato", "the defended place")
	equal([campaign.threat, report.taken, report.lost], ["", "", ""], "no new threat, nothing taken or lost")


func test_a_lost_defence_gives_the_place_back() -> void:
	var campaign := _two_taken()
	campaign.settle("c", false, 1.0)
	var place := campaign.threat
	var report := campaign.settle(place, false, 1.0)
	equal(campaign.holder(place), "russia", "the lost place")
	equal([campaign.threat, report.lost, campaign.taken()], ["", place, 1], "it is reported, and no other attack follows at once")
	equal(Campaign.new(LAND, "nato", PATH).taken(), 1, "also after closing the game")


func test_a_threatened_place_falls_when_the_player_fights_elsewhere() -> void:
	var campaign := _two_taken()
	campaign.settle("c", false, 1.0)
	var place := campaign.threat
	var report := campaign.settle("c", true, 1.0)
	equal(campaign.holder(place), "russia", "the abandoned place")
	equal([report.taken, report.lost], ["c", place], "report")


func test_taking_the_last_place_ends_the_war_whatever_is_threatened() -> void:
	var campaign := _two_taken()
	campaign.settle("d", true, 0.0)
	campaign.settle("c", false, 1.0)
	campaign.settle("c", true, 1.0)
	check(campaign.won(), "won")
	equal(campaign.threat, "", "nobody is left to attack")


func test_losing_everything_leaves_a_way_back() -> void:
	var campaign := _two_taken()
	for i in 6:
		campaign.settle(campaign.threat if campaign.threat else "c", false, 1.0)
		check(not campaign.targets().is_empty(), "something can be attacked after defeat %d" % i)


# --- Veterans ---------------------------------------------------------------

func test_the_three_best_survivors_with_a_rank_come_along() -> void:
	var campaign := _fresh()
	campaign.keep_veterans([{"id": "fennek", "rank": 1, "dealt": 300.0}, {"id": "m1a2", "rank": 0, "dealt": 200.0},
		{"id": "leopard2a7", "rank": 3, "dealt": 1600.0}, {"id": "bradley", "rank": 1, "dealt": 500.0}, {"id": "ah64", "rank": 2, "dealt": 800.0}])
	equal(campaign.veterans.map(func(v: Dictionary) -> String: return v.id), ["leopard2a7", "ah64", "bradley"], "veterans")
	equal(Campaign.new(LAND, "nato", PATH).veterans, campaign.veterans, "after closing the game")
	equal(Campaign.new(LAND, "russia", PATH).veterans.size(), 0, "the other side has its own")
	campaign.reset()
	equal(Campaign.new(LAND, "nato", PATH).veterans.size(), 0, "after starting over")


func test_damaged_veterans_are_ignored() -> void:
	var campaign := _fresh()
	campaign.conquer("a")
	var file := ConfigFile.new()
	file.load(PATH)
	file.set_value("veterans", "nato", ["x", {"id": "t90m", "rank": 1, "dealt": 300.0}, {"id": "nothing", "rank": 1, "dealt": 1.0}, {"id": "fennek"}, {"id": "m1a2", "rank": 2, "dealt": 900.0}])
	file.set_value("threat", "nato", "c")
	file.save(PATH)
	var again := Campaign.new(LAND, "nato", PATH)
	equal(again.veterans.map(func(v: Dictionary) -> String: return v.id), ["m1a2"], "only vehicles of this side with a rank")
	equal(again.threat, "", "a place that is not held cannot be threatened")


func test_veterans_take_the_place_of_ordinary_vehicles() -> void:
	var ordinary := UnitCatalog.opening_force("nato")
	equal(ordinary.size(), 5, "opening force")
	var force := UnitCatalog.opening_force("nato", [{"id": "leopard2a7", "rank": 2, "dealt": 800.0}, {"id": "m1a2", "rank": 1, "dealt": 300.0}])
	equal(force.size(), 5, "the force does not grow")
	equal(force.map(func(v: Dictionary) -> String: return v.id), ["leopard2a7", "m1a2", "leopard2a7", "bradley", "bradley"], "the same type first, else the cheapest")
	equal(force[0].rank, 2, "the veteran keeps its rank")
	equal(force[2].rank, 0, "the others have none")
