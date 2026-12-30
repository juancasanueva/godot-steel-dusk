class_name CapturePoint
extends RefCounted
## One strategic point. Enemy ownership has to be undone before it can be taken.

const RATE := 0.085
const MAX_CREW := 3
const RADIUS := 34.0

var id := ""
var title := ""
var position := Vector3.ZERO
var owner := ""
var taking := ""  ## Side the current progress belongs to.
var progress := 0.0
var contested := false


func belongs_to(side: String) -> bool:
	return owner == side and progress >= 1.0


## `present` counts living units per faction. Returns "neutral" or a faction when ownership changes, else "".
func advance(present: Dictionary, delta: float) -> String:
	contested = present.get("nato", 0) > 0 and present.get("russia", 0) > 0
	if contested:
		return ""
	var side := "nato" if present.get("nato", 0) > 0 else ("russia" if present.get("russia", 0) > 0 else "")
	if side == "":
		progress = move_toward(progress, 1.0 if owner != "" else 0.0, RATE * 0.5 * delta)
		return ""
	var pace: float = RATE * (0.55 + 0.45 * mini(present[side], MAX_CREW)) * delta
	if owner == side:
		taking = side
		progress = minf(progress + pace, 1.0)
		return ""
	if owner != "":
		progress -= pace * 1.4
		if progress > 0.0:
			return ""
		progress = 0.0
		owner = ""
		taking = side
		return "neutral"
	if taking != side and progress > 0.0:
		progress = maxf(progress - pace * 1.4, 0.0)
		return ""
	taking = side
	progress += pace
	if progress < 1.0:
		return ""
	progress = 1.0
	owner = side
	return side


func to_save() -> Dictionary:
	return {"owner": owner, "taking": taking, "progress": progress}


func from_save(saved: Dictionary) -> void:
	owner = saved.owner
	taking = saved.taking
	progress = saved.progress
