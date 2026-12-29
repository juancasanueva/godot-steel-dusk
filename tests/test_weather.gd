extends TestCase


func _run(weather: Weather, seconds: float) -> void:
	for i in int(seconds * 4.0):
		weather.tick(0.25)


func test_clear_dusk_leaves_every_rule_alone() -> void:
	var weather := Weather.still()
	near(weather.sight(), 1.0, 0.0001, "sight")
	near(weather.lift(), 1.0, 0.0001, "helicopters")
	near(weather.scatter(), 1.0, 0.0001, "aim")
	for cost: int in [5, 9, 13, 20, 40]:
		for wheeled: bool in [false, true]:
			near(weather.grip(cost, wheeled), 1.0, 0.0001, "pace at cost %d" % cost)
	equal(weather.effects().size(), 0, "effects")
	_run(weather, 900.0)
	equal(weather.kind, "clear", "still weather stays")
	near(weather.hour, Weather.still().hour, 0.0001, "still hour stays")


func test_time_runs_through_midnight() -> void:
	var weather := Weather.new(23.5, "clear", false, 1)
	_run(weather, Weather.HOUR_LENGTH)
	near(weather.hour, 0.5, 0.01, "hour")
	equal(Weather.new(19.5, "clear", false, 1).clock(), "19:30")
	equal(Weather.new(5.0, "clear", false, 1).clock(), "05:00")


func test_nights_are_dark_and_days_are_not() -> void:
	for hour: float in [22.5, 0.0, 3.0]:
		near(Weather.new(hour, "clear", false, 1).darkness(), 1.0, 0.001, "darkness at %s" % hour)
	for hour: float in [7.0, 13.0, 19.5]:
		near(Weather.new(hour, "clear", false, 1).darkness(), 0.0, 0.001, "darkness at %s" % hour)


func test_darkness_fog_rain_and_snow_shorten_sight() -> void:
	var open := Weather.new(13.0, "clear", false, 1).sight()
	near(open, 1.0, 0.001, "clear day")
	check(Weather.new(0.0, "clear", false, 1).sight() < 0.8, "night")
	for kind: String in ["rain", "storm", "snow", "blizzard", "fog"]:
		var sight := Weather.new(13.0, kind, kind in ["snow", "blizzard"], 1).sight()
		check(sight < 0.95 and sight >= Weather.SHORTEST, "%s by day: %s" % [kind, sight])
	near(Weather.new(0.0, "fog", false, 1).sight(), Weather.SHORTEST, 0.12, "fog at night")


func test_street_lamps_give_vehicles_away_at_night() -> void:
	var night := Weather.new(0.0, "clear", false, 1)
	check(night.sight(1.0) > night.sight(0.0) + 0.15, "lit %s, dark %s" % [night.sight(1.0), night.sight(0.0)])
	var day := Weather.new(13.0, "rain", false, 1)
	near(day.sight(1.0), day.sight(0.0), 0.0001, "lamps do not matter by day")


func test_mud_and_snow_slow_vehicles_off_the_road() -> void:
	for kind: String in ["rain", "snow"]:
		var weather := Weather.new(13.0, kind, kind == "snow", 1)
		_run(weather, 60.0)
		check(weather.grip(30, false) < 0.92, "%s off the road: %s" % [kind, weather.grip(30, false)])
		check(weather.grip(30, true) < weather.grip(30, false), "%s is worse on wheels" % kind)
		check(weather.grip(5, false) > weather.grip(30, false), "%s on the road" % kind)


func test_storms_trouble_aircraft_and_aim() -> void:
	for kind: String in ["storm", "blizzard"]:
		var weather := Weather.new(13.0, kind, kind == "blizzard", 1)
		check(weather.lift() < 0.9, "%s helicopters" % kind)
		check(weather.scatter() > 1.15, "%s aim" % kind)
	near(Weather.new(13.0, "rain", false, 1).lift(), 1.0, 0.05, "rain helicopters")


