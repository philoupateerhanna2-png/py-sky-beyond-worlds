class_name Inventory
extends Node
## Resource satchel. Everything the astronaut mines or crafts lives here.

signal changed
## Fired when a pickup does not fit: how much was left behind.
signal full
signal gained(id: String, amount: int)

const INFO := {
	"ferrite": {"name": "Ferrite", "color": Color(0.78, 0.62, 0.5)},
	"carbon": {"name": "Carbon", "color": Color(0.45, 0.82, 0.5)},
	"sodium": {"name": "Sodium", "color": Color(0.98, 0.84, 0.35)},
	"plating": {"name": "Metal Plating", "color": Color(0.7, 0.75, 0.85)},
	"fuel": {"name": "Fuel Canister", "color": Color(1.0, 0.6, 0.2)},
	"cell": {"name": "Power Cell", "color": Color(0.4, 0.85, 1.0)},
	"beacon": {"name": "Signal Beacon", "color": Color(0.9, 0.4, 0.9)},
}

var items := {}
var capacity := 250


## What a thing in the satchel is for, read from the recipes and the upgrade
## tracks themselves, so the list cannot drift from what the game consumes.
func use_text(id: String) -> String:
	match id:
		"fuel":
			return "Fills the jetpack"
		"beacon":
			return "Marks this world"
	var uses: Array[String] = []
	for r in Crafting.RECIPES:
		var inputs: Dictionary = r["inputs"]
		if inputs.has(id):
			var short: String = String(r["name"])
			short = short.replace("Metal ", "").replace(" Canister", "").replace("Power ", "").replace("Signal ", "")
			uses.append(short)
	var upgrade_use := false
	for t in Upgrades.TRACKS:
		var costs: Array = t["costs"]
		for c in costs:
			if (c as Dictionary).has(id):
				upgrade_use = true
				break
		if upgrade_use:
			break
	if upgrade_use:
		uses.append("upgrades")
	if uses.is_empty():
		return "No use yet"
	return ", ".join(uses)


func add(id: String, amount: int) -> void:
	if amount <= 0:
		return
	var have := int(items.get(id, 0))
	var room := maxi(0, capacity - total())
	var put := mini(amount, room)
	if put < amount:
		full.emit(amount - put)
	if put <= 0:
		return
	items[id] = have + put
	gained.emit(id, put)
	changed.emit()


func remove(id: String, amount: int) -> bool:
	var have := int(items.get(id, 0))
	if have < amount:
		return false
	if have == amount:
		items.erase(id)
	else:
		items[id] = have - amount
	changed.emit()
	return true


func count(id: String) -> int:
	return int(items.get(id, 0))


func total() -> int:
	var t := 0
	for k in items.keys():
		t += int(items[k])
	return t


func label_for(id: String) -> String:
	if INFO.has(id):
		return INFO[id]["name"]
	return id.capitalize()


func color_for(id: String) -> Color:
	if INFO.has(id):
		return INFO[id]["color"]
	return Color.WHITE


func to_dict() -> Dictionary:
	return items.duplicate()


func from_dict(d: Dictionary) -> void:
	items.clear()
	for k in d.keys():
		items[String(k)] = int(d[k])
	changed.emit()
