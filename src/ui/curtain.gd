class_name Curtain
extends ColorRect
## Fades between maps and shows how far loading has come.

var _bar: ProgressBar
var _title: Label
var _fade: Tween


func _init() -> void:
	color = UiStyle.INK
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	centre.add_child(column)
	_title = UiStyle.label("", 40, UiStyle.TEXT, UiStyle.BOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(340, 10)
	column.add_child(_bar)


func close(title: String) -> void:
	_title.text = title
	_bar.value = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true
	_fade_to(1.0, 0.22)
	await _fade.finished


func progress(share: float) -> void:
	_bar.value = share


func open() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_to(0.0, 0.45)
	_fade.tween_callback(hide)


## Replaces a fade that is still running, so that an old one cannot hide a curtain that has closed again.
func _fade_to(share: float, time: float) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", share, time)
