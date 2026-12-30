class_name Fx
extends Node3D
## All battle effects. Each kind of particle is one global emitter, so a busy battle stays at a handful of draw calls.

const MARK_LIMIT := 1400
const HEAVY := 1.5  ## Explosions from this power on throw up earth and leave a crater that smokes. A howitzer shell has 1.8.
const FIERCE := 2.2  ## From here on they scatter burning fragments as well.
const TOWERING := 3.4  ## And from here on a column of fire and smoke rises, and dust rolls over the ground as far as they reach.
const FIREBALL := 0.6  ## Seconds that it goes on burning while it rises.
const SMOULDERS := 24  ## Places that smoke at the same time.
const EARTH := Color(0.40, 0.29, 0.25)
const EARTH_PULL := 19.0
const PUFF := preload("res://assets/shaders/puff.gdshader")
const SPARK := preload("res://assets/shaders/spark.gdshader")
const BURST := preload("res://assets/shaders/burst.gdshader")
const MARK := preload("res://assets/shaders/ground_mark.gdshader")

var data: MapData
var shake := Callable()  ## Receives (position, strength).
var ground := func(dust: Color) -> Color: return dust  ## Turns the colour of dry dust into that of the ground in this weather.

var _smoke: GPUParticles3D
var _dust: GPUParticles3D
var _fire: GPUParticles3D
var _sparks: GPUParticles3D
var _debris: GPUParticles3D
var _earth: GPUParticles3D
var _haze: GPUParticles3D
var _smoulders: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _fireballs: Array[Dictionary] = []
var _marks: MultiMesh
var _mark_next := 0
var _lights: Array[OmniLight3D] = []
var _rings: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_smoke = _emitter(900, 4.2, _puff_material(false), Vector3(1.2, 1.1, 0), 0.7, Vector3(0.45, 1.0, 1.25))
	_dust = _emitter(700, 1.5, _puff_material(false), Vector3(0.6, 0.5, 0), 1.6, Vector3(0.5, 1.0, 1.15))
	_fire = _emitter(500, 0.95, _puff_material(true), Vector3(0, 3.0, 0), 2.6, Vector3(0.55, 1.0, 1.1))
	_earth = _emitter(1100, 2.3, _puff_material(false), Vector3(0, -EARTH_PULL, 0), 0.12, Vector3(0.75, 1.0, 0.6))
	_haze = _emitter(900, 6.5, _puff_material(false), Vector3(1.0, 0.5, 0), 0.3, Vector3(0.5, 1.0, 1.35))
	var spark := ShaderMaterial.new()
	spark.shader = SPARK
	_sparks = _emitter(600, 0.75, spark, Vector3(0, -22, 0), 0.4, Vector3(1.0, 0.8, 0.2), true)
	var chunk := StandardMaterial3D.new()
	chunk.vertex_color_use_as_albedo = true
	chunk.roughness = 1.0
	_debris = _emitter(400, 1.7, chunk, Vector3(0, -20, 0), 0.1, Vector3(1.0, 1.0, 0.0))
	var cube := BoxMesh.new()
	cube.size = Vector3(1, 0.6, 0.8)
	_debris.draw_pass_1 = cube
	_make_marks()
	for i in 5:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.3)
		light.omni_range = 42.0
		light.omni_attenuation = 1.4
		light.light_energy = 0.0
		light.visible = false
		add_child(light)
		_lights.append(light)
	for i in 10:
		var ring := make_ring(3, 1.0, Color(1.0, 0.86, 0.66))
		ring.visible = false
		add_child(ring)
		_rings.append(ring)


func _puff_material(fire: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PUFF
	material.set_shader_parameter("fire", fire)
	return material


func _emitter(amount: int, life: float, material: Material, gravity: Vector3, damping: float, sizes: Vector3, streak := false) -> GPUParticles3D:
	var process := ShaderMaterial.new()
	process.shader = BURST
	process.set_shader_parameter("gravity", gravity)
	process.set_shader_parameter("damping", damping)
	process.set_shader_parameter("sizes", sizes)
	process.set_shader_parameter("streak", streak)
	var node := GPUParticles3D.new()
	node.amount = amount
	node.lifetime = life
	node.process_material = process
	node.emitting = false
	node.fixed_fps = 0
	node.local_coords = false
	node.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 500, 1800))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2) if not streak else Vector2(0.5, 3.2)
	node.draw_pass_1 = quad
	node.material_override = material
	add_child(node)
	return node


