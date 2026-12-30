class_name UnitCatalog
extends RefCounted
## Every vehicle in the game. Armour and penetration are in rough millimetres of steel.

const SCALE := 1.45  ## Vehicles are drawn larger than life so they read from the air.

const ROLE_NAMES := {"scout": "Scout", "ifv": "Infantry fighting vehicle", "mbt": "Main battle tank", "heavy": "Heavy tank",
	"artillery": "Self-propelled howitzer", "sam": "Mobile air defence", "helicopter": "Attack helicopter"}

## What a defence does. Both sides have the same ones.
const DEFENCE_HINTS := {
	"sandbags": "Vehicles parked behind them take far less damage from the front",
	"traps": "Hold up every vehicle until it has broken through",
	"nest": "Stops light vehicles and helicopters, but no tanks",
	"gun": "Stops tanks and is hard to see until it fires. Weak from the side",
}
const _BAGS := {"front": 60, "side": 60, "rear": 60}
const _NEST := {"front": 320, "side": 110, "rear": 45}
const _SKIN := {"front": 30, "side": 20, "rear": 20}
const _SHIELD := {"front": 700, "side": 100, "rear": 45}
const _NEST_GUN := {"kind": "autocannon", "damage": 16, "penetration": 200, "reload": 0.2, "range": 185.0, "velocity": 320.0, "spread": 0.8, "traverse": 70.0}
const _TANK_GUN := {"kind": "cannon", "damage": 270, "penetration": 1050, "reload": 4.0, "range": 235.0, "velocity": 330.0, "spread": 0.5, "traverse": 20.0}

