class_name Ledger
extends RefCounted
## What one side has paid for in a battle, and what became of it. The keys are the ids of vehicles, defences and strikes.
## Damage counts at the price of what it hits: half the health of a tank for 280 is worth 140.

const NOTHING := {"used": 0, "paid": 0.0, "lost": 0, "dealt": 0.0}

var _entries := {}


func buy(id: String, paid: float) -> void:
	_entry(id).used += 1
	_entry(id).paid += paid


func lose(id: String) -> void:
	_entry(id).lost += 1


## `worth` is damage to the enemy or, for sandbags, damage kept off.
func deal(id: String, worth: float) -> void:
	_entry(id).dealt += worth


func of(id: String) -> Dictionary:
	return _entries.get(id, NOTHING)


## Sum of "used", "paid", "lost" or "dealt".
func total(key: String) -> Variant:
	return _entries.values().reduce(func(sum: Variant, entry: Dictionary) -> Variant: return sum + entry[key], NOTHING[key])


func to_save() -> Dictionary:
	return _entries.duplicate(true)


func from_save(saved: Dictionary) -> void:
	_entries = saved.duplicate(true)


func _entry(id: String) -> Dictionary:
	if not _entries.has(id):
		_entries[id] = NOTHING.duplicate()
	return _entries[id]