func _emit(node: GPUParticles3D, at: Vector3, size: float, velocity: Vector3, colour: Color) -> void:
	node.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size), at), velocity, colour, Color.WHITE,
		GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR)


func _scatter(spread: float) -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * spread


func smoke(at: Vector3, size: float, colour := Color(0.30, 0.26, 0.34), rise := 3.0) -> void:
	_emit(_smoke, at + _scatter(size * 0.3), size * _rng.randf_range(0.8, 1.2), Vector3(_rng.randf_range(-0.6, 1.2), rise, _rng.randf_range(-0.6, 0.6)), colour)


func dust(at: Vector3, size: float, velocity: Vector3, colour: Color) -> void:
	_emit(_dust, at + _scatter(size * 0.4), size * _rng.randf_range(0.7, 1.3), velocity + _scatter(0.8), colour)


func flame(at: Vector3, size: float) -> void:
	_emit(_fire, at + _scatter(size * 0.35), size * _rng.randf_range(0.7, 1.2), Vector3(0, 2.4, 0) + _scatter(0.8), Color.WHITE)


## Fire and smoke behind a rocket that flew from one place to another since the last frame.
func exhaust(from: Vector3, to: Vector3, size: float) -> void:
	var steps := clampi(int(from.distance_to(to) / (size * 1.6)), 1, 6)
	for i in steps:
		var at := from.lerp(to, float(i) / steps)
		_emit(_smoke, at, size * _rng.randf_range(0.8, 1.2), _scatter(0.6), Color(0.66, 0.59, 0.66))
	for i in 2:
		_emit(_fire, from.lerp(to, i * 0.5), size * _rng.randf_range(0.5, 0.8), (from - to).normalized() * 6.0, Color.WHITE)


func muzzle(at: Vector3, direction: Vector3, power: float) -> void:
	for i in int(5 + power * 4):
		var push := direction * _rng.randf_range(6, 26) * power + _scatter(2.4 * power)
		_emit(_fire, at + direction * i * 0.35 * power, power * _rng.randf_range(0.55, 1.1), push, Color.WHITE)
	for i in int(3 + power * 4):
		_emit(_smoke, at + direction * power, power * _rng.randf_range(0.7, 1.3), direction * _rng.randf_range(3, 11) + _scatter(1.6), Color(0.62, 0.55, 0.64))
	if power > 0.7:
		flash(at, 2.2 * power, 0.10)
		var ground := data.on_ground(at)
		for i in 8:
			var a := TAU * i / 8.0
			dust(ground + Vector3(cos(a), 0.2, sin(a)) * 2.0, 0.9 * power, Vector3(cos(a), 0.15, sin(a)) * 9.0, Color(0.60, 0.50, 0.50))


func sparks(at: Vector3, count: int, speed: float, colour := Color(1.0, 0.72, 0.36)) -> void:
	for i in count:
		var v := (_scatter(1.0).normalized() + Vector3.UP * 0.55) * speed * _rng.randf_range(0.4, 1.0)
		_emit(_sparks, at, _rng.randf_range(0.25, 0.5), v, colour)


func debris(at: Vector3, count: int, speed: float, colour: Color, size := 0.4) -> void:
	for i in count:
		var v := (_scatter(1.0).normalized() + Vector3.UP * 0.9) * speed * _rng.randf_range(0.4, 1.0)
		_emit(_debris, at + _scatter(0.8), size * _rng.randf_range(0.5, 1.5), v, colour * _rng.randf_range(0.8, 1.1))


