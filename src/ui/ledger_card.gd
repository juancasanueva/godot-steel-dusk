class_name LedgerCard
extends Control
## One vehicle, defence or strike in the battle report: what was paid for it beside the damage that it did, how many there were, and how many were lost.

const PAID := Color(0.545, 0.475, 0.741)
const DEALT := UiStyle.AMBER
const BARS := 74.0  ## Height of the tallest bar.
const WIDTH := 22.0

var id: String
var entry: Dictionary
var top := 1.0  ## Supply that the tallest bar stands for, the same for all cards in a row.

var _picture: Texture2D


static func of(what: String, ledger: Ledger, highest: float, wide: float) -> LedgerCard:
	var out := LedgerCard.new()
	out.id = what
	out.entry = ledger.of(what)
	out.top = maxf(highest, 1.0)
	out._picture = UiStyle.icon(what) if UnitCatalog.SUPPORTS.has(what) else UiStyle.portrait(what)
	out.custom_minimum_size = Vector2(wide, 182)
	out.tooltip_text = out.title()
	if out.entry.used > 0:
		out.tooltip_text += "\n%s: %d\n%s: %d" % [Words.t("Supply spent"), out.entry.paid, Words.t("Damage dealt"), out.entry.dealt]
	if out.entry.lost > 0:
		out.tooltip_text += "\n" + Words.t("%d lost") % out.entry.lost
	return out


func title() -> String:
	return Words.t(UnitCatalog.SUPPORTS[id].name) if UnitCatalog.SUPPORTS.has(id) else UnitCatalog.title(id)


## Tank traps and drones do no damage, so theirs is not missing.
func _harmless() -> bool:
	return entry.dealt == 0.0 and (id == "drone" or UnitCatalog.UNITS.get(id, {}).get("inert", false))


func _draw() -> void:
	var there: bool = entry.used > 0
	var ground := BARS + 18.0
	var middle := size.x * 0.5
	draw_line(Vector2(4, ground), Vector2(size.x - 4, ground), UiStyle.LINE, 1.0)
	if there:
		if _harmless():
			_bar(middle - WIDTH * 0.5, ground, entry.paid, PAID, UiStyle.MUTED)
		else:
			_bar(middle - WIDTH - 7.0, ground, entry.paid, PAID, UiStyle.MUTED)
			_bar(middle + 7.0, ground, entry.dealt, DEALT, UiStyle.TEXT)
	var tone := Color(1, 1, 1, 1.0 if there else 0.28)
	if UnitCatalog.SUPPORTS.has(id):
		draw_texture_rect(_picture, Rect2(middle - 17, ground + 11, 34, 34), false, tone)
	else:
		draw_texture_rect(_picture, Rect2(0, ground + 28 - size.x / 3.0, size.x, size.x * 2.0 / 3.0), false, tone)
	if entry.used > 1:
		draw_string_outline(UiStyle.BOLD, Vector2(0, ground + 50), "×%d" % entry.used, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 3.0, 17, 6, UiStyle.INK)
		draw_string(UiStyle.BOLD, Vector2(0, ground + 50), "×%d" % entry.used, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 3.0, 17, Color.WHITE)
	var lines := _lines(title())
	for i in lines.size():
		_text(lines[i], ground + (66 if lines.size() == 1 else 62 + i * 11), UiStyle.TEXT if there else Color(UiStyle.MUTED, 0.55))
	if entry.lost > 0:
		_text(Words.t("%d lost") % entry.lost, ground + (82 if lines.size() == 1 else 88), UiStyle.BAD)


func _bar(left: float, ground: float, worth: float, colour: Color, ink: Color) -> void:
	var height := BARS * worth / top
	if height >= 1.0:
		var style := UiStyle.box(colour, 0, Color.TRANSPARENT, 0)
		style.corner_radius_top_left = 4
		style.corner_radius_top_right = 4
		draw_style_box(style, Rect2(left, ground - height, WIDTH, height))
	draw_string(UiStyle.BOLD, Vector2(left - 9, ground - height - 4), "%d" % worth, HORIZONTAL_ALIGNMENT_CENTER, WIDTH + 18, 14, ink)


static func _length(text: String, points: int) -> float:
	return UiStyle.SEMIBOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x


## Two lines of about the same length when one is not enough.
func _lines(text: String) -> PackedStringArray:
	var out := PackedStringArray([text])
	if _length(text, 12) <= size.x - 2.0:
		return out
	var best := INF
	var words := text.split(" ")
	for i in range(1, words.size()):
		var halves := PackedStringArray([" ".join(words.slice(0, i)), " ".join(words.slice(i))])
		var longest := maxf(_length(halves[0], 12), _length(halves[1], 12))
		if longest < best:
			best = longest
			out = halves
	return out


## One line, smaller when it is long and narrower when that does not help.
func _text(text: String, y: float, colour: Color) -> void:
	var room := size.x - 2.0
	var points := 13
	while points > 9 and _length(text, points) > room:
		points -= 1
	var long := _length(text, points)
	var squeeze := minf(room / maxf(long, 1.0), 1.0)
	draw_set_transform(Vector2((size.x - long * squeeze) * 0.5, y), 0.0, Vector2(squeeze, 1.0))
	draw_string(UiStyle.SEMIBOLD, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, colour)
	draw_set_transform(Vector2.ZERO)
