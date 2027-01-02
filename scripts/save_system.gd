class_name SaveSystem
extends Node
## JSON save in the user data folder: planet, position, vitals, satchel and
## which deposits have already been mined.

const SAVE_PATH := "user://pysky_save.json"
const TMP_PATH := "user://pysky_save.json.tmp"
const BAK_PATH := "user://pysky_save.json.bak"
const VERSION := 1


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(main) -> bool:
	var data := {
		"version": VERSION,
		"seed": main.seed_value,
		"course": main._course,
		"planet": main.world.planet.planet_name,
		"biome": main.world.planet.biome,
		"quality": main.settings.quality,
		"music_volume": main.settings.music_volume,
		"sfx_volume": main.settings.sfx_volume,
		"ambience_volume": main.settings.ambience_volume,
		"position": [main.player.global_position.x, main.player.global_position.y, main.player.global_position.z],
		"health": main.player.health,
		"shield": main.player.shield,
		"oxygen": main.player.oxygen,
		"fuel": main.player.fuel,
		"inventory": main.inventory.to_dict(),
		"mined": main.world.mined.keys(),
		"missions": main.missions.to_dict(),
		"upgrades": main.upgrades.to_dict(),
		"visited": main.visited.keys(),
		"deaths": main.deaths,
		"saved_at": Time.get_datetime_string_from_system(),
	}
	# the ship and a built beacon are things the player left somewhere, so they
	# have to come back where they were left
	if main.ship != null and is_instance_valid(main.ship):
		data["ship"] = [main.ship.global_position.x, main.ship.global_position.y, main.ship.global_position.z]
		data["ship_yaw"] = main.ship.rotation.y
	if main.beacon != null and is_instance_valid(main.beacon):
		data["beacon_at"] = [main.beacon.global_position.x, main.beacon.global_position.y, main.beacon.global_position.z]
	# The save is written to a scratch file first and only moved into place once
	# it is complete. Quitting or losing power in the middle of an autosave then
	# costs the last few minutes instead of the whole run: the old save is still
	# there, and the half-written one never becomes the save he loads.
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	var check := FileAccess.open(TMP_PATH, FileAccess.READ)
	if check == null:
		return false
	var written := check.get_as_text()
	check.close()
	if not (JSON.parse_string(written) is Dictionary):
		# a truncated or broken write never replaces a save that works
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))
		return false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK_PATH))
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(BAK_PATH))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(TMP_PATH), ProjectSettings.globalize_path(SAVE_PATH))
	return FileAccess.file_exists(SAVE_PATH)


func read_save() -> Dictionary:
	var data := _read_path(SAVE_PATH)
	if data.is_empty():
		# the write was interrupted before the new save landed, so the copy from
		# before it is the run he gets back
		data = _read_path(BAK_PATH)
	return data


func _read_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	return {}


func load_game(main) -> bool:
	var data := read_save()
	if data.is_empty():
		return false
	main.seed_value = int(data.get("seed", main.seed_value))
	main._course = int(data.get("course", main._course))
	main.settings.set_quality(int(data.get("quality", 1)))
	main.settings.music_volume = clampf(float(data.get("music_volume", main.settings.music_volume)), 0.0, 1.0)
	main.settings.sfx_volume = clampf(float(data.get("sfx_volume", main.settings.sfx_volume)), 0.0, 1.0)
	main.settings.ambience_volume = clampf(float(data.get("ambience_volume", main.settings.ambience_volume)), 0.0, 1.0)
	if main.audio != null:
		main.audio.apply_volumes()
	main.rebuild_world(main.seed_value)
	main.visited.clear()
	var visited_list = data.get("visited", [])
	if visited_list is Array:
		for v in visited_list:
			main.visited[String(v)] = true
	main.world.mined.clear()
	var mined_list = data.get("mined", [])
	if mined_list is Array:
		for m in mined_list:
			main.world.mined[String(m)] = true
	# regenerate the streamed chunks so already-mined deposits stay gone
	main.world.clear_chunks()
	main.inventory.from_dict(data.get("inventory", {}))
	if data.has("missions"):
		main.missions.from_dict(data["missions"])
	# how many suits he has lost is part of the run, not of the moment
	main.deaths = int(data.get("deaths", 0))
	if data.has("upgrades"):
		main.upgrades.from_dict(data["upgrades"])
		main.upgrades.apply(main.player, main.player.blaster)
	var sp = data.get("ship", null)
	if sp is Array and sp.size() == 3 and main.ship != null and is_instance_valid(main.ship):
		main.ship.global_position = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
		main.ship.rotation.y = float(data.get("ship_yaw", main.ship.rotation.y))
		# the save can be written mid-flight or halfway down a landing, so the
		# hull comes back parked and the pilot on his feet rather than carrying
		# a half-finished descent into a world that has just been rebuilt
		main.ship.settle_after_load()
	# a reload always puts him on his feet: whatever he was sitting in when the
	# save was written, the game comes back with him standing in the world
	if main.player != null:
		main.player.in_ship = false
		if main.player.visual:
			main.player.visual.visible = true
		main.player.look_enabled = true
	var bp = data.get("beacon_at", null)
	if bp is Array and bp.size() == 3 and main.missions.beacon_built and not main.missions.beacon_reached:
		main._place_beacon(Vector3(float(bp[0]), float(bp[1]), float(bp[2])), false)
	var pos = data.get("position", null)
	if pos is Array and pos.size() == 3:
		main.player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	main.player.health = float(data.get("health", 100.0))
	# shield and oxygen were never written down, so a reload handed him a full
	# shield and a full tank whatever he had actually left
	main.player.shield = float(data.get("shield", main.player.max_shield))
	main.player.oxygen = float(data.get("oxygen", main.player.max_oxygen))
	main.player.shield_changed.emit(main.player.shield, main.player.max_shield)
	main.player.oxygen_changed.emit(main.player.oxygen, main.player.max_oxygen)
	main.player.fuel = float(data.get("fuel", 100.0))
	main._last_save_msec = Time.get_ticks_msec()
	main.player.health_changed.emit(main.player.health, main.player.MAX_HEALTH)
	main.player.fuel_changed.emit(main.player.fuel, main.player.MAX_FUEL)
	return true