func explosion(at: Vector3, power: float, dirt := true) -> void:
	for i in int(10 * power) + 6:
		_emit(_fire, at + _scatter(0.8 * power), power * _rng.randf_range(1.0, 2.1), (_scatter(1.0).normalized() + Vector3.UP * 0.5) * 8.0 * power * _rng.randf_range(0.3, 1.0), Color.WHITE)
	for i in int(7 * power) + 3 if power < TOWERING else 0:
		smoke(at + Vector3.UP * power, power * 1.7, Color(0.27, 0.23, 0.31), _rng.randf_range(2.0, 6.0))
	sparks(at, int(10 * power), 17.0 * sqrt(power))
	if dirt:
		debris(at, int(8 * power), 13.0 * sqrt(power), EARTH * 0.85)
		var tone: Color = ground.call(Color(0.56, 0.47, 0.48))
		for i in 12:
			var a := TAU * i / 12.0
			dust(at + Vector3(cos(a), 0.2, sin(a)) * power, 1.3 * power, Vector3(cos(a), 0.12, sin(a)) * 13.0 * power, tone)
		scorch(at, 3.4 * power)
	flash(at + Vector3.UP * 2.0, 4.0 * power, 0.3)
	if dirt:
		shockwave(at, 11.0 * power)
		if power >= HEAVY:
			_throw_earth(at, power)
			smoulder(at, power, 5.0 + power * 3.5)
		if power >= FIERCE:
			_scatter_embers(at, power)
		if power >= TOWERING:
			_tower(at, power)
	if shake.is_valid():
		shake.call(at, power)


## Spikes of earth that rise, spread and fall back, and what they leave on the ground around the crater.
func _throw_earth(at: Vector3, power: float) -> void:
	var fresh: Color = ground.call(EARTH)
	var count := int(4 + power * 2)
	var first := _rng.randf() * TAU
	for i in count:
		var turn := first + TAU * (i + _rng.randf_range(-0.3, 0.3)) / count
		var lean := deg_to_rad(_rng.randf_range(4.0, 30.0))
		var way := Vector3(sin(lean) * cos(turn), cos(lean), sin(lean) * sin(turn))
		var pace := sqrt(2.0 * EARTH_PULL * power * _rng.randf_range(5.0, 11.0))
		for n in 10:
			var share := (n + 1) / 10.0
			var tone := (fresh if _rng.randf() < 0.45 else EARTH) * _rng.randf_range(0.72, 1.12)
			_emit(_earth, at + way * power * share * 1.6, power * lerpf(1.3, 0.42, share) * _rng.randf_range(0.8, 1.15),
				way * pace * lerpf(0.3, 1.0, share) + _scatter(0.35 * power), Color(tone, 1.0))
		var reach := power * _rng.randf_range(2.6, 4.6)
		_mark(at + Vector3(cos(turn), 0, sin(turn)) * reach, -turn - PI / 2, Vector2(power * 0.9, reach * 1.1), Color(0.10, 0.07, 0.09, 0.5))


## Fuel goes up in a ball of fire, and black smoke rises from it for a long time.
func blaze(at: Vector3, power: float) -> void:
	_tower(at, power)
	smoulder(at, power, 60.0, Color(0.13, 0.11, 0.15))
	for i in 5:
		var a := TAU * (i + _rng.randf()) / 5.0
		smoulder(at + Vector3(cos(a), 0, sin(a)) * power * _rng.randf_range(1.0, 2.2), power * 0.4, _rng.randf_range(12.0, 30.0))


## A fireball that rises and turns into a mushroom of smoke.
func _tower(at: Vector3, power: float) -> void:
	_fireballs.append({"at": at, "power": power, "age": 0.0, "wait": 0.0})
	for i in 30:
		var share := i / 30.0
		var out := _scatter(1.0) * Vector3(1, 0.2, 1)
		_emit(_fire, at + Vector3.UP * share * power * 3.0 + out * power, power * _rng.randf_range(1.6, 2.6), out * power * 3.0 + Vector3.UP * share * power * 11.0, Color.WHITE)
	var tone: Color = ground.call(Color(0.60, 0.51, 0.51))
	for i in 44:
		var a := TAU * i / 44.0
		var way := Vector3(cos(a), 0.05, sin(a))
		_emit(_dust, at + way * power * 1.5, power * _rng.randf_range(0.8, 1.3), way * power * _rng.randf_range(11.0, 17.0), tone * _rng.randf_range(0.9, 1.08))


