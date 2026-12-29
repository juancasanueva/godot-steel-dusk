extends TestCase


func test_credits_name_every_source_and_link_to_it() -> void:
	var all := str(AboutView.CREDITS)
	for source: String in ["© OpenStreetMap contributors", "ODbL", "© BKG (2026)", "dl-de/by-2-0", "Natural Earth", "Mapzen", "Godot Engine", "Barlow"]:
		check(all.contains(source), source)
	for credit: Dictionary in AboutView.CREDITS:
		check(String(credit.link).begins_with("https://"), "link of " + credit.title)


func test_licences_cover_the_engine_its_parts_and_the_font() -> void:
	var text := "\n".join(AboutView.licence_texts())
	check(text.contains(Engine.get_license_text().strip_edges()), "licence of Godot")
	check(text.contains("SIL OPEN FONT LICENSE Version 1.1"), "licence of the font")
	check(text.contains("The Barlow Project Authors"), "authors of the font")
	for part: Dictionary in Engine.get_copyright_info():
		check(text.contains(part.name), part.name)
	for id: String in Engine.get_license_info():
		check(text.contains(String(Engine.get_license_info()[id]).strip_edges()), "text of " + id)


func test_more_games_leads_to_the_page_of_the_developer() -> void:
	equal(AboutView.MORE_GAMES, "https://apps.apple.com/developer/juan-casanueva/id427769040")
