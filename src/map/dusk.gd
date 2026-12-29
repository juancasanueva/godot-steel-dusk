class_name Dusk
extends Node3D
## Sky, haze, sun and bloom. Starts as the clear evening that gives the game its look and follows the weather of a battle.

const SKY_REST := 0.4  ## Seconds between two redraws of the sky.
const FLASH := Color(0.72, 0.78, 1.0)

var sun: DirectionalLight3D
var environment: Environment
var look: Dictionary
var flash := 0.0  ## Lightning, 0 to 1. Fades by itself.

var _sky: ShaderMaterial
var _sky_wait := 0.0
var _flashed := false
var _drift := Vector2.ZERO


func _ready() -> void:
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://assets/shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 1.5
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.0
	environment.fog_sky_affect = 0.0
	environment.fog_depth_curve = 1.1
	environment.fog_density = 0.94
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 0.82
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 520.0
	sun.directional_shadow_split_1 = 0.32
	sun.directional_shadow_fade_start = 0.75
	add_child(sun)
	settle()


## Back to the clear evening, for the campaign map.
func settle() -> void:
	flash = 0.0
	_sky_wait = 0.0
	follow(Weather.still(), 0.0, 190.0)


## Lights the world for this weather. `distance` is how far the camera is from the ground it looks at.
func follow(weather: Weather, delta: float, distance: float) -> void:
	look = Daylight.look(weather)
	flash = maxf(flash - delta * 2.6, 0.0)
	_drift += Vector2(0.0042, 0.0016) * (0.35 + weather.wind * 2.2) * delta
	sun.rotation_degrees = Vector3(look.pitch, look.yaw, 0)
	sun.light_color = look.sun.lerp(FLASH, flash)
	sun.light_energy = look.power + flash * 1.5
	sun.shadow_opacity = maxf(look.shade, flash * 0.8)
	environment.ambient_light_color = look.ambient.lerp(FLASH, flash * 0.6)
	environment.ambient_light_energy = look.ambient_power * (1.0 + flash * 0.8)
	environment.fog_light_color = look.haze.lerp(FLASH, flash * 0.35)
	# Haze thickens behind the point the camera looks at, or the ground would vanish when zooming out.
	environment.fog_depth_begin = lerpf(260.0, distance * 0.75, look.thickness)
	environment.fog_depth_end = lerpf(2300.0, distance * 1.3 + 380.0, look.thickness)
	_publish(weather)
	_sky_wait -= delta
	if _sky_wait <= 0.0 or flash > 0.0 or _flashed:
		_sky_wait = SKY_REST
		_flashed = flash > 0.0
		_paint_sky()


func _publish(weather: Weather) -> void:
	for pair: Array in [["lamp_power", look.lamps], ["daylight", look.day], ["window_light", look.windows], ["wet_ground", look.wet], ["snow_cover", look.cover],
			["rainfall", weather.rain], ["gale", look.gale], ["mist", look.mist], ["cloud_patches", look.patches], ["cloud_drift", _drift],
			["sky_light", look.middle], ["haze_light", look.haze], ["air_light", look.air.lerp(Color(1.2, 1.25, 1.4), flash)]]:
		RenderingServer.global_shader_parameter_set(pair[0], pair[1])


func _paint_sky() -> void:
	for name: String in ["top", "middle", "horizon", "haze", "stars", "clouds"]:
		_sky.set_shader_parameter(name, look[name])
	var from := sun.basis.z
	_sky.set_shader_parameter("glow", Vector2(from.x, from.z))
	_sky.set_shader_parameter("flash", flash)
	_sky.set_shader_parameter("drift", _drift)