## One moment of a rising fireball. `share` runs from 0 to 1, and the smoke takes over in the second half.
func _boil(at: Vector3, power: float, share: float) -> void:
	var core := at + Vector3.UP * power * (1.2 + share * 5.0)
	_emit(_fire, core + _scatter(power * 1.1), power * _rng.randf_range(1.2, 2.0) * (1.15 - share * 0.5), Vector3.UP * power * 4.0 + _scatter(power * 1.5), Color.WHITE)
	if share < 0.35:
		return
	var a := _rng.randf() * TAU
	var cap := smoothstep(0.5, 0.75, share)
	var out := Vector3(cos(a), 0, sin(a)) * power * lerpf(0.5, 3.0, cap) * _rng.randf_range(0.4, 1.0)
	for low: float in [0.35, 1.0]:
		_emit(_smoke, at.lerp(core, low) + out * 0.5, power * lerpf(1.2, 2.1, cap * low) * _rng.randf_range(0.85, 1.15),
			out * 0.8 * low + Vector3.UP * power * lerpf(1.2, 3.6, low), Color(0.25, 0.21, 0.28).lerp(Color(0.38, 0.32, 0.38), _rng.randf()))


## Lets a place smoke for some seconds, less and less.
func smoulder(at: Vector3, power: float, seconds: float, tone := Color(0.24, 0.20, 0.27)) -> void:
	if _smoulders.size() >= SMOULDERS:
		_smoulders.pop_front()
	_smoulders.append({"at": at, "power": power, "time": seconds, "left": seconds, "wait": 0.5, "tone": tone})


## Burning pieces that fly in an arc and trail smoke.
func _scatter_embers(at: Vector3, power: float) -> void:
	for i in int(power * 2.5):
		var a := _rng.randf() * TAU
		_embers.append({"at": at + Vector3.UP * power, "wait": 0.0,
			"velocity": Vector3(cos(a), _rng.randf_range(1.0, 2.2), sin(a)) * _rng.randf_range(6.0, 10.0) * sqrt(power)})


func _process(delta: float) -> void:
	for place in _smoulders:
		place.left -= delta
		place.wait -= delta
		if place.wait <= 0.0:
			var heat: float = maxf(place.left / place.time, 0.0)
			place.wait = lerpf(0.5, 0.26, heat)
			_emit(_haze, place.at + _scatter(place.power * 0.35) + Vector3.UP * 0.6, place.power * lerpf(0.55, 1.2, heat) * _rng.randf_range(0.8, 1.2),
				Vector3(_rng.randf_range(-0.4, 0.4), 3.4 + place.power * 0.5, _rng.randf_range(-0.4, 0.4)), place.tone.lerp(Color(0.50, 0.45, 0.54), 1.0 - heat))
			if heat > 0.6 and place.power >= FIERCE:
				flame(place.at + Vector3.UP * 0.5, place.power * 0.3)
	_smoulders = _smoulders.filter(func(place: Dictionary) -> bool: return place.left > 0.0)
	for piece in _embers:
		piece.velocity.y -= 20.0 * delta
		piece.at += piece.velocity * delta
		piece.wait -= delta
		if piece.wait <= 0.0:
			piece.wait = 0.045
			flame(piece.at, 0.5)
			_emit(_smoke, piece.at, 0.55, Vector3.UP, Color(0.30, 0.26, 0.33))
	for ball in _fireballs:
		ball.wait += delta
		while ball.wait > 0.016:
			ball.wait -= 0.016
			ball.age += 0.016
			_boil(ball.at, ball.power, ball.age / FIREBALL)
	_fireballs = _fireballs.filter(func(ball: Dictionary) -> bool: return ball.age < FIREBALL)
	_embers = _embers.filter(func(piece: Dictionary) -> bool: return piece.at.y > data.height(piece.at.x, piece.at.z))


## Smoke and dust drift with the wind. `gale` runs from 0 to 1.
func blow(gale: float) -> void:
	(_smoke.process_material as ShaderMaterial).set_shader_parameter("gravity", Vector3(1.2 + gale * 4.0, 1.1, gale * 1.5))
	(_dust.process_material as ShaderMaterial).set_shader_parameter("gravity", Vector3(0.6 + gale * 6.0, 0.5, gale * 2.3))
	(_haze.process_material as ShaderMaterial).set_shader_parameter("gravity", Vector3(1.0 + gale * 3.5, 0.5, gale * 1.3))


## Burning decoys falling away from an aircraft.
func flares(at: Vector3) -> void:
	for i in 14:
		var a := TAU * i / 14.0
		_emit(_sparks, at, 0.75, Vector3(cos(a) * 16.0, _rng.randf_range(-6, 5), sin(a) * 16.0), Color(1.0, 0.9, 0.62))
	for i in 5:
		smoke(at + _scatter(4.0), 0.8, Color(0.82, 0.78, 0.84), -1.0)


