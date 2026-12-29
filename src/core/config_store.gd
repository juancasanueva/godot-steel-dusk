class_name ConfigStore
extends RefCounted
## Writes the player's progress so that neither a crash nor a full disk can destroy it.


## The file with everything in it, to change and hand to write(). A damaged one is set aside and starts empty.
static func open(path: String) -> ConfigFile:
	var file := ConfigFile.new()
	if file.load(path) != OK and FileAccess.file_exists(path):
		push_warning("%s is damaged. A copy is kept as %s.damaged" % [path, path])
		DirAccess.copy_absolute(path, path + ".damaged")
		file.clear()
	return file


## Written beside the old file first, which stays when anything goes wrong.
static func write(file: ConfigFile, path: String) -> void:
	var draft := path + ".new"
	var result := file.save(draft)
	# save() also reports success on a full disk, where it leaves an empty file.
	if result == OK and FileAccess.get_file_as_string(draft) != file.encode_to_text():
		DirAccess.remove_absolute(draft)
		result = ERR_FILE_CANT_WRITE
	if result == OK:
		result = DirAccess.rename_absolute(draft, path)
	if result != OK:
		push_error("Cannot save %s: %s" % [path, error_string(result)])