## Defences are `fixed`: they never move and hold no points. During a battle it takes `build` seconds to set one up. The `inert` ones have no weapon and are no target of their own.
## `hidden` shortens the distance from which they are seen, `cover` is the share of the damage that gets through to a vehicle
## behind them, and `holds` slows down whoever drives through.
## `cargo` marks the trucks of a convoy, see ConvoyMission. They drive by themselves and are no part of the force that a side buys.
## The stores that a raid is after are `fixed` too, but nobody can buy them and they defend nothing, see RaidMission.
const UNITS := {
	"fennek": {"name": "Fennek", "faction": "nato", "role": "scout", "cost": 90, "health": 260, "length": 5.7, "width": 2.5,
		"armour": {"front": 60, "side": 30, "rear": 25}, "speed": 22.0, "turn": 95.0, "vision": 280.0, "wheeled": true,
		"weapons": [{"kind": "autocannon", "damage": 11, "penetration": 70, "reload": 0.24, "range": 170.0, "velocity": 300.0, "spread": 0.9, "traverse": 120.0}]},
	"brdm2": {"name": "BRDM-2", "faction": "russia", "role": "scout", "cost": 85, "health": 250, "length": 5.75, "width": 2.35,
		"armour": {"front": 55, "side": 30, "rear": 25}, "speed": 21.0, "turn": 95.0, "vision": 270.0, "wheeled": true,
		"weapons": [{"kind": "autocannon", "damage": 12, "penetration": 75, "reload": 0.26, "range": 165.0, "velocity": 300.0, "spread": 1.0, "traverse": 110.0}]},
	"bradley": {"name": "M2A3 Bradley", "faction": "nato", "role": "ifv", "cost": 170, "health": 620, "length": 6.6, "width": 3.3,
		"armour": {"front": 220, "side": 130, "rear": 70}, "speed": 16.5, "turn": 70.0, "vision": 220.0,
		"weapons": [{"kind": "autocannon", "damage": 24, "penetration": 170, "reload": 0.32, "range": 185.0, "velocity": 320.0, "spread": 0.7, "traverse": 75.0},
			{"kind": "missile", "damage": 420, "penetration": 900, "reload": 13.0, "range": 235.0, "velocity": 95.0, "spread": 0.0, "traverse": 75.0}]},
	"bmp3": {"name": "BMP-3", "faction": "russia", "role": "ifv", "cost": 165, "health": 580, "length": 7.1, "width": 3.3,
		"armour": {"front": 200, "side": 120, "rear": 65}, "speed": 17.5, "turn": 72.0, "vision": 215.0,
		"weapons": [{"kind": "autocannon", "damage": 23, "penetration": 165, "reload": 0.3, "range": 185.0, "velocity": 320.0, "spread": 0.8, "traverse": 80.0},
			{"kind": "missile", "damage": 390, "penetration": 860, "reload": 12.0, "range": 230.0, "velocity": 95.0, "spread": 0.0, "traverse": 80.0}]},
	"leopard2a7": {"name": "Leopard 2A7", "faction": "nato", "role": "mbt", "cost": 280, "health": 1150, "length": 7.7, "width": 3.75,
		"armour": {"front": 1000, "side": 330, "rear": 130}, "speed": 15.0, "turn": 56.0, "vision": 215.0,
		"weapons": [{"kind": "cannon", "damage": 235, "penetration": 830, "reload": 5.2, "range": 225.0, "velocity": 330.0, "spread": 0.55, "traverse": 52.0}]},
	"t90m": {"name": "T-90M", "faction": "russia", "role": "mbt", "cost": 265, "health": 1080, "length": 6.9, "width": 3.75,
		"armour": {"front": 980, "side": 310, "rear": 120}, "speed": 14.5, "turn": 54.0, "vision": 205.0,
		"weapons": [{"kind": "cannon", "damage": 240, "penetration": 800, "reload": 5.4, "range": 220.0, "velocity": 325.0, "spread": 0.65, "traverse": 46.0}]},
	"m1a2": {"name": "M1A2 Abrams", "faction": "nato", "role": "heavy", "cost": 390, "health": 1520, "length": 7.9, "width": 3.7,
		"armour": {"front": 1100, "side": 380, "rear": 140}, "speed": 13.5, "turn": 50.0, "vision": 210.0,
		"weapons": [{"kind": "cannon", "damage": 285, "penetration": 880, "reload": 5.8, "range": 230.0, "velocity": 335.0, "spread": 0.5, "traverse": 46.0}]},
	"t14": {"name": "T-14 Armata", "faction": "russia", "role": "heavy", "cost": 400, "health": 1480, "length": 8.7, "width": 3.6,
		"armour": {"front": 1120, "side": 370, "rear": 140}, "speed": 14.5, "turn": 52.0, "vision": 215.0,
		"weapons": [{"kind": "cannon", "damage": 290, "penetration": 870, "reload": 5.6, "range": 230.0, "velocity": 340.0, "spread": 0.55, "traverse": 50.0}]},
	"pzh2000": {"name": "PzH 2000", "faction": "nato", "role": "artillery", "cost": 330, "health": 520, "length": 7.9, "width": 3.6,
		"armour": {"front": 110, "side": 80, "rear": 50}, "speed": 11.5, "turn": 38.0, "vision": 150.0,
		"weapons": [{"kind": "howitzer", "damage": 260, "penetration": 420, "reload": 6.5, "range": 620.0, "minimum": 95.0, "velocity": 120.0, "spread": 7.0, "splash": 15.0, "traverse": 30.0}]},
	"msta": {"name": "2S19 Msta-S", "faction": "russia", "role": "artillery", "cost": 320, "health": 500, "length": 7.2, "width": 3.6,
		"armour": {"front": 100, "side": 75, "rear": 50}, "speed": 11.5, "turn": 38.0, "vision": 150.0,
		"weapons": [{"kind": "howitzer", "damage": 270, "penetration": 420, "reload": 7.0, "range": 600.0, "minimum": 95.0, "velocity": 120.0, "spread": 8.0, "splash": 15.0, "traverse": 28.0}]},
	"iris_t": {"name": "IRIS-T SLM", "faction": "nato", "role": "sam", "cost": 210, "health": 340, "length": 10.3, "width": 2.6,
		"armour": {"front": 40, "side": 30, "rear": 25}, "speed": 14.0, "turn": 60.0, "vision": 190.0, "radar": 420.0, "wheeled": true,
		"weapons": [{"kind": "sam", "damage": 250, "penetration": 200, "reload": 6.5, "range": 400.0, "velocity": 210.0, "spread": 0.0, "traverse": 90.0}]},
	"pantsir": {"name": "Pantsir-S1", "faction": "russia", "role": "sam", "cost": 215, "health": 360, "length": 10.4, "width": 2.9,
		"armour": {"front": 40, "side": 30, "rear": 25}, "speed": 14.0, "turn": 60.0, "vision": 190.0, "radar": 360.0, "wheeled": true,
		"weapons": [{"kind": "sam", "damage": 240, "penetration": 200, "reload": 5.0, "range": 340.0, "velocity": 215.0, "spread": 0.0, "traverse": 90.0},
			{"kind": "autocannon", "damage": 13, "penetration": 80, "reload": 0.2, "range": 170.0, "velocity": 330.0, "spread": 1.1, "traverse": 90.0}]},
	"ah64": {"name": "AH-64 Apache", "faction": "nato", "role": "helicopter", "cost": 360, "health": 500, "length": 13.0, "width": 5.0, "air": true,
		"armour": {"front": 60, "side": 50, "rear": 40}, "speed": 31.0, "turn": 100.0, "vision": 260.0,
		"weapons": [{"kind": "missile", "damage": 400, "penetration": 950, "reload": 7.5, "range": 240.0, "velocity": 110.0, "spread": 0.0, "traverse": 100.0},
			{"kind": "autocannon", "damage": 17, "penetration": 110, "reload": 0.22, "range": 165.0, "velocity": 300.0, "spread": 1.1, "traverse": 100.0}]},
	"ka52": {"name": "Ka-52 Hokum", "faction": "russia", "role": "helicopter", "cost": 350, "health": 520, "length": 13.0, "width": 5.0, "air": true,
		"armour": {"front": 60, "side": 50, "rear": 40}, "speed": 30.0, "turn": 110.0, "vision": 250.0,
		"weapons": [{"kind": "missile", "damage": 385, "penetration": 930, "reload": 7.0, "range": 235.0, "velocity": 110.0, "spread": 0.0, "traverse": 100.0},
			{"kind": "autocannon", "damage": 19, "penetration": 120, "reload": 0.27, "range": 165.0, "velocity": 300.0, "spread": 1.0, "traverse": 100.0}]},
	"sandbags_nato": {"name": "Sandbags", "faction": "nato", "role": "sandbags", "model": "sandbags", "fixed": true, "inert": true, "cost": 30, "build": 5.0, "health": 420, "length": 1.8, "width": 8.0,
		"armour": _BAGS, "speed": 0.0, "turn": 0.0, "vision": 0.0, "cover": 0.55, "weapons": []},
	"traps_nato": {"name": "Tank traps", "faction": "nato", "role": "traps", "model": "traps", "fixed": true, "inert": true, "cost": 30, "build": 5.0, "health": 600, "length": 3.4, "width": 9.0,
		"armour": _BAGS, "speed": 0.0, "turn": 0.0, "vision": 0.0, "holds": true, "weapons": []},
	"nest_nato": {"name": "Machine gun nest", "faction": "nato", "role": "nest", "model": "nest", "fixed": true, "cost": 90, "build": 15.0, "health": 600, "length": 4.4, "width": 4.2,
		"armour": _NEST, "speed": 0.0, "turn": 0.0, "vision": 200.0, "hidden": 0.7, "weapons": [_NEST_GUN]},
	"gun_nato": {"name": "Anti-tank gun", "faction": "nato", "role": "gun", "model": "at_gun", "fixed": true, "cost": 140, "build": 15.0, "health": 800, "length": 4.6, "width": 4.2,
		"armour": _SHIELD, "speed": 0.0, "turn": 0.0, "vision": 230.0, "hidden": 0.6, "weapons": [_TANK_GUN]},
	"sandbags_russia": {"name": "Sandbags", "faction": "russia", "role": "sandbags", "model": "sandbags", "fixed": true, "inert": true, "cost": 30, "build": 5.0, "health": 420, "length": 1.8, "width": 8.0,
		"armour": _BAGS, "speed": 0.0, "turn": 0.0, "vision": 0.0, "cover": 0.55, "weapons": []},
	"traps_russia": {"name": "Tank traps", "faction": "russia", "role": "traps", "model": "traps", "fixed": true, "inert": true, "cost": 30, "build": 5.0, "health": 600, "length": 3.4, "width": 9.0,
		"armour": _BAGS, "speed": 0.0, "turn": 0.0, "vision": 0.0, "holds": true, "weapons": []},
	"nest_russia": {"name": "Machine gun nest", "faction": "russia", "role": "nest", "model": "nest", "fixed": true, "cost": 90, "build": 15.0, "health": 600, "length": 4.4, "width": 4.2,
		"armour": _NEST, "speed": 0.0, "turn": 0.0, "vision": 200.0, "hidden": 0.7, "weapons": [_NEST_GUN]},
	"gun_russia": {"name": "Anti-tank gun", "faction": "russia", "role": "gun", "model": "at_gun", "fixed": true, "cost": 140, "build": 15.0, "health": 800, "length": 4.6, "width": 4.2,
		"armour": _SHIELD, "speed": 0.0, "turn": 0.0, "vision": 230.0, "hidden": 0.6, "weapons": [_TANK_GUN]},
	"truck_nato": {"name": "Supply truck", "faction": "nato", "role": "truck", "model": "truck", "cargo": true, "cost": 100, "health": 700, "length": 8.4, "width": 2.6,
		"armour": _SKIN, "speed": 10.0, "turn": 70.0, "vision": 160.0, "wheeled": true, "weapons": []},
	"truck_russia": {"name": "Supply truck", "faction": "russia", "role": "truck", "model": "truck", "cargo": true, "cost": 100, "health": 700, "length": 8.4, "width": 2.6,
		"armour": _SKIN, "speed": 10.0, "turn": 70.0, "vision": 160.0, "wheeled": true, "weapons": []},
	"store_nato": {"name": "Fuel store", "faction": "nato", "role": "store", "model": "fuel_store", "fixed": true, "cost": 0, "health": 1500, "length": 6.0, "width": 6.6,
		"armour": _SKIN, "speed": 0.0, "turn": 0.0, "vision": 0.0, "weapons": []},
	"store_russia": {"name": "Fuel store", "faction": "russia", "role": "store", "model": "fuel_store", "fixed": true, "cost": 0, "health": 1500, "length": 6.0, "width": 6.6,
		"armour": _SKIN, "speed": 0.0, "turn": 0.0, "vision": 0.0, "weapons": []},
}

