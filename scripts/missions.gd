class_name MissionManager
extends Node
## The main mission chain: seven objectives that carry from planet to planet.
## The chain lives on the session, not on a world, so progress survives travel.

signal changed
signal objective_complete(index: int, title: String, reward_text: String)
signal chain_complete

const CHAIN := [
	{
		"id": "ferrite",
		"ore": "ferrite",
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
		"kill": true,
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
		"worlds": true,
		"title": "Chart the System",
		"objective": "Land on different worlds",
		"target": 3,
		"reward": {"carbon": 25, "sodium": 10},
		"reward_upgrade": "jet",
		"reward_text": "25 Carbon, 10 Sodium, Jet Thruster +1",
		"hint": "Board the ship and press M for the orbital chart",
	},
	{
		"id": "carbon",
		"ore": "carbon",
		"title": "Carbon Run",
		"objective": "Mine carbon on the surface",
		"target": 12,
		"reward": {"plating": 2, "cell": 1},
		"reward_upgrade": "blaster",
		"reward_text": "2 Plating, 1 Cell, Blaster Coils +1",
		"hint": "Carbon grows in the dark stands of growth, not the pale rock",
	},
	{
		"id": "cull",
		"kill": true,
		"title": "Deep Cull",
		"objective": "Put down more hostiles",
		# six, not ten: on a low-threat world only one or two hostiles are alive
		# at a time, and a link that waits on a respawn timer is a dead end
		"target": 6,
		"reward": {"ferrite": 40, "cell": 2},
		"reward_upgrade": "shield",
		"reward_text": "40 Ferrite, 2 Cells, Shield Matrix +1",
		"hint": "The hazard worlds carry more of them than Earth does",
	},
	{
		"id": "longhaul",
		"worlds": true,
		"title": "Long Haul",
		"objective": "Land on different worlds",
		"target": 8,
		"reward": {"sodium": 25, "cell": 3},
		"reward_upgrade": "jet",
		"reward_text": "25 Sodium, 3 Cells, Jet Thruster +1",
		"hint": "The chart is the way out: board the ship, then M",
	},
]

var index := 0
## The link he just cleared and what it paid, so the card can say where he is
## as well as what is next.
var last_title := ""
var last_reward := ""
var progress := 0
var visited := {}
var beacon_built := false
## How many systems the chart resolves in detail. Each signal beacon he reaches
## pushes it out by one, so the pylon pays off in information, not only in XP.
var chart_range := 4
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
	# a worlds objective counts what he has already charted, so a pilot who has
	# been flying around does not have to start the count over
	if bool(current().get("worlds", false)):
		return mini(int(current()["target"]), visited.size())
	return 0


func notify_mined(id: String, amount: int) -> void:
	if String(current().get("ore", "")) == id:
		_add(amount)


func notify_beacon_built() -> void:
	beacon_built = true
	if current_id() == "beacon":
		_add(1)


func notify_beacon_reached() -> void:
	# every pylon he walks to widens the chart, not only the first one
	if chart_range < 11:
		chart_range += 1
	if beacon_reached:
		return
	beacon_reached = true
	if current_id() == "beacon":
		_add(1)


func notify_hostile_killed() -> void:
	if bool(current().get("kill", false)):
		_add(1)


func notify_landed(seed_no: int) -> void:
	var had := visited.has(seed_no)
	visited[seed_no] = true
	if not had and bool(current().get("worlds", false)):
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
		"chart_range": chart_range,
	}


func from_dict(d: Dictionary) -> void:
	index = clampi(int(d.get("index", 0)), 0, CHAIN.size())
	progress = int(d.get("progress", 0))
	visited.clear()
	for s in d.get("visited", []):
		visited[int(s)] = true
	beacon_built = bool(d.get("beacon_built", false))
	beacon_reached = bool(d.get("beacon_reached", false))
	chart_range = clampi(int(d.get("chart_range", 4)), 4, 11)
	changed.emit()
