class_name PlaceMarkers
extends Control
## Badges and names of the battlefields on the campaign map.

const SIGNS := {"bridge": "bridge", "convoy": "truck", "raid": "fuel"}  ## The icon of every kind of mission.
const MISSION_SIGN := Vector2(0.707, -0.707)  ## Where it is, seen from the badge.
const REWARD_SIGN := Vector2(-0.707, -0.707)
const SIGN_GAP := 9.0

var map: CampaignMap

var _order: Array[Dictionary] = []
var _wait := 0.0
var _clock := 0.0
var _icons := {}  ## Drawing does not hold on to textures, so they are kept here.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for name_: String in ["attack", "flag", "lock", "shield", "bridge", "truck", "fuel"] + Rewards.KINDS.values().map(func(kind: Dictionary) -> String: return kind.icon):
		_icons[name_] = UiStyle.icon(name_)


func _process(delta: float) -> void:
	_clock += delta
	_wait -= delta
	if map and map.campaign and _wait <= 0.0:
		_wait = 0.12
		_choose_names()
	queue_redraw()


## The places where a mission waits for the player.
func missions() -> Array[String]:
	return map.campaign.ids().filter(_has_mission)


func _has_mission(id: String) -> bool:
	return Mission.at(id) != "" and (map.skirmish or map.campaign.holder(id) != map.campaign.side)


## Important places come first. A name that would cover another one waits until the player zooms in.
func _choose_names() -> void:
	_order.clear()
	for place: Dictionary in map.file.meta.places:
		var open := map.skirmish or map.campaign.can_attack(place.id)
		var mine := map.campaign.holder(place.id) == map.campaign.side
		var threatened: bool = place.id == map.campaign.threat and not map.skirmish
		_order.append({"id": place.id, "name": place.name, "open": open, "threatened": threatened, "mine": mine, "mission": Mission.at(place.id) if _has_mission(place.id) else "", "chosen": place.id == map.chosen,
			"reward": "" if map.skirmish else Rewards.at(place.id),
			"rank": 0 if place.id == map.chosen else 1 if open or threatened else 2 if mine else 3})
	_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rank < b.rank)
	var used: Array[Rect2] = []
	for entry in _order:
		var at := map.screen_of(entry.id)
		used.append(Rect2(at - Vector2(17, 17), Vector2(34, 34)))
		for sign_: Array in [[entry.mission, MISSION_SIGN], [entry.reward, REWARD_SIGN]]:
			if sign_[0] != "":
				used.append(Rect2(at + sign_[1] * (_radius(entry) + SIGN_GAP) - Vector2(11, 11), Vector2(22, 22)))
	for entry in _order:
		var size_ := 23 if entry.chosen else 19
		var width := UiStyle.BOLD.get_string_size(entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
		var at := map.screen_of(entry.id)
		entry.size = size_
		entry.shift = Vector2.INF
		for shift: Vector2 in [Vector2(0, 40), Vector2(width * 0.5 + 26, 7), Vector2(-width * 0.5 - 26, 7), Vector2(0, -26), Vector2(width * 0.5 + 36, 7), Vector2(-width * 0.5 - 36, 7)]:
			var frame := Rect2(at + shift - Vector2(width * 0.5, 17), Vector2(width, 22)).grow(2)
			if not used.any(func(r: Rect2) -> bool: return r.intersects(frame)):
				used.append(frame)
				entry.shift = shift
				break


func _radius(entry: Dictionary) -> float:
	return (17.0 if entry.open or entry.threatened else 14.0 if entry.mine else 12.0) + (3.0 if entry.chosen else 0.0)


func _draw() -> void:
	if map == null or map.campaign == null:
		return
	for i in range(_order.size() - 1, -1, -1):
		_draw_place(_order[i])


func _draw_place(entry: Dictionary) -> void:
	var at := map.screen_of(entry.id)
	var holder := map.campaign.holder(entry.id)
	var tone: Color = UnitCatalog.FACTION_COLOURS[holder]
	var radius := _radius(entry)
	if (entry.open and not map.skirmish) or entry.threatened:
		var beat := fposmod(_clock * (1.3 if entry.threatened else 0.8), 1.0)
		var alarm: Color = UnitCatalog.FACTION_COLOURS[UnitCatalog.opponent(holder)] if entry.threatened else UiStyle.AMBER
		draw_arc(at, radius + 4.0 + beat * 16.0, 0, TAU, 40, Color(alarm, (1.0 - beat) * 0.85), 3.0, true)
	draw_circle(at + Vector2(0, 2), radius + 3.0, Color(UiStyle.INK, 0.7), true, -1.0, true)
	draw_circle(at, radius, UiStyle.AMBER if entry.open else tone.darkened(0.15 if entry.mine else 0.45), true, -1.0, true)
	if entry.chosen:
		draw_arc(at, radius + 3.0, 0, TAU, 40, Color.WHITE, 2.5, true)
	var half := radius * 0.64
	var picture: Texture2D = _icons["attack" if entry.open else "shield" if entry.threatened else "flag" if entry.mine else "lock"]
	draw_texture_rect(picture, Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), false, UiStyle.INK if entry.open else Color(1, 1, 1, 1.0 if entry.mine else 0.75))
	if entry.mission != "":
		var spot := at + MISSION_SIGN * (radius + SIGN_GAP)
		draw_circle(spot, 13.0, UiStyle.INK, true, -1.0, true)
		draw_circle(spot, 11.5, Color.WHITE if entry.open else Color(0.8, 0.77, 0.88), true, -1.0, true)
		draw_texture_rect(_icons[SIGNS[entry.mission]], Rect2(spot - Vector2.ONE * 9.0, Vector2.ONE * 18.0), false, UiStyle.INK)
	if entry.reward != "":
		var spot := at + REWARD_SIGN * (radius + SIGN_GAP)
		draw_circle(spot, 13.0, UiStyle.INK, true, -1.0, true)
		draw_circle(spot, 11.5, UiStyle.GOOD if entry.mine else UiStyle.GOOD.lerp(Color(0.8, 0.77, 0.88), 0.35) if entry.open else Color(0.62, 0.68, 0.70), true, -1.0, true)
		draw_texture_rect(_icons[Rewards.KINDS[entry.reward].icon], Rect2(spot - Vector2.ONE * 7.5, Vector2.ONE * 15.0), false, UiStyle.INK)
	if entry.shift == Vector2.INF:
		return
	var width := UiStyle.BOLD.get_string_size(entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.size).x
	var pen: Vector2 = at + entry.shift - Vector2(width * 0.5, 0)
	var colour := Color.WHITE if entry.chosen else UiStyle.AMBER.lightened(0.45) if entry.open else Color(tone.lerp(Color.WHITE, 0.7), 1.0 if entry.mine else 0.72)
	draw_string_outline(UiStyle.BOLD, pen, entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.size, 8, Color(UiStyle.INK, 0.85))
	draw_string(UiStyle.BOLD, pen, entry.name, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.size, colour)
