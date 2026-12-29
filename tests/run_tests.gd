extends SceneTree
## Minimal test runner: godot --headless --path . -s tests/run_tests.gd [-- filter]
## Every tests/test_*.gd script extends TestCase; each method starting with "test_" runs on a fresh instance.


func _initialize() -> void:
	Words.apply("en")
	var only := "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	var passed := 0
	var failures := PackedStringArray()
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			failures.append("%s does not compile" % file)
			continue
		for method in script.get_script_method_list():
			var name: String = method.name
			if not name.begins_with("test_") or (only != "" and not (file + name).contains(only)):
				continue
			var case: TestCase = script.new()
			case.call(name)
			if case.failures.is_empty():
				passed += 1
			else:
				failures.append("%s %s\n    %s" % [file, name, "\n    ".join(case.failures)])
	print("%d passed, %d failed" % [passed, failures.size()])
	for failure in failures:
		printerr("FAIL ", failure)
	quit(0 if failures.is_empty() else 1)