const ROLE_ORDER: Array[String] = ["scout", "ifv", "mbt", "heavy", "artillery", "sam", "helicopter"]

const SUPPORTS := {
	"drone": {"name": "Recon drone", "cost": 60, "cooldown": 25.0, "radius": 170.0, "hint": "Reveals an area for 25 seconds", "warning": "Enemy drone incoming"},
	"barrage": {"name": "Artillery barrage", "cost": 170, "cooldown": 50.0, "radius": 42.0, "hint": "Ten heavy shells after a short delay",
		"warning": "Enemy artillery barrage incoming"},
	"airstrike": {"name": "Air strike", "cost": 260, "cooldown": 80.0, "radius": 26.0, "hint": "A jet drops a line of guided bombs",
		"warning": "Enemy air strike incoming"},
	"missile": {"name": "Missile strike", "cost": 320, "cooldown": 120.0, "radius": 34.0, "hint": "One huge warhead that nothing can stop, but it takes a while",
		"warning": "Enemy missile incoming"},
}

## What the player reads. The ids stay as they are, because map files and saved campaigns contain them.
const FACTION_NAMES := {"nato": "BLUE", "russia": "RED"}
const FACTION_COLOURS := {"nato": Color(0.30, 0.64, 1.0), "russia": Color(1.0, 0.35, 0.30)}


