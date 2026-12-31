extends TestCase
## Every text of the game has to exist in every language.

const TABLE := "res://translations/words.csv"


func _rows() -> Dictionary:
	var out := {}
	var file := FileAccess.open(TABLE, FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() > 1:
			out[line[0].c_unescape()] = Array(line.slice(1))
	return out


func test_translations_are_complete_and_take_the_same_values() -> void:
	var slots := RegEx.create_from_string("%[a-z]")
	var values := func(text: String) -> Array: return slots.search_all(text.replace("%%", "")).map(func(m: RegExMatch) -> String: return m.get_string())
	var rows := _rows()
	check(rows.size() > 200, "the table was read")
	for key: String in rows:
		equal(rows[key].size(), Words.LANGUAGES.size() - 1, "languages of '%s'" % key)
		for text: String in rows[key]:
			check(text.strip_edges() != "", "a translation of '%s' is missing" % key)
			equal(values.call(text), values.call(key), "values in '%s'" % text)
			equal(text.count("%"), key.count("%"), "percent signs in '%s'" % text)


## The table can be complete and the game still not find a text, for example one with a line break.
func test_the_game_finds_every_translation() -> void:
	var before := TranslationServer.get_locale()
	var rows := _rows()
	var languages := Words.LANGUAGES.keys()
	for i in range(1, languages.size()):
		TranslationServer.set_locale(languages[i])
		for key: String in rows:
			equal(Words.t(key), String(rows[key][i - 1]).c_unescape(), "'%s' in %s" % [key, languages[i]])
	TranslationServer.set_locale(before)


## Run tools/fonts/subset_noto.py when a character is missing.
func test_the_fonts_have_every_character() -> void:
	var rows := _rows()
	var languages := Words.LANGUAGES.keys()
	for i in range(1, languages.size()):
		var fonts: Array = [UiStyle.NOTO[languages[i]]] if UiStyle.NOTO.has(languages[i]) else []
		var missing := {}
		for letter in "".join(rows.values().map(func(r: Array) -> String: return r[i - 1])) + Words.LANGUAGES[languages[i]]:
			for font: FontFile in [UiStyle.MEDIUM, UiStyle.SEMIBOLD, UiStyle.BOLD]:
				font.fallbacks = []
				if letter != "\n" and not (fonts + [font]).any(func(f: Font) -> bool: return f.has_char(letter.unicode_at(0))):
					missing[letter] = true
		equal(missing.keys(), [], "characters of %s that are not in the fonts" % languages[i])


## Regions share a language, and a language without a translation gets English.
func test_every_device_gets_one_of_the_languages() -> void:
	var expected := {"sv_SE": "en", "ar_EG": "en", "zh_Hans_CN": "zh", "ja_JP": "ja", "ko_KR": "ko", "": "en", "en_GB": "en", "de": "de", "de_AT": "de", "es_MX": "es", "fr_CA": "fr", "it_CH": "it", "pt_PT": "pt", "tr_TR": "tr", "ru_RU": "ru"}
	for device: String in expected:
		equal(Words.nearest(device), expected[device], "language of a device in '%s'" % device)


func test_the_device_decides_until_a_language_is_chosen() -> void:
	equal(Words.LANGUAGES.keys(), ["en", "de", "es", "fr", "it", "pt", "nl", "pl", "cs", "tr", "ru", "zh", "ja", "ko"], "languages to choose from")
	equal(Words.spoken(""), Words.nearest(OS.get_locale()), "nothing chosen")
	equal(Words.spoken("de"), "de", "German chosen")


func test_the_catalogues_are_translated() -> void:
	var texts: Array = Settings.QUALITY_NAMES + Settings.DIFFICULTY_NAMES + UnitCatalog.FACTION_NAMES.values() + UnitCatalog.ROLE_NAMES.values()
	for kind: Dictionary in Weather.KINDS.values():
		texts.append_array([kind.name, kind.news])
	for window in Weather.WINDOWS:
		texts.append(window.name)
	for support: Dictionary in UnitCatalog.SUPPORTS.values():
		texts.append_array([support.name, support.hint, support.warning])
	for medal: Dictionary in Medals.LIST.values():
		texts.append_array([medal.name, medal.text])
	texts.append_array(MedalsView.LEVELS.slice(1))
	for reward: Dictionary in Rewards.KINDS.values():
		texts.append_array([reward.name, reward.about])
	for lesson: Array in Hud.LESSONS:
		texts.append_array(lesson.slice(1))
	for id in UnitCatalog.defences("nato"):
		texts.append_array([UnitCatalog.UNITS[id].name, UnitCatalog.DEFENCE_HINTS[UnitCatalog.UNITS[id].role]])
	for credit in AboutView.CREDITS:
		texts.append(credit.title)
	var rows := _rows()
	for text: String in texts:
		check(rows.has(text), "'%s' is not in the table" % text)


## Texts that stand in the code itself: what goes to t(), and the titles and buttons of the panels.
func test_the_texts_in_the_code_are_translated() -> void:
	var rows := _rows()
	var found := 0
	var wanted := RegEx.create_from_string("(?:Words\\.t|Dialogs\\.modal|(?<![.\\w])modal|button|_row|_slider|_switch|message|confirm|_line|_centred|icon_button|_command|UiStyle\\.label|UiStyle\\.primary|hinted\\.emit|notice\\.emit)\\((?:[a-z_\\[\\]0-9]+, |\"[a-z_]+\", (?:\\d+, )?)*\"((?:[^\"\\\\]|\\\\.)*)\"")
	for path in _scripts("res://src"):
		for hit in wanted.search_all(FileAccess.get_file_as_string(path)):
			var text := hit.get_string(1).c_unescape()
			if text.replace("%d", "").to_lower() == text.replace("%d", "").to_upper() or text == text.to_lower() and not text.contains(" ") or text == "STEEL DUSK":
				continue
			found += 1
			check(rows.has(text), "%s: '%s' is not in the table" % [path.get_file(), text])
	# Hints and refusals can depend on something: every sentence in such a line counts.
	var hints := RegEx.create_from_string("(?m)^.*(?:_say\\(|toast\\(|_refuse\\(|hinted\\.emit\\(|var why := |\treturn \").*$")
	var sentence := RegEx.create_from_string("\"([A-Z][^\"]*[a-z] [^\"]+|[A-Z]{4,})\"")
	for path: String in ["res://src/battle/battle.gd", "res://src/battle/deployment.gd", "res://src/control/player_control.gd", "res://src/ui/hud.gd"]:
		for line in hints.search_all(FileAccess.get_file_as_string(path)):
			for hit in sentence.search_all(line.get_string()):
				found += 1
				check(rows.has(hit.get_string(1)), "%s: '%s' is not in the table" % [path.get_file(), hit.get_string(1)])
	for texts: Dictionary in [ScoreBar.CONVOY, ScoreBar.RAID, ConvoyButton.TEXTS, Mission.ABOUT]:
		for text: String in texts.values():
			check(rows.has(text), "'%s' is not in the table" % text)
	var said := RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for path: String in ["res://src/battle/bridge_mission.gd", "res://src/battle/convoy_mission.gd", "res://src/battle/raid_mission.gd", "res://src/ui/group_bar.gd", "res://src/ui/group_button.gd"]:
		for hit in said.search_all(FileAccess.get_file_as_string(path)):
			check(rows.has(hit.get_string(1)), "%s: '%s' is not in the table" % [path.get_file(), hit.get_string(1)])
	check(found > 90, "the code was searched: %d texts" % found)


func test_maps_are_translated() -> void:
	var before := TranslationServer.get_locale()
	Words.apply("de")
	var land := MapFile.open("campaign/germany")
	check(land.meta.places.any(func(p: Dictionary) -> bool: return p.name == "Köln" and p.subtitle == "Dom und Rheinbrücken"), "places on the campaign map")
	equal(land.meta.lands[0].name, "DÄNEMARK", "neighbours")
	equal(MapFile.open("torgau").meta.objectives[4].name, "Elbbrücke", "control points")
	Words.apply("es")
	equal(MapFile.open("cologne").meta.name, "Colonia", "the battlefield")
	var rows := _rows()
	Words.apply("en")
	for place: Dictionary in MapFile.open("campaign/germany").meta.places:
		check(rows.has(place.subtitle), "'%s' is not in the table" % place.subtitle)
	TranslationServer.set_locale(before)


func test_other_languages_fall_back_to_english() -> void:
	var before := TranslationServer.get_locale()
	Words.apply("sv")
	equal(Words.t("Attack"), "Attack", "Swedish is not there")
	TranslationServer.set_locale("es_ES")
	equal(Words.t("Attack"), "Atacar", "regions do not matter")
	TranslationServer.set_locale("fr_CA")
	equal(Words.t("Attack"), "Attaquer", "French")
	TranslationServer.set_locale("it_IT")
	equal(Words.t("Attack"), "Attacca", "Italian")
	TranslationServer.set_locale(before)


func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder + "/" + file)
	for inner in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder + "/" + inner))
	return out
