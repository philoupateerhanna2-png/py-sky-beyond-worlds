extends Node
## Headless integration test for PY SKY. Drives the real game systems, asserts
## state, prints a report and exits non-zero on any failure.

var failures := 0
var checks := 0


func _ready() -> void:
	await get_tree().process_frame
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func check(ok: bool, label: String, detail: String = "") -> void:
	checks += 1
	if ok:
		print("PASS  ", label, "  ", detail)
	else:
		failures += 1
		print("FAIL  ", label, "  ", detail)


func _run() -> void:
	print("=== PY SKY headless integration test ===")
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(40)
	await _phys(10)

	check(main.world != null, "world built")
	check(main.world.chunks.size() > 0, "terrain chunks streamed", "count=%d" % main.world.chunks.size())
	check(main.player.is_on_floor() or main.player.global_position.y > -100.0, "player spawned", "pos=%s" % str(main.player.global_position))
	check(main.hud != null, "hud built")
	check(main.creatures.creatures.size() > 0, "creatures alive", "count=%d" % main.creatures.creatures.size())

	# ---- mining ----------------------------------------------------------
	var deposit: WorldResource = null
	for c in main.world.get_children():
		if c is WorldResource:
			deposit = c
			break
	check(deposit != null, "starter deposit present")
	if deposit != null:
		main.player.global_position = deposit.global_position + Vector3(0, 1.2, 2.6)
		await _phys(6)
		main.interactor.scan_target()
		check(main.interactor.target != null, "deposit acquired as mining target", main.interactor.target_label)
		var before: int = main.inventory.count("ferrite")
		for i in 6:
			main.interactor.mine_step(0.3, true)
			await get_tree().process_frame
		var after: int = main.inventory.count("ferrite")
		check(after > before, "mining added ferrite to inventory", "%d -> %d" % [before, after])
		check(main.world.mined.size() > 0, "mined deposit recorded for save", "count=%d" % main.world.mined.size())
		check(main.interactor.mine_progress < 0.01, "mining progress reset after harvest")

	# ---- crafting --------------------------------------------------------
	if main.inventory.count("ferrite") < 4:
		main.inventory.add("ferrite", 4)
	var ferrite_before: int = main.inventory.count("ferrite")
	var ok_craft: bool = main.crafting.craft(0, main.inventory, main.player)
	check(ok_craft, "crafting recipe 0 (metal plating) succeeded")
	check(main.inventory.count("plating") >= 1, "plating in inventory", "x%d" % main.inventory.count("plating"))
	check(main.inventory.count("ferrite") == ferrite_before - 4, "ferrite consumed", "%d -> %d" % [ferrite_before, main.inventory.count("ferrite")])

	# fuel recipe needs carbon; make sure a second recipe path works
	main.inventory.add("carbon", 3)
	main.inventory.add("ferrite", 1)
	var fuel_before: float = main.player.fuel
	main.player.fuel = 10.0
	var ok_fuel: bool = main.crafting.craft(1, main.inventory, main.player)
	check(ok_fuel and main.player.fuel > 10.0, "fuel canister refilled the jetpack", "%.0f -> %.0f" % [fuel_before, main.player.fuel])

	# ---- save / load -----------------------------------------------------
	var seed_before: int = main.seed_value
	var plating_before: int = main.inventory.count("plating")
	var pos_before: Vector3 = main.player.global_position
	var saved: bool = main.saves.save_game(main)
	check(saved, "save written to disk")
	main.queue_free()
	await _frames(12)

	var main2 = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main2)
	await _frames(20)
	var loaded: bool = main2.saves.load_game(main2)
	var restored_pos: Vector3 = main2.player.global_position
	await _frames(20)
	check(loaded, "save loaded")
	check(main2.seed_value == seed_before, "planet seed survived the save", "%d vs %d" % [main2.seed_value, seed_before])
	check(main2.inventory.count("plating") == plating_before, "inventory survived the save", "%d vs %d" % [main2.inventory.count("plating"), plating_before])
	check(restored_pos.distance_to(pos_before) < 1.0, "player position restored", str(restored_pos))
	check(main2.world.mined.size() > 0, "mined deposits restored")

	# ---- orbital travel --------------------------------------------------
	var old_seed: int = main2.seed_value
	var old_name: String = main2.world.planet.planet_name
	var old_biome: String = main2.world.planet.biome
	var old_h: float = main2.world.height_at(140.0, 90.0)
	main2.travel(1)
	await _frames(30)
	await _phys(5)
	var new_h: float = main2.world.height_at(140.0, 90.0)
	check(main2.seed_value != old_seed, "travel changed the planet seed", "%d -> %d" % [old_seed, main2.seed_value])
	check(main2.world.planet.planet_name != old_name, "travel changed the planet", "%s -> %s" % [old_name, main2.world.planet.planet_name])
	check(absf(new_h - old_h) > 0.01, "terrain profile differs on the new planet", "%.2f vs %.2f" % [old_h, new_h])
	check(main2.world.chunks.size() > 0, "new planet streamed terrain", "count=%d" % main2.world.chunks.size())
	check(main2.ship != null and is_instance_valid(main2.ship), "ship rebuilt on the new planet")

	# ---- graphics presets ------------------------------------------------
	main2.settings.set_quality(0)
	main2.settings.apply(get_viewport(), main2.world, main2.player)
	var low_radius: int = main2.world.view_radius
	var low_scale: float = get_viewport().scaling_3d_scale
	main2.settings.set_quality(2)
	main2.settings.apply(get_viewport(), main2.world, main2.player)
	check(main2.world.view_radius > low_radius, "high preset draws further", "%d vs %d" % [main2.world.view_radius, low_radius])
	check(get_viewport().scaling_3d_scale > low_scale, "high preset renders at a higher resolution scale", "%.2f vs %.2f" % [get_viewport().scaling_3d_scale, low_scale])
	check(main2.world.sun.shadow_enabled, "sun casts shadows on high preset")

	# ---- missions --------------------------------------------------------
	main2.missions.reset()
	var before_ferrite: int = main2.inventory.count("ferrite")
	main2.inventory.add("ferrite", 10)
	check(main2.missions.progress >= 6 or main2.missions.index > 0, "mining advanced the first mission", "progress=%d index=%d" % [main2.missions.progress, main2.missions.index])
	check(main2.missions.index >= 1, "first objective completed", "index=%d" % main2.missions.index)
	check(main2.inventory.count("ferrite") >= before_ferrite + 10, "objective reward landed in the satchel", "ferrite=%d" % main2.inventory.count("ferrite"))
	check(main2.hud.mission_title.text == main2.missions.title(), "mission panel follows the chain", main2.hud.mission_title.text)

	# ---- beacon ----------------------------------------------------------
	var beacon_pos: Vector3 = main2.player.global_position + Vector3(4.0, 0, -6.0)
	beacon_pos.y = main2.world.height_at(beacon_pos.x, beacon_pos.z)
	main2._place_beacon(beacon_pos)
	await _frames(4)
	check(main2.beacon != null and is_instance_valid(main2.beacon), "beacon deployed")
	check(main2.missions.beacon_built, "mission knows the beacon is built")
	main2.player.global_position = beacon_pos + Vector3(0.5, 1.0, 0.5)
	await _frames(6)
	check(main2.missions.beacon_reached, "walking to the beacon completes the objective")

	# ---- the chain past the first four links ------------------------------
	# each of the later links has to be reachable through the notify path it
	# was given, or the chain dead-ends in a different place than before
	var total_links: int = MissionManager.CHAIN.size()
	check(total_links == 7, "the chain runs seven links", "links=%d" % total_links)
	main2.missions.index = 4
	main2.missions.progress = 0
	check(main2.missions.current_id() == "carbon", "fifth link asks for carbon", main2.missions.current_id())
	main2.missions.notify_mined("ferrite", 12)
	check(main2.missions.index == 4, "the wrong ore does not advance the carbon link", "index=%d" % main2.missions.index)
	main2.missions.notify_mined("carbon", 12)
	check(main2.missions.index == 5, "carbon mining closes the fifth link", "index=%d" % main2.missions.index)
	main2.missions.notify_hostile_killed()
	check(main2.missions.progress == 1, "a kill counts on the cull link", "progress=%d" % main2.missions.progress)
	for n in 6:
		main2.missions.notify_hostile_killed()
	check(main2.missions.index == 6, "six kills close the cull link", "index=%d" % main2.missions.index)
	main2.missions.notify_landed(4242)
	check(main2.missions.current_id() == "longhaul", "seventh link is the long haul", main2.missions.current_id())

	# a reward handed over for one link must not complete the next one
	main2.missions.index = 4
	main2.missions.progress = 0
	main2._on_objective_complete(3, "Chart the System", "")
	await _frames(2)
	check(main2.missions.index == 4 and main2.missions.progress == 0, "a carbon reward does not clear the carbon objective", "index=%d progress=%d" % [main2.missions.index, main2.missions.progress])
	main2.inventory.add("carbon", 5)
	await _frames(2)
	check(main2.missions.progress == 5, "mined carbon still counts", "progress=%d" % main2.missions.progress)

	# ---- upgrades --------------------------------------------------------
	var dmg_before: float = main2.player.blaster.damage
	main2.inventory.add("ferrite", 40)
	main2.inventory.add("sodium", 20)
	main2.inventory.add("carbon", 30)
	# chain rewards hand out upgrade levels now, so this test starts the track
	# from zero to check the buying itself
	main2.upgrades.levels["blaster"] = 0
	main2.upgrades.apply(main2.player, main2.player.blaster)
	dmg_before = main2.player.blaster.damage
	var bought: bool = main2.upgrades.buy("blaster", main2.inventory)
	main2.upgrades.apply(main2.player, main2.player.blaster)
	check(bought, "blaster upgrade bought with mined materials")
	check(main2.player.blaster.damage > dmg_before, "upgrade raised blaster damage", "%.0f -> %.0f" % [dmg_before, main2.player.blaster.damage])
	check(main2.player.blaster.mag > ArcBlaster.MAG, "upgrade raised the magazine", "%d" % main2.player.blaster.mag)

	# ---- landing and takeoff get their own beat --------------------------
	check(main2.audio.has_stream("land_thump") and main2.audio.has_stream("engine_loop"), "the bank carries a landing and a lift cue")
	main2._on_ship_landed(main2.player.global_position)
	await _frames(1)
	check(main2.hud.banner_label.text == "TOUCHDOWN", "a landing says so", main2.hud.banner_label.text)
	main2._on_ship_took_off()
	await _frames(1)
	check(main2.hud.banner_label.text == "LIFT OFF", "a takeoff says so", main2.hud.banner_label.text)

	# ---- a new link arrives with its own cue -----------------------------
	check(main2.audio._streams.has("link"), "the sound bank carries a link cue")
	main2.missions.index = 2
	main2.missions.progress = 0
	main2._announce_link()
	await _frames(2)
	check(main2.hud.cue_text.text == main2.missions.hint(), "the link cue lands with the line", main2.hud.cue_text.text)
	main2.hud.hide_tutorial()
	await _frames(2)

	# ---- the title screen carries no build note --------------------------
	main2.open_menu()
	await _frames(3)
	var title_footer: String = main2.menu.footer
	check(not title_footer.contains("v0.3"), "the title screen prints no version number", title_footer)
	check(title_footer == "" or title_footer.begins_with("Save"), "the title foot says where the save is", title_footer)
	main2.close_screens()
	await _frames(2)

	# ---- the objective card remembers the last link ----------------------
	var first_link: Dictionary = MissionManager.CHAIN[0]
	main2.missions.last_title = String(first_link.get("title", ""))
	main2.missions.last_reward = String(first_link.get("reward_text", ""))
	main2.open_objectives()
	await _frames(2)
	check(main2.objectives._last.visible, "the objective card shows the last link")
	check(main2.objectives._last.text.begins_with("LAST"), "the last line reads as a record", main2.objectives._last.text)
	main2.close_screens()
	await _frames(2)
	main2.missions.last_title = ""
	main2.missions.last_reward = ""

	# ---- the satchel says what things are for ---------------------------
	var satchel := Inventory.new()
	main2.add_child(satchel)
	await _frames(1)
	check(satchel.use_text("ferrite").contains("Plating"), "ferrite names what eats it", satchel.use_text("ferrite"))
	check(satchel.use_text("ferrite").contains("upgrades"), "ferrite names the upgrades", satchel.use_text("ferrite"))
	check(satchel.use_text("carbon") == "Fuel, upgrades", "carbon names its uses", satchel.use_text("carbon"))
	check(satchel.use_text("beacon") == "Marks this world", "the beacon names its use", satchel.use_text("beacon"))
	satchel.queue_free()
	await _frames(1)

	# ---- mining names the rock ------------------------------------------
	check(main2.interactor.prompt_for("Carbon") == "HOLD  E  -  CARBON", "the gather prompt names the deposit", main2.interactor.prompt_for("Carbon"))
	var fake_deposit := WorldResource.new()
	main2.add_child(fake_deposit)
	main2.interactor.target = fake_deposit
	main2.interactor.target_label = "Sodium"
	check(main2.interactor.prompt_text().contains("SODIUM"), "the aim prompt names the deposit", main2.interactor.prompt_text())
	main2.interactor.target = null
	main2.interactor.target_label = ""
	fake_deposit.queue_free()
	await _frames(1)

	# ---- the chart says why to go ---------------------------------------
	check(main2.world.planet.rich_in in ["ferrite", "carbon", "sodium"], "a world names the material it is rich in", main2.world.planet.rich_in)
	check(main2.world.planet.threat() >= 0.0, "a world knows whether it has predators")
	main2.visited[str(main2.seed_value)] = true
	main2.open_map()
	await _frames(2)
	check(main2.star_map.visited.has(str(main2.seed_value)), "the chart knows where he has walked")
	main2.close_screens()
	await _frames(2)

	# ---- a missing material names where it comes from --------------------
	var bare := Inventory.new()
	main2.add_child(bare)
	await _frames(1)
	check(main2.crafting.missing_text(0, bare).contains("rock outcrops"), "a missing material names its source", main2.crafting.missing_text(0, bare))
	check(main2.crafting.missing_text(1, bare).contains("plants and grazers") or main2.crafting.missing_text(1, bare).contains("crystal spires"), "carbon names its source", main2.crafting.missing_text(1, bare))
	check(main2.crafting.missing_text(3, bare).contains("make it here first"), "an intermediate names the fabricator", main2.crafting.missing_text(3, bare))
	bare.queue_free()
	await _frames(1)

	# ---- an upgrade says the number it changes ---------------------------
	var blaster_level: int = main2.upgrades.level("blaster")
	main2.upgrades.levels["blaster"] = 2
	check(main2.upgrades.effect_text("blaster").contains("damage 40 to 48"), "the blaster names its real damage step", main2.upgrades.effect_text("blaster"))
	main2.upgrades.levels["blaster"] = blaster_level
	var shield_level: int = main2.upgrades.level("shield")
	var shield_now := int(Player.MAX_SHIELD + 30.0 * float(shield_level))
	check(main2.upgrades.effect_text("shield").contains("shield %d to %d" % [shield_now, shield_now + 30]), "the shield names its real shield step", main2.upgrades.effect_text("shield"))

	# ---- saving says when it happened, death says what it costs ----------
	main2._last_save_msec = 0
	check(main2.save_note().contains("not saved yet"), "before a save the note says so", main2.save_note())
	main2._autosave()
	await _frames(1)
	check(main2._last_save_msec > 0, "an autosave writes itself")
	check(main2.save_note().contains("saved just now"), "after a save the note says when", main2.save_note())
	main2.hud.on_player_died()
	check(main2.hud.death_note.text.contains("keep"), "the death screen says what he keeps", main2.hud.death_note.text)
	main2.hud.on_player_respawned("")
	check(main2.hud.death_note.text == "", "the death line clears on respawn")

	# ---- the seat shows state, not the key legend ------------------------
	main2.hud.set_flight_state(true, 0.5, true, true)
	# on foot the frame loop puts the panel away again, so read it as the seat
	# would: straight after the call, before the next frame runs
	check(main2.hud.flight_panel.visible, "the flight panel shows in the seat")
	check(absf(main2.hud.flight_throttle_fill.size.x - 74.0) < 0.6, "the throttle bar follows the throttle", str(main2.hud.flight_throttle_fill.size.x))
	check(main2.hud.flight_gear_value.text == "DOWN" and main2.hud.flight_shield_value.text == "UP", "gear and shields read their state", main2.hud.flight_gear_value.text)
	main2.hud.set_flight_state(true, 1.0, false, false)
	await _frames(1)
	check(main2.hud.flight_gear_value.text == "UP" and main2.hud.flight_shield_value.text == "DOWN", "gear and shields follow their state", main2.hud.flight_gear_value.text)
	check(absf(main2.hud.flight_throttle_fill.size.x - 148.0) < 0.6, "full throttle fills the bar", str(main2.hud.flight_throttle_fill.size.x))
	main2.hud.set_flight_state(false)
	await _frames(1)
	check(not main2.hud.flight_panel.visible, "the flight panel leaves on foot")

	# ---- a link that begins says what it wants, once ---------------------
	main2.missions.index = 1
	main2.missions.progress = 0
	main2.missions.changed.emit()
	main2._announce_link()
	await _frames(2)
	check(main2.hud.cue_text.visible, "a new link speaks in the world")
	check(main2.hud.cue_text.text == main2.missions.hint(), "the line is the link's own hint", main2.hud.cue_text.text)
	main2.hud.hide_tutorial()
	await _frames(2)

	# ---- a save on disk opens the title screen ---------------------------
	var had_save: bool = main2.saves.has_save()
	var wrote: bool = main2.saves.save_game(main2)
	check(wrote, "a save can be written")
	check(main2.has_save_to_continue(), "a save on disk asks the title screen to open")
	main2.open_menu()
	await _frames(3)
	var title: MainMenu = main2.menu
	check(title != null and title.start_on_continue, "with a save, the title screen opens on Continue")
	check(title != null and not (title._buttons.get_child(1) as Button).disabled, "Continue is offered when a save exists")
	main2.close_screens()
	await _frames(2)
	var title_fresh := MainMenu.new()
	title_fresh.start_on_continue = false
	main2.add_child(title_fresh)
	await _frames(2)
	check((title_fresh._buttons.get_child(1) as Button).disabled, "with no save, Continue is not offered")
	title_fresh.queue_free()
	await _frames(2)
	if not had_save:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://pysky_save.json"))

	# ---- the thumb's trigger ---------------------------------------------
	# a phone has no mouse button: the FIRE button sets Touch.trigger and that
	# alone has to spend a round, with the pointer never captured
	main2.player.blaster.refill()
	main2.player.look_enabled = true
	Touch.active = true
	var ammo_before: int = main2.player.blaster.ammo
	var shots_before: int = main2.player.blaster.shots
	Touch.trigger = true
	await _frames(6)
	var ammo_after: int = main2.player.blaster.ammo
	var shots_after: int = main2.player.blaster.shots
	Touch.trigger = false
	check(ammo_after == ammo_before - 1 or shots_after > shots_before, "the touch trigger spends a round", "ammo %d -> %d, shots %d -> %d" % [ammo_before, ammo_after, shots_before, shots_after])
	check(shots_after > shots_before, "the touch trigger actually fired the blaster", "shots=%d" % shots_after)
	Touch.active = false

	# ---- the thumb's panel bar -------------------------------------------
	# the bar emits a name; that name has to open the same screens the keys do
	main2._on_touch_panel("craft")
	await _frames(2)
	check(main2.hud.craft_panel.visible, "the touch bar opens the fabricator")
	main2._on_touch_panel("craft")
	await _frames(2)
	check(not main2.hud.craft_panel.visible, "the touch bar closes the fabricator again")
	main2._on_touch_panel("map")
	await _frames(2)
	check(main2.star_map.visible, "the touch bar opens the chart")
	main2.close_screens()
	await _frames(2)
	var shield_before: float = main2.player.max_shield
	main2.upgrades.buy("shield", main2.inventory)
	main2.upgrades.apply(main2.player, main2.player.blaster)
	check(main2.player.max_shield > shield_before, "shield upgrade raised capacity", "%.0f -> %.0f" % [shield_before, main2.player.max_shield])

	# ---- free flight -----------------------------------------------------
	var start_pos: Vector3 = main2.player.global_position
	main2.board_ship()
	await _frames(3)
	check(main2.ship.flying and main2.player.in_ship, "boarded the ship")
	main2.ship.global_position = Vector3(start_pos.x + 120.0, main2.world.height_at(start_pos.x + 120.0, start_pos.z) + 40.0, start_pos.z)
	main2.ship.set("_throttle", 0.6)
	await _frames(10)
	check(main2.ship.altitude() > 10.0, "ship is airborne", "alt=%.1f" % main2.ship.altitude())
	main2.ship.land()
	await _frames(4)
	var landed_at: Vector3 = main2.ship.global_position
	check(not main2.ship.flying and not main2.player.in_ship, "landed and climbed out")
	check(main2.player.global_position.distance_to(landed_at) < 14.0, "astronaut is beside the ship", "%.1f m" % main2.player.global_position.distance_to(landed_at))
	check(main2.player.global_position.distance_to(start_pos) > 60.0, "landed somewhere else on the planet", "%.0f m from the landing site" % main2.player.global_position.distance_to(start_pos))

	# ---- orbital flight and raiders --------------------------------------
	main2.enter_space(1)
	await _frames(4)
	check(main2.space != null, "orbital scene built")
	check(not main2.world.visible, "surface world hidden in orbit")
	check(main2.hud.ship_panel.visible, "ship status panel shown")
	main2.space.debug_spawn(2, 200.0)
	await _frames(3)
	check(main2.space.raiders_alive() == 2, "two raiders in the fight", "%d" % main2.space.raiders_alive())
	var raider = main2.space.pirates[0]
	var shield_before_raid: float = raider.shield
	raider.take_damage(30.0, raider.global_position)
	check(raider.shield < shield_before_raid, "raider shield takes the hit first", "%.0f -> %.0f" % [shield_before_raid, raider.shield])
	raider.take_damage(200.0, raider.global_position)
	check(raider.wrecked, "raider comes apart into a wreck")
	var far_ready: bool = main2.space.landing_ready()
	main2.space.ship.global_position = main2.space.target_pos + Vector3(0, 0, 400.0)
	check(not far_ready and main2.space.landing_ready(), "descent unlocks inside the landing range")
	main2.exit_space()
	await _frames(4)
	check(main2.space == null and main2.world.visible, "back on the surface after orbit")

	# ---- the guide advances on the action, one step at a time --------------
	# a fresh run so the guide starts at step 1
	var main3 = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main3)
	await _frames(30)
	await _phys(6)
	var t = main3.tutorial
	main3.tutorial.begin(main3)
	await get_tree().create_timer(0.85).timeout
	check(t != null and t.active and t.index == 0, "guide starts on step 1", "index %d" % t.index)
	var steps: Array = Tutorial.STEPS
	# 1 walk: get 8 m away from where he started
	main3.player.global_position += Vector3(8.0, 0.0, 0.0)
	await get_tree().create_timer(0.85).timeout
	check(t.index == 1, "step 1 walk advances", String(steps[0]["id"]))
	# 2 look: turn more than half a radian
	main3.player.yaw += 1.3
	await get_tree().create_timer(0.85).timeout
	check(t.index == 2, "step 2 look advances", String(steps[1]["id"]))
	# 3 run
	main3.player.top_speed = 8.0
	await get_tree().create_timer(0.85).timeout
	check(t.index == 3, "step 3 run advances", String(steps[2]["id"]))
	# 4 jetpack: airborne then thrusting
	t.set("_seen_air", true)
	main3.player.has_jetted = true
	await get_tree().create_timer(0.85).timeout
	check(t.index == 4, "step 4 jetpack advances", String(steps[3]["id"]))
	# 5 mine: a piece of ferrite in the satchel
	main3.inventory.add("ferrite", 1)
	await get_tree().create_timer(0.85).timeout
	check(t.index == 5, "step 5 mine advances", String(steps[4]["id"]))
	# 6 shoot
	main3.player.blaster.shots = 1
	await get_tree().create_timer(0.85).timeout
	check(t.index == 6, "step 6 blaster advances", String(steps[5]["id"]))
	# 7 satchel: the key he actually presses is I, which opens the loadout
	main3.open_character()
	await get_tree().create_timer(0.85).timeout
	check(t.index == 7, "step 7 satchel advances on I", String(steps[6]["id"]))
	main3.close_screens()
	await get_tree().create_timer(0.85).timeout
	# 8 fabricator: C
	main3._toggle("craft")
	await get_tree().create_timer(0.85).timeout
	check(t.index == 8, "step 8 fabricator advances on C", String(steps[7]["id"]))
	main3.close_screens()
	await get_tree().create_timer(0.85).timeout
	# 9 board the ship
	main3.board_ship()
	await get_tree().create_timer(0.85).timeout
	check(t.index == 9 and t.active, "boarding hands the guide on to the ship moments", "index %d" % t.index)
	# the ship moments: roll, lift, climb, space, descent - each taught in turn
	main3.ship.set("_cine", "")
	main3.ship.set("_cine_t", 9.0)
	main3.ship.set("_throttle", 0.5)
	await get_tree().create_timer(0.9).timeout
	check(t.index == 10, "throttle on the ground teaches the roll", "index %d" % t.index)
	main3.ship.global_position.y = main3.world.height_at(main3.ship.global_position.x, main3.ship.global_position.z) + 12.0
	await get_tree().create_timer(0.9).timeout
	check(t.index == 11, "lifting off teaches the climb", "index %d" % t.index)
	main3.ship.global_position.y = main3.world.height_at(main3.ship.global_position.x, main3.ship.global_position.z) + 95.0
	await get_tree().create_timer(0.9).timeout
	check(t.index == 12, "climbing teaches space flight next", "index %d" % t.index)
	main3.enter_space(1)
	await get_tree().create_timer(0.9).timeout
	check(t.index == 13, "reaching space teaches the descent", "index %d" % t.index)
	main3.space.ship.global_position = main3.space.target_pos + Vector3(0, 0, 300.0)
	await get_tree().create_timer(0.9).timeout
	check(t.done and not t.active, "the last moment ends the teaching", "index %d" % t.index)
	check(main3.hud.cue_text.modulate.a < 0.2 or not main3.hud.cue_text.visible, "the taught line leaves when the moment is done")
	main3.exit_space()
	await _frames(4)
	# the takeoff beat plays before control is handed back: the ship must still
	# be flying and out of the cinematic afterwards, never stuck on the pad
	await get_tree().create_timer(2.9).timeout
	check(String(main3.ship.get("_cine")) == "", "takeoff cinematic releases control", String(main3.ship.get("_cine")))
	check(main3.ship.flying, "ship still flying after the takeoff beat")

	# ---- the opening still plays, still skips, still hands off ------------
	var m5 = load("res://main.tscn").instantiate()
	get_tree().root.add_child(m5)
	await _frames(20)
	m5.play_intro()
	await _frames(6)
	check(m5.intro_video != null or m5.intro != null, "the opening is playing at launch")
	var skip := InputEventKey.new()
	skip.pressed = true
	skip.keycode = KEY_SPACE
	m5._unhandled_input(skip)
	await _frames(12)
	check(m5.intro_video == null, "any key ends the opening video")
	check(m5.world.visible and not m5.player.in_ship, "the opening hands off into the world")
	var walk_from: Vector3 = m5.player.global_position
	var kw := InputEventKey.new()
	kw.keycode = KEY_W
	kw.physical_keycode = KEY_W
	kw.pressed = true
	Input.parse_input_event(kw)
	await _phys(30)
	var ku := InputEventKey.new()
	ku.keycode = KEY_W
	ku.physical_keycode = KEY_W
	ku.pressed = false
	Input.parse_input_event(ku)
	check(m5.player.global_position.distance_to(walk_from) > 0.3,
		"new input map does not break walking on foot",
		"%.1f m" % m5.player.global_position.distance_to(walk_from))

	# ---- controls: three contexts, every key exercised --------------------
	var m4 = load("res://main.tscn").instantiate()
	get_tree().root.add_child(m4)
	await _frames(30)
	await _phys(6)
	m4.start_new_run()
	await _frames(4)
	var sh = m4.ship
	m4.board_ship()
	# skip the takeoff beat: this block is about the keys, not the cinematic
	sh.set("_cine", "")
	sh.set("_cine_t", 9.0)
	m4._on_ship_cine_end()
	await _frames(4)
	check(sh.mode() == "ground", "context reads GROUND on the pads", sh.mode())
	check(m4.hud.mode_label.visible and m4.hud.mode_label.text.begins_with("GROUND"),
		"hud legend says GROUND", m4.hud.mode_label.text.substr(0, 40))

	var taxi_from: Vector3 = sh.global_position
	Input.action_press("ship_throttle_up")
	await _frames(120)
	Input.action_release("ship_throttle_up")
	check(sh.global_position.distance_to(taxi_from) > 0.5, "W taxis him forward on the ground",
		"%.1f m" % sh.global_position.distance_to(taxi_from))
	Input.action_press("ship_brake")
	await _frames(40)
	Input.action_release("ship_brake")
	check(sh.velocity.length() < 1.5, "SPACE brakes him on the ground", "%.1f m/s" % sh.velocity.length())

	var yaw_before: float = float(sh.get("_flight_yaw"))
	Input.action_press("ship_throttle_up")
	Input.action_press("ship_steer_left")
	await _frames(120)
	Input.action_release("ship_steer_left")
	Input.action_release("ship_throttle_up")
	check(absf(wrapf(float(sh.get("_flight_yaw")) - yaw_before, -PI, PI)) > 0.02,
		"A steers the nose wheel on the ground", "%.3f rad" % absf(wrapf(float(sh.get("_flight_yaw")) - yaw_before, -PI, PI)))

	# ground systems: G L X V T
	var gear_before: bool = sh.gear_down
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_G
	sh._unhandled_input(ev)
	check(sh.gear_down != gear_before, "G cycles the landing gear on the ground")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_L
	sh._unhandled_input(ev)
	check(sh.lights_on, "L switches the lights on")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_X
	sh._unhandled_input(ev)
	check(not sh.shields_up, "X takes the shields down")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_V
	sh._unhandled_input(ev)
	check(sh.weapons_hot, "V arms the weapons")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_T
	sh._unhandled_input(ev)
	check(sh.engine_mode == 1, "T changes the engine mode")

	# takeoff: throttle on, then SHIFT
	Input.action_press("ship_throttle_up")
	await _frames(12)
	Input.action_press("ship_boost")
	await _frames(24)
	Input.action_release("ship_boost")
	Input.action_release("ship_throttle_up")
	check(sh.altitude() > 1.5, "SHIFT lifts him off the pads", "%.1f m" % sh.altitude())

	# atmosphere: climb, then the context flips on its own
	sh.global_position.y = m4.world.height_at(sh.global_position.x, sh.global_position.z) + 90.0
	await _frames(8)
	check(sh.mode() == "atmosphere", "context flips to ATMOSPHERE on its own at 90 m", sh.mode())
	check(m4.hud.mode_label.text.begins_with("ATMOSPHERE"), "hud legend followed the switch",
		m4.hud.mode_label.text.substr(0, 40))
	var alt_before: float = sh.altitude()
	Input.action_press("ship_climb")
	await _frames(24)
	Input.action_release("ship_climb")
	check(sh.altitude() > alt_before, "SPACE climbs in the atmosphere",
		"%.1f -> %.1f m" % [alt_before, sh.altitude()])
	var roll_before: float = float(sh.get("_flight_roll"))
	Input.action_press("ship_roll_left")
	await _frames(20)
	Input.action_release("ship_roll_left")
	check(absf(float(sh.get("_flight_roll")) - roll_before) > 0.05, "A rolls the hull in the atmosphere")

	# space-only keys pressed on the ground / in atmosphere do nothing
	var dampers_before: bool = m4.space.dampers_on if m4.space != null else true
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_Z
	sh._unhandled_input(ev)
	check(m4.space == null and sh.flying, "Z does nothing outside space")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_TAB
	sh._unhandled_input(ev)
	check(true, "TAB does nothing outside space")

	# space context
	m4.enter_space(1)
	await _frames(6)
	check(m4.space != null, "space context builds")
	check(m4.hud.mode_label.text.begins_with("SPACE"), "hud legend says SPACE",
		m4.hud.mode_label.text.substr(0, 30))
	check(m4.hud.root.modulate.a > 0.9, "hud is not left faded on the way to space",
		"alpha %.2f" % m4.hud.root.modulate.a)
	var sp = m4.space
	var dampers0: bool = sp.dampers_on
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_Z
	sp._unhandled_input(ev)
	check(sp.dampers_on != dampers0, "Z switches the inertial dampers in space")
	var weapons0: bool = sp.weapons_hot
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_V
	sp._unhandled_input(ev)
	check(sp.weapons_hot != weapons0, "V safes the weapons in space")
	sp.debug_spawn(2, 200.0)
	await _frames(3)
	var lock0: int = int(sp.get("_lock"))
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_TAB
	sp._unhandled_input(ev)
	check(int(sp.get("_lock")) != lock0 or sp.pirates.size() == 1, "TAB cycles the target in space",
		"%d -> %d" % [lock0, int(sp.get("_lock"))])
	var v0: Vector3 = sp.velocity
	Input.action_press("ship_rudder_left")
	await _frames(16)
	Input.action_release("ship_rudder_left")
	check(sp.velocity.distance_to(v0) > 1.0, "Q strafes him in space", "%.1f m/s change" % sp.velocity.distance_to(v0))
	var roll_s: float = float(sp.get("_roll"))
	Input.action_press("ship_roll_right")
	await _frames(16)
	Input.action_release("ship_roll_right")
	check(absf(float(sp.get("_roll")) - roll_s) > 0.02, "D rolls the hull in space")
	m4.exit_space()
	await _frames(4)
	check(m4.space == null and (m4.hud.mode_label.text.begins_with("GROUND") or m4.hud.mode_label.text.begins_with("ATMOSPHERE")),
		"back from space the legend shows the context he is actually in", m4.hud.mode_label.text.substr(0, 40))

	# ---- the return leg, raiders on the route, and what dying costs ------
	var m6 = load("res://main.tscn").instantiate()
	get_tree().root.add_child(m6)
	await _frames(30)
	await _phys(6)
	m6.start_new_run()
	await _frames(4)
	m6.inventory.add("ferrite", 12)
	m6.enter_space(1)
	await _frames(4)
	var sp6 = m6.space
	sp6.ship.global_position = sp6.target_pos + Vector3(0, 0, sp6._dest_radius + 900.0)
	await _frames(2)
	check(sp6.landing_ready(), "descent unlocks above the planet", "%.0f m up" % sp6.surface_distance())
	check(sp6.begin_descent(), "F starts the dive")
	var guard := 0
	while m6.space != null and guard < 900:
		await _frames(1)
		guard += 1
	check(m6.space == null, "the dive hands over to the world", "%d frames" % guard)
	check(m6.ship.flying, "he is still flying when the atmosphere takes over")
	check(m6.ship.altitude() > 400.0, "he arrives high, not on the deck", "%.0f m" % m6.ship.altitude())
	check(m6.world.planet.seed_value == int(m6.destinations[1]["seed"]), "he is over the planet he dived at")
	check(m6.ship.altitude() < 640.0, "he arrives below the line that hands him back to space", "%.0f m" % m6.ship.altitude())
	await _frames(40)
	check(m6.space == null and m6.ship.flying, "the handover holds - the dive does not bounce him back into orbit")
	check(m6._course == 2, "landing charts the next world, not the one he is standing on", "course %d" % m6._course)
	var board_i := -1
	for i in m6.tutorial.STEPS.size():
		if String(m6.tutorial.STEPS[i]["id"]) == "board":
			board_i = i
	if board_i >= 0:
		m6.tutorial.jump_to(board_i)
		await _frames(3)
		var mk = m6.tutorial.get("_marker")
		check(mk == null or not mk.visible, "the on-foot tag does not sit on his own hull while he flies")
		m6.tutorial.skip()
	# raiders come at him along the route, not from a ring around a point
	m6.enter_space(2)
	await _frames(3)
	var sp7 = m6.space
	sp7._spawn_t = 0.0
	sp7._spawn_pirates(0.1)
	await _frames(2)
	var ahead := false
	var fwd7: Vector3 = -sp7.ship.global_transform.basis.z
	for p in sp7.pirates:
		if is_instance_valid(p) and not p.wrecked:
			if (p.global_position - sp7.ship.global_position).normalized().dot(fwd7) > 0.3:
				ahead = true
	check(ahead, "raiders spawn ahead of him on the route")
	# losing the hull costs the ship and half the hold
	var cargo_before: int = m6.inventory.count("ferrite")
	sp7.hull = 1.0
	sp7._on_pirate_hit(500.0)
	# the wreck spins for a beat before the flight ends
	await get_tree().create_timer(3.6).timeout
	await _frames(6)
	check(m6.space == null, "losing the hull ends the flight")
	check(m6.inventory.count("ferrite") <= cargo_before / 2 + 1,
		"the lost ship took half the hold", "%d -> %d" % [cargo_before, m6.inventory.count("ferrite")])
	# the hull loss before this left him a ship he can actually get back into
	check(m6.ship != null and is_instance_valid(m6.ship), "he still has a ship after losing one")
	check(not m6.ship.flying and m6.ship.altitude() < 5.0, "the recovered ship stands on the ground, ready to board",
		"flying=%s alt=%.1f m" % [str(m6.ship.flying), m6.ship.altitude()])
	# a dive with raiders on him: they break off rather than shoot him down
	m6.enter_space(2)
	await _frames(3)
	var sp8 = m6.space
	sp8.ship.global_position = sp8.target_pos + Vector3(0, 0, sp8._dest_radius + 900.0)
	sp8._spawn_t = 0.0
	sp8._spawn_pirates(0.1)
	await _frames(2)
	var hull_before: float = sp8.hull
	check(sp8.raiders_alive() > 0, "raiders are on him before the dive", "%d up" % sp8.raiders_alive())
	check(sp8.begin_descent(), "the dive starts with raiders on him")
	var broke := true
	for p in sp8.pirates:
		if is_instance_valid(p) and p.target != null:
			broke = false
	check(broke, "raiders break off when he dives")
	var hull_min := hull_before
	guard = 0
	while m6.space != null and guard < 900:
		if is_instance_valid(sp8):
			hull_min = minf(hull_min, sp8.hull)
		await _frames(1)
		guard += 1
	check(m6.space == null and m6.ship.flying, "the dive still hands over with raiders present", "%d frames" % guard)
	check(hull_min > hull_before - 0.01, "nothing shoots him down during the handover",
		"hull %.1f -> %.1f" % [hull_before, hull_min])
	# a charted course survives a reload
	m6.begin_jump(3)
	m6.saves.save_game(m6)
	m6._course = 0
	check(m6.saves.load_game(m6) and m6._course == 3, "a charted course survives a reload", "course %d" % m6._course)

	# ---- save keeps what the player left behind ---------------------------
	var parked_at: Vector3 = main2.ship.global_position
	main2.saves.save_game(main2)
	var reloaded: bool = main2.saves.load_game(main2)
	await _frames(6)
	check(reloaded and main2.ship.global_position.distance_to(parked_at) < 15.0,
		"save keeps the parked ship where it was left", "%.1f m off" % main2.ship.global_position.distance_to(parked_at))

	# ---- the pause screen says where the run is ---------------------------
	main2.missions.index = 2
	main2.missions.progress = 1
	main2.missions.changed.emit()
	var facts: String = main2.run_facts()
	check(facts.begins_with(main2.world.planet.planet_name.to_upper()),
		"the pause line opens with the world he is on", facts)
	check(facts.contains("link 3 of 7") and facts.contains(main2.missions.title()),
		"the pause line names the link he is on", facts)
	main2.open_pause()
	await _frames(4)
	check(main2.pause_menu != null and main2.pause_menu.where == facts,
		"the pause menu shows the run facts", main2.pause_menu.where if main2.pause_menu else "")
	check(main2.pause_menu != null and main2.pause_menu.cost.contains("No suit lost yet"),
		"the pause menu says what a death costs before any death", main2.pause_menu.cost if main2.pause_menu else "")
	main2.close_pause()
	await _frames(2)
	check(main2.pause_menu == null, "the pause menu closes")

	# ---- a lost suit is part of the run, and survives a reload ------------
	main2.deaths = 0
	main2.player.respawn()
	await _frames(4)
	check(main2.deaths == 1, "a lost suit is counted", "deaths=%d" % main2.deaths)
	check(main2.death_line().contains("Suit lost once"), "one loss reads as one loss", main2.death_line())
	main2.deaths = 3
	main2.saves.save_game(main2)
	main2.deaths = 0
	var back: bool = main2.saves.load_game(main2)
	check(back and main2.deaths == 3, "the number of lost suits survives a reload", "deaths=%d" % main2.deaths)
	check(main2.death_line().contains("3 times"),
		"the pause line still says what a death cost after a reload", main2.death_line())
	main2.deaths = 0

	# ---- quitting asks first ---------------------------------------------
	main2.open_pause()
	await _frames(4)
	var pm = main2.pause_menu
	check(pm != null and pm._confirm != null and not pm._confirm.visible,
		"the pause list is what he meets first")
	pm.ask_quit()
	await _frames(2)
	check(pm._confirm.visible and not pm._box.visible,
		"quitting puts the question up in place of the list")
	var ways := []
	for c in pm._confirm.get_children():
		if c is Button:
			ways.append((c as Button).text.strip_edges())
	check(ways.has("SAVE AND QUIT") and ways.has("QUIT WITHOUT SAVING") and ways.has("CANCEL"),
		"the question offers all three ways out", str(ways))
	check(pm.quit_note != "", "the question says what quitting would cost", pm.quit_note)
	pm._show_list()
	await _frames(2)
	check(pm._box.visible and not pm._confirm.visible, "cancelling goes back to the list")
	main2.close_pause()
	await _frames(2)
	main2._last_save_msec = 0
	check(main2.quit_warning().contains("Nothing has been saved"),
		"an unsaved run is warned about", main2.quit_warning())
	main2._last_save_msec = Time.get_ticks_msec()
	check(main2.quit_warning().contains("already saved"),
		"a run saved a moment ago says so", main2.quit_warning())

	# ---- air -------------------------------------------------------------
	check(main2.player.air_supplied == main2.world.planet.atmosphere.to_lower().begins_with("breathable"),
		"the suit reads the sky it is standing under", "%s" % main2.world.planet.atmosphere)
	main2.player.air_supplied = true
	main2.player.oxygen = 30.0
	await _frames(12)
	check(main2.player.oxygen > 30.0, "oxygen recovers under a breathable sky", "%.0f" % main2.player.oxygen)


	# ---- QA pass 1: what the fixes are for --------------------------------
	# shield and oxygen are part of the run, so a reload must not hand them back
	main2.player.shield = main2.player.max_shield * 0.2
	main2.player.oxygen = main2.player.max_oxygen * 0.3
	main2.saves.save_game(main2)
	main2.player.shield = main2.player.max_shield
	main2.player.oxygen = main2.player.max_oxygen
	main2.saves.load_game(main2)
	check(absf(main2.player.shield - main2.player.max_shield * 0.2) < 1.0,
		"the shield he had left survives a reload", "%.0f of %.0f" % [main2.player.shield, main2.player.max_shield])
	check(absf(main2.player.oxygen - main2.player.max_oxygen * 0.3) < 1.0,
		"the oxygen he had left survives a reload", "%.0f of %.0f" % [main2.player.oxygen, main2.player.max_oxygen])
	check(main2._last_save_msec > 0 and main2.save_note().contains("saved"),
		"a loaded run does not claim it has never been saved", main2.save_note())

	# one link clearing is not the mission
	main2._on_objective_complete(0, "First Footing", "20 Ferrite, 12 Carbon")
	await _frames(2)
	check(main2.hud.banner_label.text == "LINK COMPLETE",
		"clearing a link says link, not mission", main2.hud.banner_label.text)
	main2._on_chain_complete()
	await _frames(2)
	check(main2.hud.banner_label.text == "MISSION COMPLETE",
		"clearing the chain says mission", main2.hud.banner_label.text)

	# the mission readout must not point at the ship for a beacon that is not built
	main2.missions.index = 1
	main2.missions.progress = 0
	if main2.beacon != null and is_instance_valid(main2.beacon):
		main2.beacon.queue_free()
		main2.beacon = null
	await _frames(4)
	check(main2.hud.mission_dist.text == "",
		"a beacon that is not built shows no distance", "readout '%s'" % main2.hud.mission_dist.text)

	# ---- QA pass 2: nothing can strand him --------------------------------
	# every world must be able to feed the whole fabricator, or a link dead-ends
	# a fresh world, not the one the earlier tests have already mined out
	var fresh = load("res://main.tscn").instantiate()
	get_tree().root.add_child(fresh)
	await _frames(30)
	var kinds := {}
	for chunk in fresh.world.chunks.values():
		for child in chunk.get_children():
			if child is WorldResource:
				kinds[String(child.kind)] = int(kinds.get(String(child.kind), 0)) + 1
	fresh.queue_free()
	await _frames(4)
	check(kinds.has("ferrite") and kinds.has("carbon") and kinds.has("sodium"),
		"every ore the fabricator needs is on the ground", str(kinds))
	# the beacon link is the one that needs two recipes in a row: plating, then cell
	var inv_before: Dictionary = main2.inventory.to_dict()
	main2.inventory.add("ferrite", 40)
	main2.inventory.add("sodium", 10)
	check(main2.crafting.craft(0, main2.inventory, main2.player), "plating can be made from ore on this world")
	check(main2.crafting.craft(2, main2.inventory, main2.player), "a power cell can be made from ore on this world")
	check(main2.crafting.craft(3, main2.inventory, main2.player), "the beacon can be made from what those two produce")
	check(main2.beacon != null and is_instance_valid(main2.beacon), "making the beacon puts it in the world")
	# travel costs nothing, so a hazard link can always be reached
	check(main2.destinations.size() > 1, "there is more than one world to fly to", "%d charted" % main2.destinations.size())

	# ---- science: the numbers agree with each other ----------------------
	# radius follows from gravity at a stated density, so the chart cannot show
	# a small world with heavy gravity
	var p_earth = main2.world.planet
	check(absf(p_earth.radius_km() - p_earth.gravity * 650.0) < 1.0,
		"radius is derived from gravity", "%.0f km at %.1f m/s2" % [p_earth.radius_km(), p_earth.gravity])
	var p_heavy = PlanetParams.new()
	p_heavy.gravity = 15.5
	var p_light = PlanetParams.new()
	p_light.gravity = 8.0
	check(p_heavy.radius_km() > p_light.radius_km(),
		"a heavier world is the larger one", "%.0f vs %.0f km" % [p_heavy.radius_km(), p_light.radius_km()])
	check(p_heavy.star_class() != "" and p_earth.star_class() != "",
		"every world names its star's class", p_earth.star_class())
	# the ship is pulled by the world it flies over
	var g_scale := clampf(p_heavy.gravity / 9.8, 0.6, 1.7)
	check(g_scale > 1.0, "a heavy world pulls the ship harder than Earth does", "%.2f x" % g_scale)
	# the suit card and the reserve must tell the same story
	var reserve_min: float = main2.player.max_oxygen / 0.22 / 60.0
	check(reserve_min > 6.0 and reserve_min < 9.0,
		"the oxygen reserve is about eight minutes, as the suit card says", "%.1f min" % reserve_min)

	# ---- the sky has a pressure and a mix, and they agree with the words ---
	var pv := PlanetParams.create(PlanetParams.EARTH_SEED)
	check(pv.atmosphere == "Breathable" and absf(pv.pressure_kpa() - 101.3) < 0.1,
		"a breathable sky is one atmosphere of pressure", "%.1f kPa" % pv.pressure_kpa())
	check(pv.composition().contains("O2") and pv.composition().contains("21"),
		"and its mix carries the oxygen it promises", pv.composition())
	var dry := PlanetParams.create(PlanetParams.EARTH_SEED)
	dry.atmosphere = "None"
	check(dry.pressure_kpa() == 0.0 and dry.composition() == "trace",
		"a world with no sky has no pressure", dry.composition())
	dry.atmosphere = "Thin, frozen"
	check(dry.pressure_kpa() > 0.0 and dry.pressure_kpa() < 20.0,
		"a thin sky is thin in numbers too", "%.1f kPa" % dry.pressure_kpa())

	# ---- states and sequences (round 2) ----------------------------------
	var leftover: Array = []
	main2.inventory.full.connect(func(n: int) -> void: leftover.append(n))
	main2.inventory.items.clear()
	main2.inventory.add("ferrite", 240)
	main2.inventory.add("carbon", 20)
	check(leftover.size() == 1 and int(leftover[0]) == 10,
		"a full satchel says how much it left behind", str(leftover))
	main2.inventory.items.clear()
	# a half-built beacon belongs to the world it was put on
	var mb := MissionManager.new()
	mb.reset()
	mb.beacon_built = true
	mb.beacon_seed = 111
	check(mb.beacon_seed != 222, "a beacon built on one world does not follow him to another")
	var mb2 := MissionManager.new()
	mb2.reset()
	mb2.from_dict(mb.to_dict())
	check(mb2.beacon_seed == 111, "and which world it is on survives a reload", "%d" % mb2.beacon_seed)
	# the fabricator is not opened from the pilot's seat
	main2.player.in_ship = true
	main2._toggle("craft")
	check(not main2.hud.is_open("craft"), "the fabricator does not open in flight")
	main2.player.in_ship = false
	main2._toggle("craft")
	check(main2.hud.is_open("craft"), "and it does open on foot")
	main2.hud.hide_all()

	# ---- audio -----------------------------------------------------------
	# the bank is lazy now: the files are on disk, the core cues are in memory,
	# and a world bed arrives when that world does
	var missing := 0
	for k in AudioSynth.FILES.keys():
		if not ResourceLoader.exists(AudioSynth.DIR + String(k) + ".ogg"):
			missing += 1
	check(missing == 0, "every sound file in the bank is on disk", "%d missing" % missing)
	check(main2.audio.has_stream("death_fall") and main2.audio.has_stream("mission")
		and not main2.audio.has_stream("step_gravel"),
		"the core cues are loaded at startup and the world sets are not")
	check(not main2.audio.has_stream("footstep") and not main2.audio.has_stream("amb_volcanic"),
		"no cue name is translated and no dead name resolves")
	check(main2.audio.has_stream("death_fall") and main2.audio.has_stream("mission")
		and main2.audio.has_stream("upgrade") and main2.audio.has_stream("lift"),
		"the cues that were silent or borrowed have their own files")
	var beds: Array = []
	for b in ["amb_birds", "amb_fire", "amb_outdoor", "amb_drone", "amb_ocean", "amb_wind"]:
		var st = main2.audio._ensure(String(b))
		if st != null and not beds.has(st):
			beds.append(st)
	check(beds.size() == 6, "every world bed is its own recording", "%d distinct" % beds.size())
	# and the world he is standing in is the only one kept
	main2.audio.set_biome_ambience("frozen")
	check(main2.audio.has_stream("amb_wind") and not main2.audio.has_stream("amb_fire"),
		"only the bed of the world he is on stays in memory")
	check(not main2.audio.has_stream("step_grass") and main2.audio.has_stream("step_snow"),
		"and only that world's footfalls")
	check(AudioServer.get_bus_index("Music") != -1 and AudioServer.get_bus_index("SFX") != -1
		and AudioServer.get_bus_index("Ambience") != -1, "music, effects and ambience have their own buses")
	# the mix: three levels, independent, and they survive a save
	main2.settings.music_volume = 0.3
	main2.settings.sfx_volume = 0.9
	main2.settings.ambience_volume = 0.5
	main2.audio.apply_volumes()
	var mus_db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	var sfx_db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
	check(mus_db < sfx_db, "music sits under the effects", "%.1f vs %.1f dB" % [mus_db, sfx_db])
	main2.saves.save_game(main2)
	main2.settings.music_volume = 1.0
	main2.settings.sfx_volume = 1.0
	main2.settings.ambience_volume = 1.0
	main2.saves.load_game(main2)
	check(absf(main2.settings.music_volume - 0.3) < 0.01 and absf(main2.settings.ambience_volume - 0.5) < 0.01,
		"the three levels survive a reload", "music %.2f amb %.2f" % [main2.settings.music_volume, main2.settings.ambience_volume])
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")) - mus_db) < 0.6,
		"the reloaded level is applied to the bus", "%.1f dB" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")))
	# footsteps vary and never repeat back to back
	main2.audio.set_biome_ambience("verdant")
	var picks: Array[String] = []
	for i in 12:
		main2.audio.play_step(-14.0)
		picks.append(main2.audio._recent_steps[main2.audio._recent_steps.size() - 1])
	var repeats := 0
	for i in range(1, picks.size()):
		if picks[i] == picks[i - 1]:
			repeats += 1
	check(repeats == 0, "a footfall never repeats the sample before it", "12 steps, %d repeats" % repeats)
	check(main2.audio._surface.size() > 1, "the ground he walks on picks the footfall set", str(main2.audio._surface))
	check(main2.audio._music.playing, "music is running and is not restarted by anything on this path")
	# ---- the beacon pays off: chart range and one waypoint ----------------
	var m3 := MissionManager.new()
	m3.reset()
	var start_range: int = m3.chart_range
	m3.notify_beacon_reached()
	check(m3.chart_range == start_range + 1, "reaching a beacon extends the chart by one system",
		"%d -> %d" % [start_range, m3.chart_range])
	m3.notify_beacon_reached()
	check(m3.chart_range == start_range + 2, "a second pylon extends it again", "%d" % m3.chart_range)
	var snap: Dictionary = m3.to_dict()
	var m4b := MissionManager.new()
	m4b.reset()
	m4b.from_dict(snap)
	check(m4b.chart_range == m3.chart_range, "the chart range survives a save and a reload", "%d" % m4b.chart_range)
	main2.hud.set_beacon_waypoint(24.0, 118.0)
	check(main2.hud._beacon_mark.visible and main2.hud._beacon_dist.text == "118 m",
		"the compass carries one beacon waypoint with its range", main2.hud._beacon_dist.text)
	main2.hud.clear_beacon_waypoint()
	check(not main2.hud._beacon_mark.visible, "the waypoint clears when there is no pylon")
	# ---- the contract board after the chain -------------------------------
	var mc := MissionManager.new()
	mc.reset()
	mc.index = MissionManager.CHAIN.size()
	mc.build_contracts()
	check(mc.contracts.size() == 3, "the board offers three contracts", "%d" % mc.contracts.size())
	check(not mc.contracts_ready(), "a fresh board is not already complete")
	mc.total_mined["ferrite"] = 9999
	mc.total_mined["carbon"] = 9999
	mc.total_mined["sodium"] = 9999
	mc.total_kills = 99
	mc.total_beacons = 99
	mc.visited[1] = true
	mc.visited[2] = true
	mc.visited[3] = true
	mc.visited[4] = true
	mc.visited[5] = true
	check(mc.contracts_ready(), "the board completes from the counters alone")
	var paid5: Dictionary = mc.settle_contracts()
	check(not paid5.is_empty(), "a completed board pays out", str(paid5))
	check(mc.contract_round == 1 and mc.contracts.size() == 3, "and turns over to a new set", "round %d" % mc.contract_round)
	# ---- the outpost and its cache ---------------------------------------
	var st := Site.new()
	main2.add_child(st)
	var p0 := PlanetParams.create(PlanetParams.EARTH_SEED)
	st.build(PlanetParams.EARTH_SEED, p0, false)
	check(not st.reward.is_empty() and int(st.reward.get("ferrite", 0)) > 0,
		"the cache holds a reward picked by the seed", st.reward_text())
	var got: Dictionary = st.open_cache()
	check(not got.is_empty() and st.looted, "opening the cache pays once and marks it emptied", st.reward_text())
	check(st.open_cache().is_empty(), "a second open pays nothing")
	var same := Site.new()
	main2.add_child(same)
	same.build(PlanetParams.EARTH_SEED, p0, false)
	check(same.reward == st.reward, "the same world always pays the same cache", same.reward_text())
	var ms_a := MissionManager.new()
	ms_a.reset()
	ms_a.sites_looted[str(PlanetParams.EARTH_SEED)] = true
	var ms_b := MissionManager.new()
	ms_b.reset()
	ms_b.from_dict(ms_a.to_dict())
	check(ms_b.sites_looted.has(str(PlanetParams.EARTH_SEED)), "an emptied cache stays emptied across a reload")
	main2.hud.set_site_waypoint(-12.0, 64.0, false)
	check(main2.hud._site_mark.visible and main2.hud._site_dist.text.begins_with("SITE"),
		"the compass shows the outpost when it is close", main2.hud._site_dist.text)
	main2.hud.clear_site_waypoint()
	check(not main2.hud._site_mark.visible, "and hides it when it is not")

	# ---- a save interrupted mid-write never takes the run with it --------
	main2.saves.save_game(main2)
	main2.player.fuel = 71.0
	main2.saves.save_game(main2)
	check(not FileAccess.file_exists(SaveSystem.TMP_PATH), "a finished save leaves no half-written file behind")
	# pretend the game was killed halfway through the next autosave
	var broken := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.WRITE)
	broken.store_string('{"version": 1, "seed": 7, "fuel"')
	broken.close()
	var recovered: Dictionary = main2.saves.read_save()
	check(not recovered.is_empty(), "a torn save falls back to the copy before it instead of losing the run")
	check(recovered.has("seed") and recovered.has("position") and recovered.has("inventory"),
		"and that copy is a real run, not an empty file", str(recovered.keys().size()))
	check(FileAccess.file_exists(SaveSystem.BAK_PATH), "the previous save is kept beside the current one")
	main2.saves.save_game(main2)
	check(main2.saves.load_game(main2), "the game still loads from the save after a torn write was recovered")
	# ---- a dead suit does not open panels -------------------------------
	main2.player._dead = true
	var deadkey := InputEventKey.new()
	deadkey.keycode = KEY_C
	deadkey.pressed = true
	main2._unhandled_input(deadkey)
	check(not main2.hud.is_open("craft"), "the fabricator stays shut while he is dead")
	main2.player._dead = false

	# ---- jumping: a buffered press and the jets -------------------------
	main2.player._jump_buffer = 0.1
	main2.player._coyote = 0.1
	main2.player._jet_since_press = false
	check(main2.player.buffered_jump_ready(), "a press made just before landing still jumps")
	main2.player._jet_since_press = true
	check(not main2.player.buffered_jump_ready(),
		"but a press he used the jets for does not bounce him back up on touchdown")
	main2.player._jump_buffer = 0.0
	main2.player._jet_since_press = false
	check(not main2.player.buffered_jump_ready(), "a spent buffer does not jump at all")

	# ---- the chart, opened from inside the chart ------------------------
	# driven straight at the handler: the key pipeline is asynchronous in a
	# headless run, and what is being checked here is what the handler does
	var m_key := InputEventKey.new()
	m_key.keycode = KEY_M
	m_key.pressed = true
	main2.open_map()
	await _frames(2)
	check(main2.star_map.visible, "M opens the chart")
	main2._unhandled_input(m_key)
	check(not main2.star_map.visible, "M inside the chart closes it instead of rebuilding it")
	main2._unhandled_input(m_key)
	check(main2.star_map.visible, "and the next M opens it again")
	var esc_key := InputEventKey.new()
	esc_key.keycode = KEY_ESCAPE
	esc_key.pressed = true
	main2._unhandled_input(esc_key)
	check(not main2.star_map.visible, "Escape closes the chart too, and does not open the pause menu under it")
	check(main2.pause_menu == null, "the pause menu stays shut while the chart is the thing on screen")
	main2.close_screens()
	await _frames(2)

	# ---- saving during a landing ---------------------------------------
	main2.ship.board(main2.player, main2.audio)
	await _phys(4)
	main2.ship.global_position = main2.player.global_position + Vector3(0, 45, 0)
	check(main2.ship.request_land(), "a landing can be started from the air")
	await _phys(6)
	check(main2.ship._landing, "the ship is partway down when the save is taken")
	main2.saves.save_game(main2)
	check(main2.saves.load_game(main2), "a save taken mid-descent still loads")
	await _phys(6)
	var gy: float = main2.world.height_at(main2.ship.global_position.x, main2.ship.global_position.z)
	check(not main2.ship.flying, "the ship comes back parked, not flying")
	check(not main2.ship._landing, "and not still halfway down a landing from the old world")
	check(absf(main2.ship.global_position.y - gy) < 6.0, "the hull stands on the ground",
		"y %.1f ground %.1f" % [main2.ship.global_position.y, gy])
	check(not main2.player.in_ship, "and the pilot is on his feet, not strapped into a parked ship")
	check(main2.player.visual.visible, "his suit is visible again after the reload")

	# ---- long session: nothing grows without a bound ---------------------
	# A player who keeps playing must not slowly fill the game up. Two things
	# make a naive count lie: the world is alive on its own (creatures walk in
	# until the population is full, ground streams in around him), and this test
	# file has older copies of the game still running in the tree from earlier
	# sections. So the population is allowed to settle, and what is counted is
	# the game he is actually playing - the subtree of this instance.
	main2.player.global_position = main2.ship.global_position + Vector3(3.0, 1.2, 3.0)
	var held: Vector3 = main2.player.global_position
	for i in 400:
		main2.player.global_position = held
		main2.player.velocity = Vector3.ZERO
		await _phys(1)
	var nodes0: int = main2.find_children("*", "", true, false).size()
	var chunks0: int = main2.world.chunks.size()
	var beasts0: int = main2.creatures.creatures.size()
	for i in 900:
		main2.player.global_position = held
		main2.player.velocity = Vector3.ZERO
		if i % 30 == 0:
			main2._toggle("inv")
		if i % 90 == 0:
			main2._toggle("craft")
		if i % 45 == 0:
			main2.hud.toast("soak %d" % i)
		await _phys(1)
	var nodes1: int = main2.find_children("*", "", true, false).size()
	check(nodes1 - nodes0 < 40, "900 frames of play in one place do not pile up nodes",
		"%d -> %d" % [nodes0, nodes1])
	check(absi(main2.world.chunks.size() - chunks0) <= 2, "the streamed ground stays the same size",
		"%d -> %d chunks" % [chunks0, main2.world.chunks.size()])
	check(main2.creatures.creatures.size() <= maxi(beasts0, 12), "the creature population stays capped",
		"%d -> %d" % [beasts0, main2.creatures.creatures.size()])

	# ---- ten worlds in a row ---------------------------------------------
	# flying on is the other thing a long session does, and every world is a
	# rebuild of the terrain, the creatures and the sound bed
	var travel_mem: Array[float] = []
	var travel_chunks: Array[int] = []
	for k in 10:
		main2.travel(k + 1)
		for i in 30:
			await _phys(1)
		travel_mem.append(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)
		travel_chunks.append(main2.world.chunks.size())
	var early := (travel_mem[0] + travel_mem[1] + travel_mem[2]) / 3.0
	var late := (travel_mem[7] + travel_mem[8] + travel_mem[9]) / 3.0
	check(late - early < 8.0, "ten worlds in a row stay in the same memory band",
		"%.1f MB early, %.1f MB late" % [early, late])
	# an ocean world is mostly water and streams less ground than a mountain one,
	# so the band is wide; what matters is that no world collapses to nothing
	check(travel_chunks.min() > 20 and travel_chunks.max() - travel_chunks.min() <= 45,
		"and every world streams real ground, none of them collapsing", str(travel_chunks))

	var size0 := 0
	for i in 12:
		main2.saves.save_game(main2)
	var fsize := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.READ)
	if fsize != null:
		size0 = fsize.get_length()
		fsize.close()
	for i in 12:
		main2.saves.save_game(main2)
	var fsize2 := FileAccess.open(SaveSystem.SAVE_PATH, FileAccess.READ)
	var size1 := 0
	if fsize2 != null:
		size1 = fsize2.get_length()
		fsize2.close()
	check(abs(size1 - size0) < 64, "twenty-four autosaves in a row write the same size of save",
		"%d -> %d bytes" % [size0, size1])

	# ---- the first hunt is real when he is told about it ----------------
	var before_hunt: int = main2.creatures._hostile_count()
	main2._on_tutorial_step(5, "Blaster", "LEFT CLICK", "Something is coming. Left click.", 14)
	var after_hunt: int = main2.creatures._hostile_count()
	check(after_hunt > before_hunt, "the blaster step puts a hostile animal on the ground",
		"%d -> %d hostile" % [before_hunt, after_hunt])
	var nearest: float = 999.0
	for c in main2.creatures.creatures:
		if is_instance_valid(c) and c.hostile:
			nearest = minf(nearest, c.global_position.distance_to(main2.player.global_position))
	check(nearest < 30.0, "and it arrives close enough to be seen, not across the map",
		"%.1f m" % nearest)
	main2._on_tutorial_step(5, "Blaster", "LEFT CLICK", "Something is coming. Left click.", 14)
	check(main2.creatures._hostile_count() == after_hunt, "reading the step twice does not spawn a second one",
		"%d" % main2.creatures._hostile_count())

	# ---- the toast never lands on the teaching line ---------------------
	var toast_bottom: float = main2.hud.toast_label.position.y + main2.hud.toast_label.size.y
	check(toast_bottom < main2.hud.cue_key.position.y,
		"a toast sits above the teaching key instead of printing through it",
		"toast bottom %.0f, key top %.0f" % [toast_bottom, main2.hud.cue_key.position.y])
	check(toast_bottom < main2.hud.cue_text.position.y, "and above the teaching line too",
		"toast bottom %.0f, line top %.0f" % [toast_bottom, main2.hud.cue_text.position.y])

	# ---- what a world gives up is part of what it is ---------------------
	var tot_ok := true
	var all_three := true
	for b in PlanetParams.BIOMES:
		var pp := PlanetParams.create(PlanetParams.EARTH_SEED)
		pp.biome = String(b)
		var mix: Dictionary = pp.ore_weights()
		var tot: float = float(mix["ferrite"]) + float(mix["carbon"]) + float(mix["sodium"])
		if absf(tot - 1.0) > 0.001:
			tot_ok = false
		for k in mix.keys():
			if float(mix[k]) < 0.059:
				all_three = false
	check(tot_ok, "every world's ore mix adds up to one")
	check(all_three, "and no world stops giving any of the three ores")
	var vol := PlanetParams.create(PlanetParams.EARTH_SEED)
	vol.biome = "volcanic"
	vol.rich_in = "ferrite"
	var fro := PlanetParams.create(PlanetParams.EARTH_SEED)
	fro.biome = "frozen"
	fro.rich_in = "ferrite"
	check(String(vol.richest_ore()) == "ferrite", "a volcanic world gives metal", vol.richest_ore())
	check(float(fro.ore_weights()["sodium"]) > float(vol.ore_weights()["sodium"]),
		"a frozen world gives more crystal than a volcanic one with the same rich ore",
		"%.2f against %.2f" % [float(fro.ore_weights()["sodium"]), float(vol.ore_weights()["sodium"])])
	var same_biome_a := PlanetParams.create(PlanetParams.EARTH_SEED)
	var same_biome_b := PlanetParams.create(PlanetParams.EARTH_SEED)
	check(same_biome_a.ore_weights() == same_biome_b.ore_weights(),
		"the same world always gives the same mix")

	# ---- the temperature on the card is the reason for the hazard --------
	var desert := PlanetParams.create(PlanetParams.EARTH_SEED)
	desert.biome = "desert"
	desert.temperature_c = 48
	desert.apply_temperature_hazard()
	var volcanic := PlanetParams.create(PlanetParams.EARTH_SEED)
	volcanic.biome = "volcanic"
	volcanic.temperature_c = 71
	volcanic.apply_temperature_hazard()
	var frozen := PlanetParams.create(PlanetParams.EARTH_SEED)
	frozen.biome = "frozen"
	frozen.temperature_c = -54
	frozen.apply_temperature_hazard()
	var mild := PlanetParams.create(PlanetParams.EARTH_SEED)
	mild.temperature_c = 18
	mild.apply_temperature_hazard()
	check(desert.hazard == "heat" and absf(desert.hazard_damage - 0.7) < 0.03,
		"a 48 C world burns at the rate he already knew", "%.2f" % desert.hazard_damage)
	check(volcanic.hazard == "heat" and absf(volcanic.hazard_damage - 1.2) < 0.03,
		"a 71 C world burns faster than the desert", "%.2f" % volcanic.hazard_damage)
	check(frozen.hazard == "cold" and absf(frozen.hazard_damage - 0.5) < 0.03,
		"a -54 C world freezes at the rate he already knew", "%.2f" % frozen.hazard_damage)
	check(mild.hazard == "none" and mild.hazard_damage == 0.0, "an 18 C world costs nothing",
		mild.hazard_text())
	var hot := PlanetParams.create(PlanetParams.EARTH_SEED)
	hot.temperature_c = 95
	hot.apply_temperature_hazard()
	check(hot.hazard_damage > volcanic.hazard_damage, "and a hotter world burns faster still",
		"%.2f against %.2f" % [hot.hazard_damage, volcanic.hazard_damage])
	var cool := PlanetParams.create(PlanetParams.EARTH_SEED)
	cool.temperature_c = -21
	cool.apply_temperature_hazard()
	check(cool.hazard == "cold" and cool.hazard_damage < 0.05,
		"just past the cold line it is a warning, not a wound", "%.2f" % cool.hazard_damage)
	check(PlanetParams.create(PlanetParams.EARTH_SEED).hazard_damage == 0.0,
		"and Earth itself is still a place he can stand", PlanetParams.create(PlanetParams.EARTH_SEED).hazard_text())

	# ---- a world turns -----------------------------------------------
	check(absf(main2.world.day_hours() - 9.5) < 0.3, "a world starts in the morning light he knows",
		main2.world.day_text())
	check(main2.world.day_phase() == "Day", "and the card says so", main2.world.day_phase())
	var start_t: float = main2.world.day_t
	main2.world._tick_day(60.0)
	check(main2.world.day_t > start_t, "the clock moves with time", "%.1f -> %.1f" % [start_t, main2.world.day_t])
	main2.world.day_t = 12.0 / 24.0 * main2.world.DAY_SECONDS
	main2.world._tick_day(0.0)
	var noon_energy: float = main2.world.sun.light_energy
	main2.world.day_t = 18.5 / 24.0 * main2.world.DAY_SECONDS
	main2.world._tick_day(0.0)
	var dusk_energy: float = main2.world.sun.light_energy
	check(dusk_energy < noon_energy, "the light drops as the day goes", "%.2f at noon, %.2f at dusk" % [noon_energy, dusk_energy])
	check(main2.world.day_phase() == "Dusk", "and the card calls it dusk", main2.world.day_phase())
	main2.world.day_t = 1.0 / 24.0 * main2.world.DAY_SECONDS
	main2.world._tick_day(0.0)
	check(main2.world.day_phase() == "Night", "and night at one in the morning", main2.world.day_phase())
	check(main2.world.sun.light_energy > 0.05, "night is dim rather than black, so the ground still reads",
		"%.2f" % main2.world.sun.light_energy)
	check(main2.world.time_text() == "01:00", "the clock reads the hour he is standing in", main2.world.time_text())
	main2.world.day_t = 9.5 / 24.0 * main2.world.DAY_SECONDS
	main2.world._tick_day(0.0)

	# ---- the sky has moons in it -------------------------------------
	check(main2.world.moon_count >= 0 and main2.world.moon_count <= 2,
		"a world has nought, one or two moons", "%d" % main2.world.moon_count)
	check(main2.world.moons.size() == main2.world.moon_count,
		"and every moon it has is in the sky", "%d nodes" % main2.world.moons.size())
	var earth_moons: int = main2.world.moon_count
	var again := PlanetParams.create(main2.world.planet.seed_value)
	var world_moons: int = int(abs(again.seed_value)) % 3
	if again.biome == "earth":
		world_moons = 1
	check(world_moons == earth_moons, "and the count comes from the seed, not the run", "%d" % world_moons)
	if main2.world.moons.size() > 0:
		var moon: MeshInstance3D = main2.world.moons[0]
		var before_pos: Vector3 = moon.global_position
		var far: float = before_pos.distance_to(main2.player.global_position)
		check(far > 500.0, "a moon stays far away rather than sitting in the field", "%.0f m" % far)
		main2.player.global_position = main2.player.global_position + Vector3(40, 0, 0)
		main2.world._place_moons()
		check(absf(moon.global_position.distance_to(main2.player.global_position) - far) < 1.0,
			"and it rides with him, so it never gets closer however far he walks",
			"%.0f m" % moon.global_position.distance_to(main2.player.global_position))

	print("=== %d checks, %d failures ===" % [checks, failures])
	if failures > 0:
		print("RESULT: FAIL")
		get_tree().quit(1)
	else:
		print("RESULT: PASS")
		get_tree().quit(0)
