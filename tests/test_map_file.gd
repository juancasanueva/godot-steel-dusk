extends TestCase
## Maps that are missing, cut off or something else are turned down before the game relies on them.

const FOLDER := "user://test_maps/"


## Opens these bytes as a map.
func _open(bytes: PackedByteArray) -> MapFile:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(FOLDER + "test.map", FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var before := MapFile.folder
	MapFile.folder = FOLDER
	var map := MapFile.open("test")
	MapFile.folder = before
	DirAccess.remove_absolute(FOLDER + "test.map")
	return map


func _whole() -> PackedByteArray:
	return FileAccess.get_file_as_bytes(MapFile.folder + "fulda.map")


func test_a_whole_map_opens() -> void:
	var map := _open(_whole())
	check(map != null and map.meta.id == "fulda", "it opens")
	check(not map.image("minimap").is_empty(), "with its picture")


func test_every_map_of_the_game_opens() -> void:
	for id in MapFile.list_ids():
		check(MapFile.open(id) != null, id)
	check(MapFile.open("campaign/germany") != null, "the campaign map")


func test_a_map_that_is_cut_off_is_turned_down() -> void:
	var bytes := _whole()
	var header := 8 + bytes.decode_u32(4)
	for size: int in [0, 3, 6, 200, header, header + 1000, bytes.size() - 1]:
		check(_open(bytes.slice(0, size)) == null, "with %d of %d bytes" % [size, bytes.size()])


func test_something_else_is_turned_down() -> void:
	check(_open("This is not a map at all.".to_utf8_buffer()) == null, "a text")
	var bytes := _whole()
	bytes.encode_u32(4, 0x7fffffff)
	check(_open(bytes) == null, "a header longer than the file")
	for header: String in ["[]", "{}", "{\"id\":\"x\",\"toc\":[]}", "{\"id\":\"x\",\"toc\":{\"nav\":[0]}}"]:
		var start := "SDM1".to_utf8_buffer()
		start.resize(8)
		start.encode_u32(4, header.length())
		check(_open(start + header.to_utf8_buffer()) == null, "the header %s" % header)
