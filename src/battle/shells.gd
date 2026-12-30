class_name Shells
extends Node3D
## Every projectile in flight. Direct shots collide with vehicles, buildings and ground on the way.

const POOL := 90

var battle: Battle

var _flying: Array[Dictionary] = []
var _pool: Array[MeshInstance3D] = []


func _ready() -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.16
	mesh.height = 1.0
	mesh.radial_segments = 6
	mesh.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(3.2, 1.9, 0.8)
	for i in POOL:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		_pool.append(node)


func launch(shooter: Unit, weapon: Dictionary, from: Vector3, to: Vector3, target: Object, decoyed := false) -> void:
	var node: MeshInstance3D = _pool.pop_back() if not _pool.is_empty() else null
	var arc: bool = weapon.kind == "howitzer"
	var distance := from.distance_to(to)
	var direction := (to - from).normalized()
	if weapon.kind == "sam":
		direction = direction.lerp(Vector3.UP, 0.55).normalized()
	_flying.append({"decoyed": decoyed, "shooter": shooter, "faction": shooter.faction if shooter else weapon.get("faction", ""), "weapon": weapon, "from": from, "to": to, "at": from,
		"direction": direction, "target": target, "node": node, "age": 0.0, "travelled": 0.0,
		"time": maxf(distance / weapon.velocity, 0.6), "arc": arc, "height": weapon.get("arch", distance * 0.3), "trail": 0.0,
		"ignore": _overlapping(from)})


## A muzzle that pokes over a wall must not hit that wall.
func _overlapping(from: Vector3) -> Dictionary:
	var id := battle.data.building_at(from)
	return {id: true} if id > 0 else {}


func tick(delta: float) -> void:
	for i in range(_flying.size() - 1, -1, -1):
		var shell := _flying[i]
		shell.age += delta
		if _fly_arc(shell, delta) if shell.arc else _fly_straight(shell, delta):
			if shell.node:
				shell.node.visible = false
				_pool.append(shell.node)
			_flying.remove_at(i)


## Only what falls from above. Direct shots hit or miss within a moment.
func to_save(numbers: Dictionary) -> Array:
	var out := []
	for shell in _flying:
		if shell.arc:
			out.append({"from": shell.from, "to": shell.to, "age": shell.age, "weapon": shell.weapon.duplicate(), "faction": shell.faction,
				"shooter": numbers.get(shell.shooter, -1) if is_instance_valid(shell.shooter) else -1})
	return out


func from_save(saved: Array, units: Array[Unit]) -> void:
	for entry: Dictionary in saved:
		launch(units[entry.shooter] if entry.shooter >= 0 else null, entry.weapon.duplicate(), entry.from, entry.to, null)
		_flying.back().faction = entry.faction
		_flying.back().age = entry.age


func _fly_arc(shell: Dictionary, delta: float) -> bool:
	var t: float = minf(shell.age / shell.time, 1.0)
	var at: Vector3 = shell.from.lerp(shell.to, t) + Vector3.UP * shell.height * 4.0 * t * (1.0 - t)
	_show(shell, at, 3.0)
	if t >= 1.0:
		battle.burst(shell.to, shell.weapon, shell.shooter, shell.faction)
		return true
	return false


func _fly_straight(shell: Dictionary, delta: float) -> bool:
	var sam: bool = shell.weapon.kind == "sam"
	var missile: bool = sam or shell.weapon.kind == "missile"
	var direction: Vector3 = shell.direction
	if missile and is_instance_valid(shell.target) and shell.target.alive:
		var wanted: Vector3 = (shell.target.aim_point() - shell.at).normalized()
		direction = direction.slerp(wanted, clampf(delta * (7.5 if sam else 3.5), 0.0, 1.0)).normalized()
		shell.direction = direction
		var gap: float = shell.at.distance_to(shell.target.aim_point())
		if sam and shell.decoyed and gap < 60.0:
			battle.fx.flares(shell.target.aim_point())
			shell.target = null
		elif sam and gap < 8.0 + shell.weapon.velocity * delta:
			battle.intercept(shell.target, shell.weapon, shell.shooter, shell.at, direction)
			return true
	var stretch: float = shell.weapon.velocity * delta * (minf(shell.age * 2.5 + 0.3, 1.0) if missile else 1.0)
	var steps := int(ceilf(stretch / 2.6))
	for s in steps:
		var next: Vector3 = shell.at + direction * stretch / steps
		if not sam and _collide(shell, next):
			return true
		shell.at = next
	shell.travelled += stretch
	if missile:
		shell.trail -= delta
		if shell.trail <= 0.0:
			shell.trail = 0.028
			battle.fx.smoke(shell.at, 0.55, Color(0.78, 0.72, 0.80), 0.3)
	_show(shell, shell.at, 2.0 if shell.weapon.kind == "autocannon" else (2.6 if missile else 6.0))
	if shell.travelled <= shell.weapon.range * 1.5:
		return false
	if sam:
		battle.fx.explosion(shell.at, 0.6, false)
	return true


func _collide(shell: Dictionary, at: Vector3) -> bool:
	for unit in battle.units:
		if not unit.alive or unit.faction == shell.faction or (unit.inert and unit != shell.target):
			continue
		var to := unit.aim_point() - at
		var reach: float = maxf(unit.def.length, unit.def.width) * 0.36 * UnitCatalog.SCALE
		if absf(to.y) < 3.4 and to.x * to.x + to.z * to.z < reach * reach:
			battle.strike(unit, shell.weapon, shell.shooter, shell.faction, shell.direction, at, shell.travelled)
			return true
	var data := battle.data
	if at.y <= data.height(at.x, at.z) + 0.1:
		battle.miss(at, shell.weapon)
		return true
	var id := data.building_at(at)
	if id > 0 and not shell.ignore.has(id) and not battle.world.damage.collapsed.has(id) \
			and at.y < data.building_value(id, MapData.Building.GROUND) + data.building_value(id, MapData.Building.TOP):
		battle.hit_building(id, at, shell.weapon)
		return true
	return false


func _show(shell: Dictionary, at: Vector3, length: float) -> void:
	var node: MeshInstance3D = shell.node
	if node == null:
		return
	var way: Vector3 = at - shell.at if shell.arc else shell.direction
	shell.at = at
	if way.length_squared() < 0.0001:
		return
	way = way.normalized()
	var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
	var thick := 1.7 if length > 2.0 else 0.8
	node.global_transform = Transform3D(Basis(side * thick, way * length, side.cross(way) * thick), at)
	node.visible = true
