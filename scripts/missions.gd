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
## The world the pylon was put down on. A half-built beacon belongs to that
## world and must not follow him to the next one.
var beacon_seed := -1
## How many systems the chart resolves in detail. Each signal beacon he reaches
## pushes it out by one, so the pylon pays off in information, not only in XP.
var chart_range := 4
var beacon_reached := false
## Lifetime counters. They only ever go up, and the contract board reads them
## instead of inventing a second set of numbers to track.
var total_mined := {}
var total_kills := 0
var total_beacons := 0
var contract_round := 0
var contracts: Array = []
## Worlds whose outpost cache has been emptied, keyed by planet seed.
var sites_looted := {}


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
	total_mined[id] = int(total_mined.get(id, 0)) + amount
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
	total_beacons += 1
	if beacon_reached:
		return
	beacon_reached = true
	if current_id() == "beacon":
		_add(1)


func notify_hostile_killed() -> void:
	total_kills += 1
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


## --- the contract board -------------------------------------------------
## After the seven links the board takes over: three standing contracts drawn
## from the counters that already exist, so nothing new has to be tracked.

const CONTRACT_POOL := [
	{"kind": "ore", "key": "ferrite", "verb": "Mine ferrite", "base": 30, "reward": {"plating": 1}},
	{"kind": "ore", "key": "carbon", "verb": "Mine carbon", "base": 24, "reward": {"cell": 1}},
	{"kind": "ore", "key": "sodium", "verb": "Mine sodium", "base": 18, "reward": {"cell": 1}},
	{"kind": "kill", "key": "", "verb": "Put down hostiles", "base": 4, "reward": {"ferrite": 25}},
	{"kind": "beacon", "key": "", "verb": "Reach signal beacons", "base": 2, "reward": {"sodium": 20}},
	{"kind": "worlds", "key": "", "verb": "Land on worlds", "base": 3, "reward": {"carbon": 20}},
]


func build_contracts() -> void:
	contracts.clear()
	var n := CONTRACT_POOL.size()
	for i in 3:
		var t: Dictionary = CONTRACT_POOL[(contract_round * 3 + i) % n]
		var need := int(t["base"]) * (contract_round + 1)
		contracts.append({
			"title": String(t["verb"]),
			"kind": String(t["kind"]),
			"key": String(t["key"]),
			"need": need,
			"reward": t["reward"].duplicate(),
			"reward_text": _contract_reward_text(t["reward"]),
		})
	changed.emit()


func _contract_reward_text(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for k in reward.keys():
		parts.append("%d %s" % [int(reward[k]), String(k).capitalize()])
	return ", ".join(parts)


func contract_progress(c: Dictionary) -> int:
	match String(c["kind"]):
		"ore":
			return mini(int(c["need"]), int(total_mined.get(String(c["key"]), 0)))
		"kill":
			return mini(int(c["need"]), total_kills)
		"beacon":
			return mini(int(c["need"]), total_beacons)
		"worlds":
			return mini(int(c["need"]), visited.size())
	return 0


func contract_line(c: Dictionary) -> String:
	return "%s   %d/%d" % [String(c["title"]), contract_progress(c), int(c["need"])]


func contracts_ready() -> bool:
	if contracts.is_empty():
		return false
	for c in contracts:
		if contract_progress(c) < int(c["need"]):
			return false
	return true


## The board pays out and turns over. Returns the reward to hand over, or {}.
func settle_contracts() -> Dictionary:
	if not contracts_ready():
		return {}
	var paid := {}
	for c in contracts:
		var r: Dictionary = c["reward"]
		for k in r.keys():
			paid[k] = int(paid.get(k, 0)) + int(r[k])
	contract_round += 1
	build_contracts()
	changed.emit()
	return paid


func reset() -> void:
	index = 0
	progress = 0
	visited.clear()
	beacon_built = false
	beacon_reached = false
	beacon_seed = -1
	changed.emit()


func to_dict() -> Dictionary:
	return {
		"index": index,
		"progress": progress,
		"visited": visited.keys(),
		"beacon_built": beacon_built,
		"beacon_seed": beacon_seed,
		"beacon_reached": beacon_reached,
		"chart_range": chart_range,
		"total_mined": total_mined,
		"total_kills": total_kills,
		"total_beacons": total_beacons,
		"contract_round": contract_round,
		"sites_looted": sites_looted.keys(),
	}


func from_dict(d: Dictionary) -> void:
	index = clampi(int(d.get("index", 0)), 0, CHAIN.size())
	progress = int(d.get("progress", 0))
	visited.clear()
	for s in d.get("visited", []):
		visited[int(s)] = true
	beacon_built = bool(d.get("beacon_built", false))
	beacon_seed = int(d.get("beacon_seed", -1))
	beacon_reached = bool(d.get("beacon_reached", false))
	chart_range = clampi(int(d.get("chart_range", 4)), 4, 11)
	total_mined.clear()
	var tm: Dictionary = d.get("total_mined", {})
	for k in tm.keys():
		total_mined[String(k)] = int(tm[k])
	total_kills = int(d.get("total_kills", 0))
	total_beacons = int(d.get("total_beacons", 0))
	contract_round = int(d.get("contract_round", 0))
	sites_looted.clear()
	for k in d.get("sites_looted", []):
		sites_looted[String(k)] = true
	if index >= CHAIN.size():
		build_contracts()
	changed.emit()
