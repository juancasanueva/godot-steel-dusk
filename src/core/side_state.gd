class_name SideState
extends RefCounted
## Supply, tickets and battle statistics of one faction.

const START_TICKETS := 1200.0  ## They set how long a battle takes at least: more than six minutes against all five flags.
const BASE_INCOME := 4.2
const POINT_INCOME := 1.9
const BLEED := 0.62
const TICKETS_PER_COST := 0.11
const UNIT_LIMIT := 20

var faction: String
var supply := 0.0
var tickets := START_TICKETS
var income_factor := 1.0
var cooldowns := {}
var kills := 0
var losses := 0
var damage_dealt := 0.0
var ledger := Ledger.new()
var rewards := {}  ## How many places of the campaign help this side, for each kind. See Rewards.
var free_strikes := 0  ## Air strikes that cost nothing.
var helicopters := 0  ## Destroyed ones of the enemy.
var aces := 0  ## Own vehicles that have reached the highest rank in this battle.


func _init(side: String) -> void:
	faction = side


func income(points: int) -> float:
	return (BASE_INCOME + POINT_INCOME * points) * income_factor


func earn(points: int, delta: float) -> void:
	supply = minf(supply + income(points) * delta, 2000.0)


## Takes what the places of the campaign give, once at the beginning.
func accept(gifts: Dictionary) -> void:
	rewards = gifts.duplicate()
	free_strikes = rewards.get("airport", 0)
	supply += Rewards.SUPPLY * rewards.get("port", 0)


## What a vehicle, a defence or a strike costs this side now.
func price(id: String) -> float:
	return 0.0 if id == "airstrike" and free_strikes > 0 else Rewards.price(id, rewards)


## Strikes get ready again as time passes.
func rest(delta: float) -> void:
	for id: String in cooldowns.keys():
		cooldowns[id] -= delta
		if cooldowns[id] <= 0.0:
			cooldowns.erase(id)


func spend(amount: float) -> bool:
	if amount > supply:
		return false
	supply -= amount
	return true


func lose_unit(cost: float) -> void:
	losses += 1
	tickets = maxf(tickets - cost * TICKETS_PER_COST, 0.0)


func to_save() -> Dictionary:
	return {"supply": supply, "tickets": tickets, "cooldowns": cooldowns.duplicate(), "kills": kills, "losses": losses, "damage_dealt": damage_dealt,
		"helicopters": helicopters, "aces": aces, "ledger": ledger.to_save(), "rewards": rewards.duplicate(), "free_strikes": free_strikes}


func from_save(saved: Dictionary) -> void:
	supply = saved.supply
	tickets = saved.tickets
	cooldowns = saved.cooldowns.duplicate()
	kills = saved.kills
	losses = saved.losses
	damage_dealt = saved.damage_dealt
	helicopters = saved.helicopters
	aces = saved.aces
	ledger.from_save(saved.get("ledger", {}))
	rewards = saved.get("rewards", {}).duplicate()
	free_strikes = saved.get("free_strikes", 0)


static func bleed(first: SideState, second: SideState, first_points: int, second_points: int, delta: float) -> void:
	var lead := first_points - second_points
	if lead > 0:
		second.tickets = maxf(second.tickets - lead * BLEED * delta, 0.0)
	elif lead < 0:
		first.tickets = maxf(first.tickets + lead * BLEED * delta, 0.0)
