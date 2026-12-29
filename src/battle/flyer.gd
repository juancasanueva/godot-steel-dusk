class_name Flyer
extends RefCounted
## A jet or drone passing over the battle. It takes no orders but can be shot down.

var kind: String
var side: String
var view: VehicleView
var health: float
var alive := true
var goal: Vector3
var way := Vector3.ZERO
var along := 0.0
var time := 0.0
var angle := 0.0
var dropped := 0
var heard := false
var velocity := Vector3.ZERO


func aim_point() -> Vector3:
	return view.global_position


## Returns true when this hit brings it down.
func suffer(amount: float) -> bool:
	if not alive:
		return false
	health -= amount
	alive = health > 0.0
	return not alive


func to_save() -> Dictionary:
	return {"kind": kind, "side": side, "health": health, "at": view.position, "turn": view.rotation, "goal": goal, "way": way, "along": along,
		"time": time, "angle": angle, "dropped": dropped, "heard": heard}


func from_save(saved: Dictionary) -> void:
	view.position = saved.at
	view.rotation = saved.turn
	for key: String in ["goal", "way", "along", "time", "angle", "dropped", "heard"]:
		set(key, saved[key])