static func side_name(faction: String) -> String:
	return Words.t(FACTION_NAMES[faction])


static func roster(faction: String) -> Array[String]:
	var out: Array[String] = []
	for role in ROLE_ORDER:
		for id: String in UNITS:
			if UNITS[id].faction == faction and UNITS[id].role == role:
				out.append(id)
	return out


## What the player reads. Vehicles have proper names, defences and trucks have words.
static func title(id: String) -> String:
	return Words.t(UNITS[id].name) if UNITS[id].get("fixed", false) or UNITS[id].get("cargo", false) else UNITS[id].name


## One line about what it is or does.
static func about(id: String) -> String:
	return Words.t(DEFENCE_HINTS[UNITS[id].role] if UNITS[id].get("fixed", false) else ROLE_NAMES[UNITS[id].role])


## The fixed defences a side can set up before a battle.
static func defences(faction: String) -> Array[String]:
	var out: Array[String] = []
	for role: String in DEFENCE_HINTS:
		out.append("%s_%s" % [role, faction])
	return out


## Name of the model.
static func model_of(id: String) -> String:
	return UNITS[id].get("model", id) if UNITS.has(id) else id


## Missiles for tanks stay on the ground, SAMs only look up, and autocannons do both.
static func can_target(weapon: Dictionary, airborne: bool) -> bool:
	match String(weapon.kind):
		"sam":
			return airborne
		"autocannon":
			return true
	return not airborne


## First weapon of a vehicle that can engage this kind of enemy, or an empty dictionary.
static func weapon_against(def: Dictionary, airborne: bool) -> Dictionary:
	for weapon: Dictionary in def.weapons:
		if can_target(weapon, airborne):
			return weapon
	return {}


static func opponent(faction: String) -> String:
	return "russia" if faction == "nato" else "nato"
