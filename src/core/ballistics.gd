class_name Ballistics
extends RefCounted
## Pure combat arithmetic.

enum Facing { FRONT, SIDE, REAR }

const FRONT_ARC := 52.0
const REAR_ARC := 125.0
const BOUNCE_BELOW := 0.62
const OVERMATCH := 1.25
const RANGE_LOSS := 0.15
const RANK_DAMAGE: Array[float] = [0.0, 250.0, 700.0, 1500.0]


## Which plate a shot meets. `travel` is the direction the shell flies in.
static func facing(forward: Vector3, travel: Vector3) -> Facing:
	var a := Vector2(forward.x, forward.z)
	var b := Vector2(-travel.x, -travel.z)
	if a.is_zero_approx() or b.is_zero_approx():
		return Facing.SIDE
	var angle := absf(rad_to_deg(a.angle_to(b)))
	if angle <= FRONT_ARC:
		return Facing.FRONT
	return Facing.REAR if angle >= REAR_ARC else Facing.SIDE


static func plate(armour: Dictionary, side: Facing) -> float:
	return armour[["front", "side", "rear"][side]]


## Zero means the shell bounced.
static func damage(amount: float, penetration: float, armour: float) -> float:
	var ratio := penetration / maxf(armour, 1.0)
	if ratio < BOUNCE_BELOW:
		return 0.0
	if ratio < 1.0:
		return amount * remap(ratio, BOUNCE_BELOW, 1.0, 0.3, 1.0)
	return amount * minf(1.0 + (ratio - 1.0) * 0.25, OVERMATCH)


static func penetration_at(penetration: float, distance: float, reach: float) -> float:
	return penetration * (1.0 - RANGE_LOSS * clampf(distance / reach, 0.0, 1.0))


static func splash(amount: float, distance: float, radius: float) -> float:
	if distance >= radius:
		return 0.0
	return amount * (1.0 - pow(distance / radius, 1.5))


static func rank_for(damage_dealt: float) -> int:
	var rank := 0
	for i in RANK_DAMAGE.size():
		if damage_dealt >= RANK_DAMAGE[i]:
			rank = i
	return rank
