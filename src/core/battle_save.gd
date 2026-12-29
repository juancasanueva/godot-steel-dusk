class_name BattleSave
extends RefCounted
## The file of one unfinished battle. It is only read back when it is complete and fits this version of the game.

const PATH := "user://battle.sav"
const VERSION := 1  ## Raise it when what a battle stores changes. Older files are ignored then.
const DIGEST := 32


## `state` holds plain values and names its map. Returns false when it could not be written; an older file stays then.
static func keep(state: Dictionary, path := PATH, build := "") -> bool:
	var body := var_to_bytes({"version": VERSION, "build": build if build else _build_of(state.map), "state": state})
	# Written beside the old file first, so that a crash or a full disk cannot destroy it.
	var draft := path + ".new"
	var file := FileAccess.open(draft, FileAccess.WRITE)
	var done := file != null and file.store_buffer(_digest(body)) and file.store_buffer(body)
	if file:
		file.close()
	if not done or DirAccess.rename_absolute(draft, path) != OK:
		push_warning("The battle could not be stored")
		return false
	return true


## The stored battle, or an empty dictionary when there is none that can be resumed.
static func waiting(path := PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var bytes := FileAccess.get_file_as_bytes(path)
	var body := bytes.slice(DIGEST)
	if body.is_empty() or bytes.slice(0, DIGEST) != _digest(body):
		return {}
	var content: Dictionary = bytes_to_var(body)
	if content.version != VERSION or content.build == "" or content.build != _build_of(content.state.map):
		return {}
	return content.state


static func erase(path := PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Changes whenever the map is built anew, because buildings may have other numbers then.
static func _build_of(map: String) -> String:
	var path := MapFile.FOLDER + map + ".map"
	return FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""


static func _digest(body: PackedByteArray) -> PackedByteArray:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not body.is_empty():
		hashing.update(body)
	return hashing.finish()
