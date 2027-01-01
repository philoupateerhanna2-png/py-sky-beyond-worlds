class_name MissionManager
extends Node
## The main mission chain: four objectives that carry from planet to planet.
## The chain lives on the session, not on a world, so progress survives travel.

signal changed
signal objective_complete(index: int, title: String, reward_text: String)
signal chain_complete

const CHAIN := [
	{
		"id": "ferrite",
		"title": "First Footing",
		"objective": "Mine ferrite on the surface",
		"target": 6,
		"reward": {"ferrite": 20, "carbon": 12},
		"reward_upgrade": "",
		"reward_text": "20 Ferrite, 12 Carbon",
		"hint": "Hold E on the pale rock outcrop ahead of the ship",
	},
	{
		"id": "beacon",
		"title": "Signal Home",
		"objective": "Build a Signal Beacon, then reach it",
		"target": 2,
		"reward": {"sodium": 15, "cell": 2},
		"reward_upgrade": "blaster",
		"reward_text": "15 Sodium, 2 Cells, Blaster Coils +1",
		"hint": "C opens the fabricator. The pylon drops where you stand",
	},
	{
		"id": "hunt",
		"title": "Predator Cull",
		"objective": "Put down hostile creatures",
		"target": 3,
		"reward": {"ferrite": 30, "plating": 2},
		"reward_upgrade": "shield",
		"reward_text": "30 Ferrite, 2 Plating, Shield Matrix +1",
		"hint": "Hazard worlds carry predators. Check the orbital chart",
	},
	{
		"id": "chart",
		"title": "Chart the System",
		"objective": "Land on different worlds",
		"target": 3,
		"reward": {"carbon": 25, "sodium": 10},
		"reward_upgrade": "jet",
		"reward_text": "25 Carbon, 10 Sodium, Jet Thruster +1",
		"hint": "Board the ship and press M for the orbital chart",
	},
]

var index := 0
var progress := 0
var visited := {}
var beacon_built := false
var beacon_reached := false


func current() -> Dictionary:
	if index >= CHAIN.size():
		return {}
	return CHAIN[index]


func current_id() -> String:
	var c := current()
	return String(c.get("id", "")) if not c.is_empty() else ""


func title() -> String:
	var c := current()
	return String(c.get("title", "Mission chain complete")) if not c.is_empty() else "Mission chain complete"


func objective_text() -> String:
	var c := current()
	if c.is_empty():
		return "All objectives complete"
	return "%s   %d/%d" % [String(c["objective"]), mini(progress, int(c["target"])), int(c["target"])]


func hint() -> String:
	var c := current()
	return String(c.get("hint", "")) if not c.is_empty() else ""


func reward_text() -> String:
	var c := current()
	return String(c.get("reward_text", "")) if not c.is_empty() else ""


func fraction() -> float:
	var c := current()
	if c.is_empty():
		return 1.0
	return clampf(float(progress) / float(int(c["target"])), 0.0, 1.0)


func done() -> bool:
	return index >= CHAIN.size()


## Adds to the current objective, and closes it out when it reaches target.
func _add(amount: int) -> void:
	var c := current()
	if c.is_empty() or amount <= 0:
		return
	var target := int(c["target"])
	progress = mini(target, progress + amount)
	changed.emit()
	if progress >= target:
		_finish()


func _finish() -> void:
	var c := current()
	var i := index
	index += 1
	progress = 0
	if index < CHAIN.size():
		progress = _seed_progress()
	objective_complete.emit(i, String(c["title"]), String(c["reward_text"]))
	if index >= CHAIN.size():
		chain_complete.emit()
	changed.emit()


func _seed_progress() -> int:
	# the chart objective counts worlds already visited, so a pilot who has
	# been flying around does not have to start the count over
	if current_id() == "chart":
		return mini(int(current()["target"]), visited.size())
	return 0


func notify_mined(id: String, amount: int) -> void:
	if current_id() == "ferrite" and id == "ferrite":
		_add(amount)


func notify_beacon_built() -> void:
	beacon_built = true
	if current_id() == "beacon":
		_add(1)


func notify_beacon_reached() -> void:
	if beacon_reached:
		return
	beacon_reached = true
	if current_id() == "beacon":
		_add(1)


func notify_hostile_killed() -> void:
	if current_id() == "hunt":
		_add(1)


func notify_landed(seed_no: int) -> void:
	var had := visited.has(seed_no)
	visited[seed_no] = true
	if not had and current_id() == "chart":
		progress = mini(int(current()["target"]), visited.size())
		changed.emit()
		if progress >= int(current()["target"]):
			_finish()


func reset() -> void:
	index = 0
	progress = 0
	visited.clear()
	beacon_built = false
	beacon_reached = false
	changed.emit()


func to_dict() -> Dictionary:
	return {
		"index": index,
		"progress": progress,
		"visited": visited.keys(),
		"beacon_built": beacon_built,
		"beacon_reached": beacon_reached,
	}


func from_dict(d: Dictionary) -> void:
	index = clampi(int(d.get("index", 0)), 0, CHAIN.size())
	progress = int(d.get("progress", 0))
	visited.clear()
	for s in d.get("visited", []):
		visited[int(s)] = true
	beacon_built = bool(d.get("beacon_built", false))
	beacon_reached = bool(d.get("beacon_reached", false))
	changed.emit()