func collapse(at: Vector3, radius: float, height: float) -> void:
	var count := clampi(int(radius * 3.0), 16, 70)
	for i in count:
		var a := _rng.randf() * TAU
		var d := radius * sqrt(_rng.randf()) * 1.1
		var p := at + Vector3(cos(a) * d, _rng.randf() * height * 0.5, sin(a) * d)
		_emit(_dust, p, _rng.randf_range(2.4, 5.0), Vector3(cos(a) * 8.0, _rng.randf_range(0, 3), sin(a) * 8.0), Color(0.66, 0.56, 0.58))
		if i % 2 == 0:
			_emit(_smoke, p, _rng.randf_range(2.5, 4.5), Vector3(cos(a) * 3.0, _rng.randf_range(2, 5), sin(a) * 3.0), Color(0.58, 0.50, 0.54))
	debris(at + Vector3.UP * height * 0.6, 26, 15.0, Color(0.52, 0.42, 0.40), 0.9)
	smoulder(at, clampf(radius * 0.16, 1.4, 3.0), 18.0, Color(0.44, 0.37, 0.42))
	if shake.is_valid():
		shake.call(at, 1.0 + radius * 0.05)


func flash(at: Vector3, energy: float, time: float) -> void:
	for light in _lights:
		if light.visible:
			continue
		light.position = at
		light.visible = true
		light.light_energy = energy
		var tween := create_tween()
		tween.tween_property(light, "light_energy", 0.0, time)
		tween.tween_property(light, "visible", false, 0.0)
		return


func shockwave(at: Vector3, radius: float) -> void:
	for ring in _rings:
		if ring.visible:
			continue
		ring.visible = true
		var up := data.normal(at.x, at.z)
		ring.basis = Basis(up.cross(Vector3.BACK).normalized(), up, Vector3.BACK)
		ring.basis.z = ring.basis.x.cross(up)
		ring.position = at + up * 0.6
		ring.scale = Vector3.ONE * radius * 0.2
		ring.set_instance_shader_parameter("progress", 0.0)
		var tween := create_tween().set_parallel()
		tween.tween_property(ring, "scale", Vector3.ONE * radius, 0.38).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
		tween.tween_method(func(v: float) -> void: ring.set_instance_shader_parameter("progress", v), 0.0, 1.0, 0.38)
		tween.chain().tween_property(ring, "visible", false, 0.0)
		return


## A flat square marker. Styles are listed in ground_mark.gdshader.
static func make_ring(style: int, radius: float, colour: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	node.mesh = plane
	node.material_override = ground_mark()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3(radius, 1, radius)
	node.set_instance_shader_parameter("style", float(style))
	node.set_instance_shader_parameter("colour", colour)
	return node


static func ground_mark() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = MARK
	material.render_priority = 1
	return material


func _make_marks() -> void:
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_colors = true
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_marks.mesh = quad
	_marks.instance_count = MARK_LIMIT
	for i in MARK_LIMIT:
		_marks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _soft_square()
	material.render_priority = -1
	var node := MultiMeshInstance3D.new()
	node.multimesh = _marks
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-900, -100, -900), Vector3(1800, 500, 1800))
	add_child(node)


func _soft_square() -> Texture2D:
	var image := Image.create(32, 32, true, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var p := Vector2(x - 15.5, y - 15.5) / 16.0
			image.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.45, p.length())))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _mark(at: Vector3, heading: float, size: Vector2, colour: Color) -> void:
	var up := data.normal(at.x, at.z)
	var forward := Vector3(-sin(heading), 0, -cos(heading))
	var right := forward.cross(up).normalized()
	forward = up.cross(right).normalized()
	var basis_ := Basis(right * size.x, up, -forward * size.y)
	_marks.set_instance_transform(_mark_next, Transform3D(basis_, data.on_ground(at) + up * 0.36))
	_marks.set_instance_color(_mark_next, colour)
	_mark_next = (_mark_next + 1) % MARK_LIMIT


func scorch(at: Vector3, radius: float) -> void:
	_mark(at, _rng.randf() * TAU, Vector2(radius, radius) * 2.0, Color(0.05, 0.035, 0.06, 0.78))


func track(at: Vector3, heading: float, width: float, length: float, strength: float) -> void:
	_mark(at, heading, Vector2(width, length), Color(0.13, 0.09, 0.13, strength))