func test_weather_changes_step_by_step_and_tells() -> void:
	for cold: bool in [false, true]:
		var weather := Weather.new(12.0, "cloudy", cold, 5)
		var heard: Array[String] = []
		var kinds: Array[String] = ["cloudy"]
		weather.turned.connect(func(kind: String) -> void: heard.append(kind))
		for i in 12000:
			var before := weather.rain + weather.snow
			weather.tick(0.25)
			check(absf(weather.rain + weather.snow - before) < 0.02, "rain and snow come and go slowly")
			if weather.kind != kinds.back():
				check(weather.kind in Weather.NEXT[cold][kinds.back()], "%s after %s" % [weather.kind, kinds.back()])
				kinds.append(weather.kind)
			check((weather.snow if not cold else weather.rain) == 0.0, "rain when it is mild, snow when it is cold")
		equal(heard, kinds.slice(1), "announced changes")
		check(kinds.size() > 8, "changes in 50 minutes: %d" % kinds.size())


func test_ground_gets_wet_and_dries_and_snow_settles() -> void:
	var weather := Weather.new(13.0, "clear", false, 1)
	near(weather.wet, 0.0, 0.001, "dry start")
	weather.turn("rain")
	_run(weather, 70.0)
	check(weather.wet > 0.6, "wet after a minute of rain: %s" % weather.wet)
	weather.turn("clear")
	_run(weather, 90.0)
	check(weather.wet < 0.45, "dries: %s" % weather.wet)
	var cold := Weather.new(13.0, "cloudy", true, 1)
	var old := cold.cover
	check(old > 0.1, "old snow lies on a cold day")
	cold.turn("snow")
	_run(cold, 70.0)
	check(cold.cover > old + 0.15, "new snow settles: %s after %s" % [cold.cover, old])


func test_lightning_only_strikes_in_a_thunderstorm() -> void:
	var strikes := {}
	for kind: String in ["storm", "rain", "blizzard"]:
		var weather := Weather.new(13.0, kind, kind == "blizzard", 3)
		weather.changing = false
		var count := [0]
		weather.struck.connect(func() -> void: count[0] += 1)
		_run(weather, 120.0)
		strikes[kind] = count[0]
	check(strikes.storm >= 6 and strikes.storm <= 30, "strikes in two minutes: %d" % strikes.storm)
	equal(strikes.rain, 0, "strikes in rain")
	equal(strikes.blizzard, 0, "strikes in a blizzard")


func test_effects_are_told_in_words() -> void:
	var text := ", ".join(Weather.new(0.0, "storm", false, 1).effects())
	for word: String in ["sight", "ground", "aircraft"]:
		check(text.to_lower().contains(word), "'%s' lacks %s" % [text, word])


func test_forecast_offers_four_different_windows() -> void:
	var seen := {}
	for id: String in ["berlin", "fulda", "wismar", "dresden", "torgau"]:
		for taken in 6:
			var windows := Weather.forecast(id, taken)
			equal(windows.size(), Weather.WINDOWS.size(), "windows")
			var kinds := {}
			for window in windows:
				check(Weather.KINDS.has(window.kind), "unknown weather %s" % window.kind)
				check(Weather.NEXT[window.cold].has(window.kind), "%s does not fit a %s day" % [window.kind, "cold" if window.cold else "mild"])
				kinds[window.kind] = true
				seen[window.kind] = true
			check(kinds.size() == windows.size(), "%s %d repeats itself: %s" % [id, taken, kinds.keys()])
			equal(Weather.forecast(id, taken), windows, "the same forecast when asked again")
	equal(seen.size(), Weather.KINDS.size(), "every kind of weather turns up: %s" % [seen.keys()])


func test_first_battle_can_start_in_the_signature_dusk() -> void:
	for id: String in ["berlin", "fulda", "wismar", "dresden", "torgau"]:
		equal(Weather.forecast(id, 0)[Weather.DUSK].kind, "clear", "%s at dusk" % id)


func test_lamp_light_is_read_from_the_map() -> void:
	var image := Image.create(4, 4, false, Image.FORMAT_RGB8)
	image.set_pixel(3, 0, Color(1, 1, 0))
	var data := MapData.new()
	data.play = 100.0
	near(data.lamp_at(Vector3(75, 0, -75)), 0.0, 0.001, "unknown lamps")
	data.keep_lamps(image)
	near(data.lamp_at(Vector3(75, 0, -75)), 1.0, 0.01, "under the lamp")
	near(data.lamp_at(Vector3(-75, 0, 75)), 0.0, 0.01, "in the dark")
	near(data.lamp_at(Vector3(500, 0, 0)), 0.0, 0.01, "outside")


