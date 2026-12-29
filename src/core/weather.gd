class_name Weather
extends RefCounted
## The hour and the weather of a battle: how both change, and what they do to every vehicle alike. No scene nodes.

signal turned(kind: String)  ## Another kind of weather is coming in.
signal struck  ## Lightning.

const KINDS := {
	"clear": {"name": "Clear sky", "news": "The sky is clearing", "clouds": 0.12, "rain": 0.0, "snow": 0.0, "fog": 0.0, "wind": 0.2, "thunder": 0.0},
	"cloudy": {"name": "Cloudy", "news": "Clouds are moving in", "clouds": 0.75, "rain": 0.0, "snow": 0.0, "fog": 0.0, "wind": 0.4, "thunder": 0.0},
	"rain": {"name": "Rain", "news": "It starts to rain", "clouds": 0.9, "rain": 0.6, "snow": 0.0, "fog": 0.08, "wind": 0.45, "thunder": 0.0},
	"storm": {"name": "Thunderstorm", "news": "A thunderstorm is breaking", "clouds": 1.0, "rain": 1.0, "snow": 0.0, "fog": 0.12, "wind": 1.0, "thunder": 1.0},
	"snow": {"name": "Snow", "news": "It starts to snow", "clouds": 0.85, "rain": 0.0, "snow": 0.6, "fog": 0.1, "wind": 0.3, "thunder": 0.0},
	"blizzard": {"name": "Blizzard", "news": "A blizzard is coming in", "clouds": 1.0, "rain": 0.0, "snow": 1.0, "fog": 0.3, "wind": 1.0, "thunder": 0.0},
	"fog": {"name": "Fog", "news": "Fog is rising", "clouds": 0.55, "rain": 0.0, "snow": 0.0, "fog": 1.0, "wind": 0.05, "thunder": 0.0},
}
## What may follow what, on a mild day (false) and on a cold one (true).
const NEXT := {
	false: {"clear": ["cloudy", "cloudy", "fog"], "cloudy": ["rain", "rain", "clear"], "rain": ["storm", "cloudy"], "storm": ["rain"], "fog": ["clear", "cloudy"]},
	true: {"clear": ["cloudy", "cloudy", "fog"], "cloudy": ["snow", "snow", "clear"], "snow": ["blizzard", "cloudy"], "blizzard": ["snow"], "fog": ["clear", "cloudy"]},
}
const FLOWING: Array[String] = ["clouds", "rain", "snow", "fog", "wind", "thunder"]
## The times at which a place can be attacked.
const WINDOWS: Array[Dictionary] = [{"name": "Dawn", "hour": 5.6}, {"name": "Day", "hour": 12.5}, {"name": "Dusk", "hour": 19.2}, {"name": "Night", "hour": 23.0}]
const DUSK := 2
const SAVED: Array[String] = ["hour", "kind", "cold", "changing", "clouds", "rain", "snow", "fog", "wind", "thunder", "wet", "cover", "_pace", "_left", "_next_strike"]
const HOUR_LENGTH := 200.0  ## Seconds of battle in which an hour passes.
const CHANGE := 28.0  ## Seconds that a full change of weather takes.
const SPELL := Vector2(110.0, 210.0)  ## Shortest and longest time between two changes.
const SHORTEST := 0.45  ## Sight never drops below this share.

var hour: float
var kind: String
var cold: bool
var changing := true  ## False holds the kind of weather.
var clouds := 0.0
var rain := 0.0
var snow := 0.0  ## Falling snow.
var fog := 0.0
var wind := 0.0
var thunder := 0.0
var wet := 0.0  ## Water on the ground.
var cover := 0.0  ## Snow on the ground.

var _pace := 1.0
var _left := 0.0
var _next_strike := 5.0
var _rng := RandomNumberGenerator.new()


func _init(at_hour: float, start: String, is_cold: bool, random_seed: int) -> void:
	_rng.seed = random_seed
	begin(at_hour, start, is_cold)


## Sets hour and weather at once, as if they had been like this for a while.
func begin(at_hour: float, start: String, is_cold: bool) -> void:
	hour = at_hour
	kind = start
	cold = is_cold
	for flow in FLOWING:
		set(flow, KINDS[kind][flow])
	wet = rain * 1.1
	cover = 0.0 if not cold else 0.4 if snow == 0.0 else 0.5 + snow * 0.3
	_left = _rng.randf_range(SPELL.x, SPELL.y)


## The dusk the game was made in. Neither hour nor weather change.
static func still() -> Weather:
	var out := Weather.new(19.5, "clear", false, 0)
	out.changing = false
	out._pace = 0.0
	return out


func to_save() -> Dictionary:
	var out := {"chance": _rng.state}
	for key in SAVED:
		out[key] = get(key)
	return out


