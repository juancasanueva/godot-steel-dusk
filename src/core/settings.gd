class_name Settings
extends RefCounted
## Player preferences, stored in user://settings.cfg.

const PATH := "user://settings.cfg"
const QUALITY_NAMES: Array[String] = ["Battery", "Balanced", "Best"]
const DIFFICULTY_NAMES: Array[String] = ["Recruit", "Veteran", "Ace"]

var music := 0.7
var effects := 0.9
var quality := 2
var edge_scroll := false
var places := true
var taught := false
var told_flags := false  ## Knows that defences can be built at flags.
var told_hold := false  ## Knows how to add a vehicle to the selection.
var side := "nato"
var difficulty := 1
var map := "berlin"
var window := Weather.DUSK  ## Time of the attack, one of Weather.WINDOWS.
var language := ""  ## One of Words.LANGUAGES. Empty until the player chooses one, the device decides then.
var skirmish := false  ## The menu shows single battles instead of the campaign.
var mission := false  ## A skirmish at a place with a mission is that mission.
var sky := "clear"  ## Weather of a skirmish, one of Weather.KINDS.
var lightning := true  ## Flashes in a thunderstorm.


func _init() -> void:
	quality = 1 if OS.has_feature("mobile") else 2


static func restore(path := PATH) -> Settings:
	var out := Settings.new()
	var file := ConfigFile.new()
	if file.load(path) == OK:
		for key: String in out._keys():
			var value: Variant = file.get_value("player", key, out.get(key))
			if typeof(value) == typeof(out.get(key)):
				out.set(key, value)
	out.quality = clampi(out.quality, 0, 2)
	out.difficulty = clampi(out.difficulty, 0, 2)
	out.window = clampi(out.window, 0, Weather.WINDOWS.size() - 1)
	if not Words.LANGUAGES.has(out.language):
		out.language = ""
	if not Weather.KINDS.has(out.sky):
		out.sky = "clear"
	if not out.side in ["nato", "russia"]:
		out.side = "nato"
	return out


func store(path := PATH) -> void:
	var file := ConfigFile.new()
	for key: String in _keys():
		file.set_value("player", key, get(key))
	file.save(path)


func _keys() -> Array[String]:
	return ["music", "effects", "quality", "edge_scroll", "places", "taught", "told_flags", "told_hold", "side", "difficulty", "map", "window", "skirmish", "mission", "sky", "lightning", "language"]


func apply(viewport: Viewport, dusk: Dusk) -> void:
	for bus: Array in [["Music", music], ["Effects", effects]]:
		var index := AudioServer.get_bus_index(bus[0])
		if index >= 0:
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(bus[1], 0.0001)))
			AudioServer.set_bus_mute(index, bus[1] < 0.01)
	var phone := OS.has_feature("mobile")
	viewport.scaling_3d_scale = ([0.6, 0.77, 1.0] if phone else [0.67, 0.85, 1.0])[quality]
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X if phone else Viewport.MSAA_4X][quality]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 2048 if phone else 4096][quality], true)
	Engine.max_fps = 30 if quality == 0 and phone else 0
	if dusk:
		dusk.sun.directional_shadow_max_distance = [260.0, 420.0, 520.0][quality]
		dusk.environment.glow_enabled = quality > 0
