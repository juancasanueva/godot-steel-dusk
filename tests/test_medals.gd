extends TestCase
## What earns a medal, and how medals are kept.

const PATH := "user://test_medals.cfg"


func _fresh() -> Medals:
	DirAccess.remove_absolute(PATH)
	return Medals.new(PATH)


## A plain victory that earns nothing but what `more` adds.
func _battle(more := {}) -> Dictionary:
	var out := {"victory": true, "kind": "skirmish", "place": "leer", "side": "nato", "difficulty": 1, "clock": 900.0, "tickets": 300.0, "points": 3,
		"kills": 0, "losses": 5, "helicopters": 0, "aces": 0, "taken": false, "won": false, "night": false, "gale": false}
	out.merge(more, true)
	return out


func _ids(news: Array[Dictionary]) -> Array:
	return news.map(func(medal: Dictionary) -> String: return medal.id)


func test_a_plain_victory_earns_nothing() -> void:
	equal(_ids(_fresh().record(_battle())), [], "medals")


func test_every_feat_earns_its_medal_once() -> void:
	for feat: Array in [["ace", {"difficulty": 2}], ["spotless", {"losses": 0}], ["blitz", {"clock": 479.0}], ["hair", {"tickets": 49.0}], ["control", {"points": 5}],
			["hunter", {"helicopters": 3}], ["blue", {"won": true}], ["red", {"won": true, "side": "russia"}]]:
		var medals := _fresh()
		equal(_ids(medals.record(_battle(feat[1]))), [feat[0]], "medal for %s" % feat[1])
		equal(_ids(medals.record(_battle(feat[1]))), [], "%s the second time" % feat[0])


func test_a_lightning_war_ends_before_eight_minutes() -> void:
	equal(_ids(_fresh().record(_battle({"clock": 480.0}))), [], "medals after eight minutes")


func test_a_defeat_only_counts_what_was_destroyed() -> void:
	var medals := _fresh()
	equal(_ids(medals.record(_battle({"victory": false, "difficulty": 2, "losses": 0, "clock": 10.0, "tickets": 0.0, "points": 5, "night": true, "gale": true, "kills": 7}))), [], "medals")
	equal(medals.count("tanks"), 7, "vehicles destroyed")
	equal(medals.count("night"), 0, "victories at night")


func test_counts_add_up_to_bronze_silver_and_gold() -> void:
	var medals := _fresh()
	var goals: Array = Medals.LIST.tanks.goals
	equal(medals.level("tanks"), 0, "at first")
	medals.record(_battle({"kills": goals[0] - 1}))
	equal(medals.level("tanks"), 0, "one short")
	equal(medals.record(_battle({"kills": 1})), [{"id": "tanks", "level": 1}] as Array[Dictionary], "bronze")
	equal(medals.record(_battle({"kills": goals[2]})), [{"id": "tanks", "level": 3}] as Array[Dictionary], "straight to gold")
	equal(medals.next_goal("tanks"), goals[2], "the last goal stays")


func test_the_campaign_medals_need_the_campaign() -> void:
	var medals := _fresh()
	medals.record(_battle({"kind": "attack", "taken": true}))
	medals.record(_battle({"kind": "defend"}))
	medals.record(_battle())
	equal([medals.count("places"), medals.count("defence")], [1, 1], "places taken and defended")


func test_the_tour_counts_every_place_once() -> void:
	var medals := _fresh()
	for id: String in ["leer", "berlin", "leer"]:
		medals.record(_battle({"place": id}))
	equal(medals.count("tour"), 2, "places")


func test_medals_survive_closing_the_game() -> void:
	var medals := _fresh()
	medals.record(_battle({"kills": 60, "losses": 0}))
	var again := Medals.new(PATH)
	equal([again.count("tanks"), again.level("spotless"), again.count("tour")], [60, 3, 1], "after a restart")
	equal(again.earned(), medals.earned(), "number of medals")


func test_a_damaged_file_starts_empty_and_is_kept_aside() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string("[medals]\n\ncounts={\"tanks\": \"many\", \"nothing\": 3, \"ace\": -4}\nplaces=7")
	var medals := Medals.new(PATH)
	equal([medals.count("tanks"), medals.count("ace"), medals.count("tour")], [0, 0, 0], "nonsense is ignored")
	medals.record(_battle({"kills": 2}))
	equal(Medals.new(PATH).count("tanks"), 2, "and counting goes on")
	DirAccess.remove_absolute(PATH)


func test_every_medal_can_be_shown() -> void:
	for id: String in Medals.LIST:
		var medal: Dictionary = Medals.LIST[id]
		check(medal.name != "" and medal.text != "", id + " has a name and a text")
		check(medal.goals.size() in [1, 3], id + " has one goal or three")
		check(ResourceLoader.exists("res://assets/icons/ui/%s.svg" % medal.icon), id + " has a picture")
