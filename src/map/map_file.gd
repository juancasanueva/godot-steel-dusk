class_name MapFile
extends RefCounted
## Reads a `.map` container written by tools/mapgen: a JSON header followed by zstd blobs.

const MAGIC := "SDM1"

static var folder := "res://maps/"  ## Only tests change it.

var meta: Dictionary
var _file: FileAccess
var _base: int
var _lock := Mutex.new()


static func list_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".map"):
			ids.append(file.get_basename())
	return ids


## Returns null when the map is missing or damaged. That can happen at any time: an update may replace the files of a running game.
static func open(id: String) -> MapFile:
	var file := FileAccess.open(folder + id + ".map", FileAccess.READ)
	if file == null:
		push_error("Cannot open map %s: %s" % [id, error_string(FileAccess.get_open_error())])
		return null
	if file.get_buffer(4).get_string_from_ascii() != MAGIC:
		push_error("Map %s has an unknown format" % id)
		return null
	var map := MapFile.new()
	var length := file.get_32()
	var left := file.get_length() - file.get_position() - length
	var header: Variant = JSON.parse_string(file.get_buffer(length).get_string_from_utf8()) if left >= 0 else null
	if not _fits(header, left):
		push_error("Map %s is damaged" % id)
		return null
	_translate(header)
	map.meta = header
	map._file = file
	map._base = 8 + length
	return map


## Whether this is a header whose blobs all lie within the `left` bytes that follow it.
static func _fits(header: Variant, left: int) -> bool:
	if not header is Dictionary or not header.get("toc") is Dictionary:
		return false
	return not header.toc.is_empty() and header.toc.values().all(func(entry: Array) -> bool: return entry.size() == 4 and entry[0] + entry[1] <= left)


## Names that stand in the table come in the language of the game. Most names in the maps are German anyway.
static func _translate(header: Dictionary) -> void:
	for entry: Dictionary in [header] + header.get("objectives", []) + header.get("places", []) + header.get("lands", []):
		for key: String in ["name", "subtitle"]:
			if entry.has(key):
				entry[key] = Words.t(entry[key])


func has(blob_name: String) -> bool:
	return meta.toc.has(blob_name)


func names_with(prefix: String) -> PackedStringArray:
	var out := PackedStringArray()
	for key: String in meta.toc:
		if key.begins_with(prefix):
			out.append(key)
	return out


## Thread safe. Returns the raw bytes of a blob, or an empty array when it is missing.
func blob(blob_name: String) -> PackedByteArray:
	var entry: Array = meta.toc.get(blob_name, [])
	if entry.is_empty():
		return PackedByteArray()
	_lock.lock()
	_file.seek(_base + int(entry[0]))
	var data := _file.get_buffer(int(entry[1]))
	_lock.unlock()
	return data.decompress(int(entry[2]), FileAccess.COMPRESSION_ZSTD) if int(entry[3]) == 1 else data


func image(blob_name: String) -> Image:
	var out := Image.new()
	out.load_png_from_buffer(blob(blob_name))
	return out


## Thread safe. Surface arrays for one chunk part, or an empty array when the part has no geometry.
func surface(part: String) -> Array:
	var positions := blob(part + "/pos")
	if positions.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions.to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = blob(part + "/nrm").to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = blob(part + "/uv").to_vector2_array()
	arrays[Mesh.ARRAY_CUSTOM0] = blob(part + "/c0")
	arrays[Mesh.ARRAY_CUSTOM1] = blob(part + "/c1")
	arrays[Mesh.ARRAY_INDEX] = blob(part + "/idx").to_int32_array()
	return arrays
