class_name Daylight
extends RefCounted
## Works out how the world is lit at an hour and in some weather. Only numbers and colours; Dusk applies them.

const NIGHT := {"pitch": -52.0, "yaw": -160.0, "sun": Color(0.56, 0.68, 1.0), "power": 0.42, "shade": 0.55, "ambient": Color(0.35, 0.41, 0.69), "ambient_power": 0.56,
	"top": Color(0.020, 0.028, 0.085), "middle": Color(0.050, 0.065, 0.16), "horizon": Color(0.11, 0.12, 0.25), "haze": Color(0.085, 0.095, 0.21),
	"lamps": 1.35, "windows": 0.85, "stars": 1.0, "day": 0.0, "air": Color(0.36, 0.40, 0.62)}
const DUSK := {"pitch": -46.0, "yaw": -128.0, "sun": Color(1.0, 0.85, 0.78), "power": 1.05, "shade": 0.72, "ambient": Color(0.60, 0.53, 0.80), "ambient_power": 0.62,
	"top": Color(0.16, 0.14, 0.34), "middle": Color(0.46, 0.33, 0.56), "horizon": Color(0.93, 0.58, 0.50), "haze": Color(0.44, 0.36, 0.55),
	"lamps": 1.0, "windows": 1.0, "stars": 0.6, "day": 0.0, "air": Color(1, 1, 1)}
const DAWN := {"pitch": -32.0, "yaw": 128.0, "sun": Color(1.0, 0.76, 0.58), "power": 0.95, "shade": 0.62, "ambient": Color(0.56, 0.58, 0.82), "ambient_power": 0.62,
	"top": Color(0.20, 0.27, 0.50), "middle": Color(0.60, 0.52, 0.64), "horizon": Color(1.0, 0.72, 0.50), "haze": Color(0.55, 0.48, 0.58),
	"lamps": 0.75, "windows": 0.55, "stars": 0.15, "day": 0.25, "air": Color(1.0, 0.98, 1.0)}
const MORNING := {"pitch": -42.0, "yaw": 92.0, "sun": Color(1.0, 0.93, 0.80), "power": 1.45, "shade": 0.72, "ambient": Color(0.62, 0.70, 0.88), "ambient_power": 0.66,
	"top": Color(0.20, 0.38, 0.68), "middle": Color(0.46, 0.63, 0.83), "horizon": Color(0.86, 0.86, 0.84), "haze": Color(0.62, 0.70, 0.80),
	"lamps": 0.0, "windows": 0.25, "stars": 0.0, "day": 0.85, "air": Color(1.28, 1.28, 1.26)}
const NOON := {"pitch": -58.0, "yaw": 24.0, "sun": Color(1.0, 0.96, 0.88), "power": 1.62, "shade": 0.74, "ambient": Color(0.62, 0.74, 0.92), "ambient_power": 0.68,
	"top": Color(0.16, 0.36, 0.70), "middle": Color(0.40, 0.62, 0.86), "horizon": Color(0.78, 0.87, 0.93), "haze": Color(0.62, 0.74, 0.86),
	"lamps": 0.0, "windows": 0.16, "stars": 0.0, "day": 1.0, "air": Color(1.36, 1.38, 1.40)}
const AFTERNOON := {"pitch": -46.0, "yaw": -72.0, "sun": Color(1.0, 0.88, 0.68), "power": 1.45, "shade": 0.74, "ambient": Color(0.62, 0.66, 0.86), "ambient_power": 0.66,
	"top": Color(0.20, 0.32, 0.62), "middle": Color(0.52, 0.58, 0.76), "horizon": Color(0.98, 0.80, 0.62), "haze": Color(0.62, 0.62, 0.72),
	"lamps": 0.0, "windows": 0.30, "stars": 0.0, "day": 0.75, "air": Color(1.26, 1.22, 1.20)}
const AFTERGLOW := {"pitch": -42.0, "yaw": -140.0, "sun": Color(0.78, 0.66, 0.92), "power": 0.50, "shade": 0.55, "ambient": Color(0.40, 0.42, 0.78), "ambient_power": 0.56,
	"top": Color(0.055, 0.060, 0.19), "middle": Color(0.16, 0.14, 0.34), "horizon": Color(0.52, 0.30, 0.42), "haze": Color(0.20, 0.18, 0.36),
	"lamps": 1.25, "windows": 1.05, "stars": 0.85, "day": 0.0, "air": Color(0.60, 0.58, 0.80)}
