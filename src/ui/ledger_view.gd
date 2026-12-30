class_name LedgerView
extends RefCounted
## The battle report: everything both sides bought, what it did for its price and what was lost.

const HALF := 539.0  ## Width of the cards of one side.


static func page(battle: Battle, closed: Callable) -> Control:
	var parts := Dialogs.modal("Battle report")
	var column: VBoxContainer = parts[1]
	var note := UiStyle.label("Damage counts at the price of what it hits. Sandbags count what they keep off.", 17, UiStyle.MUTED, UiStyle.MEDIUM)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 10)
	column.add_child(halves)
	var tops := [_highest(battle, 0), _highest(battle, 1)]
	halves.add_child(_half(battle, battle.player, "You", tops))
	halves.add_child(VSeparator.new())
	halves.add_child(_half(battle, UnitCatalog.opponent(battle.player), "Enemy", tops))
	Dialogs.button(column, "Done", closed, true)
	return parts[0]


## Vehicles, and below them defences and strikes.
static func _rows(side: String) -> Array[Array]:
	return [UnitCatalog.roster(side), UnitCatalog.defences(side) + Array(UnitCatalog.SUPPORTS.keys(), TYPE_STRING, "", null)]


## Both sides share a scale, so that their bars can be compared.
static func _highest(battle: Battle, row: int) -> float:
	var out := 0.0
	for side: String in battle.sides:
		for id: String in _rows(side)[row]:
			var entry: Dictionary = battle.sides[side].ledger.of(id)
			out = maxf(out, maxf(entry.paid, entry.dealt))
	return out


static func _half(battle: Battle, side: String, name: String, tops: Array) -> Control:
	var ledger: Ledger = battle.sides[side].ledger
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 7)
	out.add_child(head)
	var title := UiStyle.label(name, 23, UnitCatalog.FACTION_COLOURS[side].lightened(0.35), UiStyle.BOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for sum: Array in [["Supply spent", "paid", LedgerCard.PAID], ["Damage dealt", "dealt", LedgerCard.DEALT]]:
		if sum[1] == "dealt":
			head.add_child(Control.new())
		var key := Panel.new()
		key.custom_minimum_size = Vector2(12, 12)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_theme_stylebox_override("panel", UiStyle.box(sum[2], 3, Color.TRANSPARENT, 0))
		head.add_child(key)
		head.add_child(UiStyle.label(sum[0], 15, UiStyle.MUTED, UiStyle.MEDIUM))
		head.add_child(UiStyle.label("%d" % ledger.total(sum[1]), 18, UiStyle.TEXT, UiStyle.BOLD))
	var rows := _rows(side)
	for i in rows.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		out.add_child(row)
		for id: String in rows[i]:
			row.add_child(LedgerCard.of(id, ledger, tops[i], floorf((HALF + 1.0) / rows[i].size()) - 1.0))
	return out
