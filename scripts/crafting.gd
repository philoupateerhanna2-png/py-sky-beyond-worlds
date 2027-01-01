class_name Crafting
extends Node
## Recipes and their effects. Crafting consumes inputs and produces output,
## plus a gameplay effect where the item does something immediately.

signal crafted(recipe_id: String, message: String)

const RECIPES := [
	{
		"id": "plating",
		"name": "Metal Plating",
		"inputs": {"ferrite": 4},
		"outputs": {"plating": 1},
		"hint": "Hull repair stock",
	},
	{
		"id": "fuel",
		"name": "Fuel Canister",
		"inputs": {"carbon": 3, "ferrite": 1},
		"outputs": {"fuel": 1},
		"hint": "Refills the jetpack",
	},
	{
		"id": "cell",
		"name": "Power Cell",
		"inputs": {"ferrite": 2, "sodium": 2},
		"outputs": {"cell": 1},
		"hint": "Restores suit integrity",
	},
	{
		"id": "beacon",
		"name": "Signal Beacon",
		"inputs": {"plating": 1, "cell": 1},
		"outputs": {"beacon": 1},
		"hint": "Marks this planet on your chart",
	},
]


func can_craft(index: int, inv: Inventory) -> bool:
	if index < 0 or index >= RECIPES.size():
		return false
	var r: Dictionary = RECIPES[index]
	var inputs: Dictionary = r["inputs"]
	for k in inputs.keys():
		if inv.count(String(k)) < int(inputs[k]):
			return false
	return true


## The full ingredient list in the player's words, for the right-hand column.
func cost_text(index: int) -> String:
	if index < 0 or index >= RECIPES.size():
		return ""
	var inputs: Dictionary = RECIPES[index]["inputs"]
	var parts: Array = []
	for k in inputs.keys():
		parts.append("%d %s" % [int(inputs[k]), inv_label(String(k))])
	return ", ".join(parts)


## Where a missing material actually comes from, read off the world and the
## creature code: rock outcrops give ferrite, plants and the docile grazers give
## carbon, crystal spires and the hostile creatures give sodium. Anything not
## on this list is made at the fabricator itself.
const SOURCES := {
	"ferrite": "from rock outcrops",
	"carbon": "from plants and grazers",
	"sodium": "from crystal spires",
	"plating": "make it here first",
	"cell": "make it here first",
	"fuel": "make it here first",
}


var _labels := {"ferrite": "Ferrite", "carbon": "Carbon", "sodium": "Sodium", "plating": "Plating", "cell": "Cell", "fuel": "Fuel"}


func inv_label(id: String) -> String:
	return String(_labels.get(id, id.capitalize()))


## What is still missing for a recipe, in the player's words. Empty when he has
## everything, so a list row can say READY or name the one thing he lacks.
func missing_text(index: int, inv: Inventory) -> String:
	if index < 0 or index >= RECIPES.size():
		return ""
	var inputs: Dictionary = RECIPES[index]["inputs"]
	var best := ""
	var best_short := 0
	for k in inputs.keys():
		var need := int(inputs[k])
		var have := inv.count(String(k))
		if have >= need:
			continue
		var short: int = need - have
		if short > best_short:
			best_short = short
			best = String(k)
	if best == "":
		return ""
	var from := String(SOURCES.get(best, ""))
	if from == "":
		return "need %d %s" % [best_short, inv.label_for(best)]
	return "need %d %s  -  %s" % [best_short, inv.label_for(best), from]


func craft(index: int, inv: Inventory, player: Player) -> bool:
	if not can_craft(index, inv):
		return false
	var r: Dictionary = RECIPES[index]
	var inputs: Dictionary = r["inputs"]
	var outputs: Dictionary = r["outputs"]
	for k in inputs.keys():
		inv.remove(String(k), int(inputs[k]))
	var msg := ""
	for k in outputs.keys():
		var id := String(k)
		var amount := int(outputs[k])
		match id:
			"fuel":
				if player:
					player.add_fuel(45.0)
				msg = "Jetpack refuelled +45"
			"cell":
				if player:
					player.heal(30.0)
				msg = "Suit repaired +30"
			"beacon":
				inv.add(id, amount)
				msg = "Signal beacon online"
			_:
				inv.add(id, amount)
				msg = "%s crafted" % String(r["name"])
	crafted.emit(String(r["id"]), msg)
	return true
