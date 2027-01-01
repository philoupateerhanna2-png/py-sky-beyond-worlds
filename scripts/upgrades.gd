class_name Upgrades
extends Node
## Three upgrade tracks paid for with what the astronaut mines. Each level is
## a real change to the suit or the rifle, not a number on a panel.

signal changed
signal bought(id: String, level: int, label: String)

const TRACKS := [
	{
		"id": "blaster",
		"name": "Blaster Coils",
		"effect": "+8 damage, +4 magazine",
		"costs": [
			{"ferrite": 10, "sodium": 5},
			{"ferrite": 18, "sodium": 10, "carbon": 8},
			{"ferrite": 28, "sodium": 16, "carbon": 14},
		],
	},
	{
		"id": "shield",
		"name": "Shield Matrix",
		"effect": "+30 max shield, faster regen",
		"costs": [
			{"ferrite": 12, "carbon": 6},
			{"ferrite": 20, "carbon": 12, "sodium": 6},
			{"ferrite": 32, "carbon": 18, "sodium": 10},
		],
	},
	{
		"id": "jet",
		"name": "Jet Thruster",
		"effect": "+35 fuel, stronger lift",
		"costs": [
			{"carbon": 10, "ferrite": 6},
			{"carbon": 16, "ferrite": 12, "sodium": 5},
			{"carbon": 24, "ferrite": 20, "sodium": 9},
		],
	},
]

var levels := {"blaster": 0, "shield": 0, "jet": 0}


func track(id: String) -> Dictionary:
	for t in TRACKS:
		if String(t["id"]) == id:
			return t
	return {}


func level(id: String) -> int:
	return int(levels.get(id, 0))


func max_level(id: String) -> int:
	return int(track(id).get("costs", []).size())


func next_cost(id: String) -> Dictionary:
	var t := track(id)
	if t.is_empty():
		return {}
	var costs: Array = t["costs"]
	var l := level(id)
	if l >= costs.size():
		return {}
	return costs[l]


func can_buy(id: String, inv: Inventory) -> bool:
	if inv == null:
		return false
	var cost := next_cost(id)
	if cost.is_empty():
		return false
	for k in cost.keys():
		if inv.count(String(k)) < int(cost[k]):
			return false
	return true


func buy(id: String, inv: Inventory) -> bool:
	if not can_buy(id, inv):
		return false
	var cost := next_cost(id)
	for k in cost.keys():
		inv.remove(String(k), int(cost[k]))
	levels[id] = level(id) + 1
	bought.emit(id, level(id), String(track(id)["name"]))
	changed.emit()
	return true


## Free level handed out by a mission reward.
func grant(id: String) -> bool:
	if level(id) >= max_level(id):
		return false
	levels[id] = level(id) + 1
	bought.emit(id, level(id), String(track(id)["name"]))
	changed.emit()
	return true


## The numbers this level actually changes, read from the same constants the
## suit and the rifle are built on, so the panel cannot drift from the game.
func effect_text(id: String) -> String:
	var l := level(id)
	match id:
		"blaster":
			var dmg := int(ArcBlaster.DAMAGE + 8.0 * float(l))
			var mag := ArcBlaster.MAG + 4 * l
			if l >= max_level(id):
				return "damage %d, magazine %d  -  maxed" % [dmg, mag]
			return "damage %d to %d, magazine %d to %d" % [dmg, dmg + 8, mag, mag + 4]
		"shield":
			var sh := int(Player.MAX_SHIELD + 30.0 * float(l))
			var reg := int(Player.SHIELD_REGEN + 3.5 * float(l))
			if l >= max_level(id):
				return "shield %d, regen %d  -  maxed" % [sh, reg]
			return "shield %d to %d, regen %d to %d" % [sh, sh + 30, reg, reg + 3]
		"jet":
			var fuel := int(Player.MAX_FUEL + 35.0 * float(l))
			var lift := int(round((1.0 + 0.18 * float(l)) * 100.0))
			if l >= max_level(id):
				return "fuel %d, lift %d%%  -  maxed" % [fuel, lift]
			return "fuel %d to %d, lift %d%% to %d%%" % [fuel, fuel + 35, lift, lift + 18]
	return String(track(id).get("effect", ""))


func cost_text(id: String) -> String:
	var cost := next_cost(id)
	if cost.is_empty():
		return "MAX"
	var parts: Array[String] = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), String(k).capitalize()])
	return ", ".join(parts)


func apply(player: Player, blaster: ArcBlaster) -> void:
	if blaster != null:
		blaster.damage = ArcBlaster.DAMAGE + 8.0 * float(level("blaster"))
		blaster.mag = ArcBlaster.MAG + 4 * level("blaster")
		blaster.ammo = mini(blaster.ammo, blaster.mag)
		blaster.ammo_changed.emit(blaster.ammo, blaster.mag)
	if player != null:
		player.max_shield = Player.MAX_SHIELD + 30.0 * float(level("shield"))
		player.shield = minf(player.shield, player.max_shield)
		player.shield_regen = Player.SHIELD_REGEN + 3.5 * float(level("shield"))
		player.max_fuel = Player.MAX_FUEL + 35.0 * float(level("jet"))
		player.fuel = minf(player.fuel, player.max_fuel)
		player.jet_power = 1.0 + 0.18 * float(level("jet"))
		player.shield_changed.emit(player.shield, player.max_shield)
		player.fuel_changed.emit(player.fuel, player.max_fuel)


func to_dict() -> Dictionary:
	return levels.duplicate()


func from_dict(d: Dictionary) -> void:
	for k in levels.keys():
		levels[k] = clampi(int(d.get(k, 0)), 0, max_level(String(k)))
	changed.emit()