static func from_save(saved: Dictionary) -> Weather:
	var out := Weather.new(saved.hour, saved.kind, saved.cold, 0)
	for key in SAVED:
		out.set(key, saved[key])
	out._rng.state = saved.chance
	return out


## The weather in which a battle starts when a place is attacked in one of the WINDOWS.
static func expected(place: String, taken: int, window: int, random_seed: int) -> Weather:
	var plan := forecast(place, taken)[window]
	return Weather.new(WINDOWS[window].hour, plan.kind, plan.cold, random_seed)


## Weather that the player has chosen. The hours pass, but it stays.
static func chosen(kind_: String, window: int, random_seed: int) -> Weather:
	var out := Weather.new(WINDOWS[window].hour, kind_, KINDS[kind_].snow > 0.0, random_seed)
	out.changing = false
	return out


## What to expect at each of the WINDOWS: kind and cold. Stays the same until another place is taken.
static func forecast(place: String, taken: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s at %d" % [place, taken])
	var is_cold := rng.randf() < 0.45
	var choice: Array = NEXT[is_cold].keys()
	var out: Array[Dictionary] = []
	for i in WINDOWS.size():
		var pick: String = "clear"
		if i != DUSK or taken > 0:
			pick = choice[rng.randi() % choice.size()]
			# The first battle can always begin under the clear evening sky.
			while taken == 0 and pick == "clear":
				pick = choice[rng.randi() % choice.size()]
		choice.erase(pick)
		out.append({"kind": pick, "cold": is_cold})
	return out


func tick(delta: float) -> void:
	hour = fposmod(hour + delta * _pace / HOUR_LENGTH, 24.0)
	if changing:
		_left -= delta
		if _left <= 0.0:
			var follow: Array = NEXT[cold][kind]
			turn(follow[_rng.randi() % follow.size()])
	for flow in FLOWING:
		set(flow, move_toward(get(flow), KINDS[kind][flow], delta / CHANGE))
	wet = clampf(wet + delta * (rain / 45.0 if rain > 0.05 else -1.0 / 130.0), 0.0, 1.0)
	cover = clampf(cover + delta * (snow / 110.0 if snow > 0.05 else -1.0 / 1500.0), 0.0, 1.0)
	if thunder > 0.5:
		_next_strike -= delta
		if _next_strike <= 0.0:
			_next_strike = _rng.randf_range(4.0, 14.0)
			struck.emit()


## Another kind of weather comes in.
func turn(to: String) -> void:
	_left = _rng.randf_range(SPELL.x, SPELL.y)
	if to != kind:
		kind = to
		turned.emit(kind)


# --- Rules, the same for both sides -------------------------------------------

## 0 by day, 1 at night.
func darkness() -> float:
	return smoothstep(20.3, 22.3, hour) if hour > 12.0 else smoothstep(6.2, 4.6, hour)


func gale() -> float:
	return smoothstep(0.55, 1.0, wind)


## Share of its normal distance over which a vehicle sees something. `lamps` is the street light that falls on it.
func sight(lamps := 0.0) -> float:
	var dark := darkness() * (1.0 - clampf(lamps, 0.0, 1.0) * 0.85)
	return maxf((1.0 - 0.30 * dark) * (1.0 - 0.42 * fog) * (1.0 - 0.16 * rain) * (1.0 - 0.20 * snow), SHORTEST)


## Share of its normal pace that a vehicle keeps on ground of this navigation cost.
func grip(cost: int, wheeled: bool) -> float:
	var depth := maxf(wet if cover == 0.0 else 0.0, cover)
	if cost <= 9:
		return 1.0 - 0.06 * cover
	return 1.0 - (0.30 if wheeled else 0.20) * depth * (1.0 if cost > 13 else 0.5)


## Share of their normal pace that helicopters keep.
func lift() -> float:
	return 1.0 - 0.22 * gale()


## How much further shots, shells and bombs stray.
func scatter() -> float:
	return 1.0 + 0.35 * gale()


## How far vehicles have their lights on.
func lights() -> float:
	return clampf(darkness() + 0.6 * fog + 0.45 * thunder + 0.35 * snow, 0.0, 1.0)


# --- Words --------------------------------------------------------------------

func title() -> String:
	return Words.t(KINDS[kind].name)


func icon() -> String:
	return "weather_%s" % ("night" if kind == "clear" and darkness() > 0.5 else kind)


func clock() -> String:
	var minutes := int(roundf(hour * 60.0)) % 1440
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## What the player has to expect, in a few words each.
func effects() -> PackedStringArray:
	var out := PackedStringArray()
	if sight() < 0.97:
		out.append(Words.t("Sight %d%%") % roundi(sight() * 100.0))
	if grip(30, false) < 0.97:
		out.append(Words.t("Deep snow off the road") if cover > 0.0 else Words.t("Soft ground off the road"))
	if lift() < 0.97:
		out.append(Words.t("Gusts trouble aircraft and aim"))
	return out
