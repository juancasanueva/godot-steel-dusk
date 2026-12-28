class_name TestCase
extends RefCounted

var failures := PackedStringArray()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func equal(actual: Variant, expected: Variant, what := "value") -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, expected, actual])


func near(actual: float, expected: float, tolerance := 0.001, what := "value") -> void:
	check(absf(actual - expected) <= tolerance, "%s: expected about %s, got %s" % [what, expected, actual])