func test_clear_dusk_keeps_the_signature_light() -> void:
	var look := Daylight.look(Weather.still())
	equal(look.sun, Color(1.0, 0.85, 0.78), "sun colour")
	near(look.power, 1.05, 0.0001, "sun")
	near(look.shade, 0.72, 0.0001, "shadows")
	near(look.pitch, -46.0, 0.0001, "sun height")
	near(look.yaw, -128.0, 0.0001, "sun direction")
	equal(look.ambient, Color(0.60, 0.53, 0.80), "ambient")
	near(look.ambient_power, 0.62, 0.0001, "ambient strength")
	equal(look.haze, Color(0.44, 0.36, 0.55), "haze")
	for name: String in ["lamps", "windows"]:
		near(look[name], 1.0, 0.0001, name)
	for name: String in ["day", "wet", "cover", "mist", "gale", "thickness"]:
		near(look[name], 0.0, 0.0001, name)
	equal(look.air, Color(1, 1, 1), "light on smoke and dust")


func test_light_follows_the_hour() -> void:
	var day := Daylight.look(Weather.new(12.5, "clear", false, 1))
	var dusk := Daylight.look(Weather.still())
	var night := Daylight.look(Weather.new(0.0, "clear", false, 1))
	check(day.power > dusk.power and dusk.power > night.power, "the sun is stronger by day")
	check(day.lamps < 0.05 and night.lamps > 1.1, "lamps burn at night")
	check(day.windows < 0.4, "few lights are on by day")
	check(night.stars > 0.5 and day.stars == 0.0, "stars")
	check(night.air.get_luminance() < 0.6 and day.air.get_luminance() > 1.1, "smoke and dust are lit by the hour")


func test_light_never_jumps() -> void:
	var weather := Weather.new(0.0, "clear", false, 1)
	var before := Daylight.look(weather)
	for step in 24 * 60:
		weather.hour = (step + 1) / 60.0
		var now := Daylight.look(weather)
		check(absf(now.power - before.power) < 0.03 and absf(now.ambient_power - before.ambient_power) < 0.03, "light at %s" % weather.clock())
		var turn := absf(wrapf(now.yaw - before.yaw, -180.0, 180.0))
		check(turn < 1.5, "sun turns %s degrees at %s" % [turn, weather.clock()])
		before = now


func test_clouds_soften_and_fog_thickens() -> void:
	var clear := Daylight.look(Weather.new(12.5, "clear", false, 1))
	var storm := Daylight.look(Weather.new(12.5, "storm", false, 1))
	var fog := Daylight.look(Weather.new(12.5, "fog", false, 1))
	check(storm.power < clear.power * 0.5 and storm.shade < clear.shade * 0.6, "weak sun and soft shadows under clouds")
	check(fog.thickness > 0.9 and storm.thickness < 0.7 and clear.thickness == 0.0, "haze")
	check(storm.lamps > 0.3, "lamps come on under storm clouds: %s" % storm.lamps)


func test_settings_keep_the_hour_and_the_lightning_switch() -> void:
	var path := "user://test_weather_settings.cfg"
	var settings := Settings.new()
	equal(settings.window, Weather.DUSK, "first hour")
	equal(settings.lightning, true, "lightning at first")
	settings.window = 3
	settings.lightning = false
	settings.store(path)
	var back := Settings.restore(path)
	equal(back.window, 3, "hour")
	equal(back.lightning, false, "lightning")
	settings.window = 9
	settings.store(path)
	equal(Settings.restore(path).window, 3, "an unknown hour is brought back into range")
	DirAccess.remove_absolute(path)


func test_icons_exist_for_every_weather() -> void:
	for kind: String in Weather.KINDS:
		for hour: float in [0.0, 13.0]:
			var weather := Weather.new(hour, kind, false, 1)
			check(ResourceLoader.exists("res://assets/icons/ui/%s.svg" % weather.icon()), "icon for %s at %s" % [kind, hour])


func test_chosen_weather_stays_while_the_hours_pass() -> void:
	for kind: String in Weather.KINDS:
		var weather := Weather.chosen(kind, 3, 5)
		for i in 9000:
			weather.tick(0.1)
		equal(weather.kind, kind, "after a quarter of an hour")
		check(weather.hour < 23.0, "the clock has moved on")