const BEFORE_DAWN := {"pitch": -34.0, "yaw": 164.0, "sun": Color(0.70, 0.70, 0.95), "power": 0.30, "shade": 0.40, "ambient": Color(0.38, 0.44, 0.78), "ambient_power": 0.54,
	"top": Color(0.060, 0.085, 0.22), "middle": Color(0.20, 0.21, 0.40), "horizon": Color(0.55, 0.38, 0.42), "haze": Color(0.24, 0.24, 0.40),
	"lamps": 1.2, "windows": 0.40, "stars": 0.6, "day": 0.05, "air": Color(0.60, 0.62, 0.82)}
## Hour at which each light is reached. Dusk lasts a while.
const HOURS: Array[Array] = [[0.0, NIGHT], [4.0, NIGHT], [5.1, BEFORE_DAWN], [6.0, DAWN], [8.0, MORNING], [12.5, NOON], [16.8, AFTERNOON], [18.9, DUSK],
	[19.8, DUSK], [21.0, AFTERGLOW], [22.3, NIGHT], [24.0, NIGHT]]


static func look(weather: Weather) -> Dictionary:
	var out := _at(weather.hour)
	var clouds := clampf((weather.clouds - 0.12) / 0.88, 0.0, 1.0)
	var fog := weather.fog
	var grey := maxf(clouds, fog)
	out.power *= 1.0 - 0.80 * clouds
	out.power *= 1.0 - 0.55 * fog
	out.shade *= (1.0 - 0.75 * clouds) * (1.0 - 0.8 * fog)
	out.ambient_power *= 1.0 + 0.30 * grey - 0.18 * weather.thunder
	out.ambient = _dull(out.ambient, 0.55 * grey)
	out.sun = _dull(out.sun, 0.50 * grey)
	out.air = out.air * (1.0 - 0.28 * clouds)
	for name: String in ["top", "middle", "horizon", "haze"]:
		out[name] = _dull(out[name], 0.60 * grey) * (1.0 - 0.22 * clouds - 0.18 * weather.thunder)
	var cloud: Color = out.haze.lerp(out.middle, 0.4)
	for name: String in ["top", "middle", "horizon"]:
		out[name] = out[name].lerp(cloud, 0.75 * grey)
	out.haze = out.haze.lerp(Color(1, 1, 1) * maxf(out.haze.get_luminance() * 1.25, 0.17), 0.5 * maxf(fog, weather.snow * 0.8))
	out.stars *= 1.0 - minf(grey * 1.4, 1.0)
	# Under thick clouds the lamps come on early.
	var gloom: float = out.day * clampf(grey * 1.6 - 0.8, 0.0, 1.0)
	out.lamps = maxf(out.lamps, 0.65 * gloom)
	out.windows = maxf(out.windows, 0.60 * gloom)
	out.day *= 1.0 - 0.45 * grey
	out.patches = 0.42 * smoothstep(0.35, 0.9, float(out.day)) * smoothstep(0.0, 0.10, weather.clouds) * (1.0 - clouds) * (1.0 - fog)
	out.clouds = clouds
	out.thickness = clampf(fog + 0.32 * weather.rain + 0.42 * weather.snow, 0.0, 1.0)
	out.mist = clampf(fog * 1.1 - 0.08, 0.0, 1.0)
	out.wet = weather.wet if weather.cover == 0.0 else 0.0
	out.cover = weather.cover
	out.gale = clampf((weather.wind - 0.2) / 0.8, 0.0, 1.0)
	return out


static func _at(hour: float) -> Dictionary:
	var next := 1
	while next < HOURS.size() - 1 and hour >= HOURS[next][0]:
		next += 1
	var share: float = (hour - HOURS[next - 1][0]) / (HOURS[next][0] - HOURS[next - 1][0])
	var from: Dictionary = HOURS[next - 1][1]
	var to: Dictionary = HOURS[next][1]
	var out := {}
	for name: String in from:
		if name == "yaw":
			out.yaw = from.yaw + wrapf(to.yaw - from.yaw, -180.0, 180.0) * share
		else:
			out[name] = lerp(from[name], to[name], share)
	return out


static func _dull(colour: Color, amount: float) -> Color:
	var grey := colour.get_luminance()
	return colour.lerp(Color(grey, grey * 1.02, grey * 1.08), amount)
