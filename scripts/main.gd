extends Node3D
## Session orchestrator: builds the planet, the astronaut, the interface, and
## routes travel, crafting, saving and graphics settings.

var world: World
var player: Player
var hud: HUD
var inventory: Inventory
var crafting: Crafting
var missions: MissionManager
var upgrades: Upgrades
var beacon: Beacon
var site: Site
var settings: GameSettings
var saves: SaveSystem
var audio: AudioSynth
var creatures: CreatureManager
var ship: Ship
var interactor: Interactor
var menu: MainMenu
var star_map: StarMap
var character: CharacterScreen
var touch_layer: CanvasLayer
var pause_menu: PauseMenu
var objectives: ObjectivesScreen
var tutorial: Tutorial
var intro: Intro
var intro_video: VideoStreamPlayer
var _intro_layer: CanvasLayer
var cockpit: Cockpit
var space: SpaceScene
## Which world the chart is pointing at, so a climb goes somewhere.
var _course := 0
## Worlds he has actually stood on, by seed, so the chart can mark them.
var visited := {}
var _hud_flight := false
## True while the game is handing out a reward or a kill drop: those add to the
## satchel but they are not mining, so they must not advance a mining objective.
var _quiet_gain := false
## Suits lost so far. Written to the save, so the pause screen can still say
## what a death cost him after the game has been closed and opened again.
var deaths := 0
var _saved_env: Environment

var seed_value := 0
var destinations: Array = []
var _t := 0.0


func _ready() -> void:
	# a phone gets its own controls; the keyboard path is untouched. Deferred so
	# the HUD exists by the time the touch layout asks it to step aside.
	call_deferred("_setup_touch")
	randomize()
	Controls.install()
	seed_value = PlanetParams.EARTH_SEED
	var forced := _forced_seed()
	if forced > 0:
		seed_value = forced

	settings = GameSettings.new()
	settings.name = "Settings"
	add_child(settings)

	inventory = Inventory.new()
	inventory.name = "Inventory"
	add_child(inventory)

	crafting = Crafting.new()
	crafting.name = "Crafting"
	add_child(crafting)
	crafting.crafted.connect(_on_crafted)

	missions = MissionManager.new()
	missions.name = "Missions"
	add_child(missions)
	missions.objective_complete.connect(_on_objective_complete)
	missions.chain_complete.connect(_on_chain_complete)

	upgrades = Upgrades.new()
	upgrades.name = "Upgrades"
	add_child(upgrades)
	upgrades.bought.connect(_on_upgrade_bought)

	tutorial = Tutorial.new()
	tutorial.name = "Tutorial"
	add_child(tutorial)
	tutorial.step_changed.connect(_on_tutorial_step)
	tutorial.finished.connect(_on_tutorial_finished)
	tutorial.ding.connect(func() -> void: audio.play("ui_move", -11.0, 1.35))

	saves = SaveSystem.new()
	saves.name = "SaveSystem"
	add_child(saves)

	audio = AudioSynth.new()
	audio.name = "Audio"
	audio.add_to_group("audio")
	add_child(audio)

	hud = HUD.new()
	hud.name = "HUD"
	add_child(hud)

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.inventory = inventory
	player.toast.connect(hud.toast)
	player.stepped.connect(_on_step)
	inventory.gained.connect(_on_gained)
	inventory.full.connect(_on_inventory_full)

	interactor = Interactor.new()
	interactor.name = "Interactor"
	player.add_child(interactor)

	creatures = CreatureManager.new()
	creatures.name = "Creatures"
	add_child(creatures)

	rebuild_world(seed_value)
	hud.bind(player, inventory, world)
	var blaster := ArcBlaster.new()
	blaster.name = "ArcBlaster"
	player.add_child(blaster)
	blaster.setup(player, world, audio)
	player.blaster = blaster
	interactor.blaster = blaster
	hud.bind_blaster(blaster)
	upgrades.apply(player, blaster)
	player.damaged.connect(hud.on_player_damaged)
	player.damaged.connect(_cap_on_damaged)
	player.died.connect(hud.on_player_died)
	player.died.connect(_on_player_died_audio)
	player.respawned.connect(hud.on_player_respawned)
	player.respawned.connect(_on_player_respawned)
	settings.set_quality(1)
	settings.apply(get_viewport(), world, player)
	interactor.setup(player, world, inventory, audio)

	audio.setup(settings)
	audio.start_ambient()
	# one bed for the whole run: a link completing must not restart the music
	audio.start_music("music_a")

	star_map = StarMap.new()
	star_map.name = "StarMap"
	add_child(star_map)
	star_map.jump_requested.connect(begin_jump)
	star_map.closed.connect(close_screens)
	character = CharacterScreen.new()
	character.name = "Loadout"
	add_child(character)
	character.inventory = inventory
	inventory.changed.connect(character.refresh)
	if get_tree().current_scene == self:
		# a pilot with a save decides what to do with it; a first-timer gets
		# the opening, which is where the game explains itself
		if has_save_to_continue():
			open_menu.call_deferred()
		else:
			play_intro()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Is there a run waiting for him? Read from the save file, not from memory.
## When the game last wrote a save, for the pause screen to say out loud.
var _last_save_msec := 0


## The game keeps its own copy of where he got to: a bad dive or a crash then
## costs the last few minutes, not the session.
func _autosave() -> void:
	if saves == null or player == null or world == null:
		return
	if saves.save_game(self):
		_last_save_msec = Time.get_ticks_msec()


## One plain line about the save, so he never has to guess whether he is safe.
func save_note() -> String:
	if _last_save_msec <= 0:
		return "Autosave on  -  not saved yet"
	var secs := int((Time.get_ticks_msec() - _last_save_msec) / 1000.0)
	var when := "just now"
	if secs >= 3600:
		when = "%d hours ago" % (secs / 3600)
	elif secs >= 120:
		when = "%d minutes ago" % (secs / 60)
	elif secs >= 45:
		when = "a minute ago"
	return "Autosave on  -  saved %s" % when


## A death is the loudest thing that happens to him, and it was silent.
func _on_player_died_audio() -> void:
	audio.play("death_fall", -4.0, 1.0)


## A suit lost is a fact about the run, so it is counted and written down
## rather than only said once over the body.
func _on_player_respawned(_penalty: String) -> void:
	deaths += 1
	_autosave()


## Where the run is, in one line, for the pause screen. The world he is
## standing on and the link he is on, since that is what he would ask.
func run_facts() -> String:
	if world == null or missions == null:
		return ""
	var here := world.planet.planet_name.to_upper()
	var total := MissionManager.CHAIN.size()
	if missions.done():
		return "%s  -  chain complete, %d links cleared" % [here, total]
	return "%s  -  link %d of %d: %s" % [here, mini(missions.index + 1, total), total, missions.title()]


## What a death costs, as a standing fact rather than a flash on the screen:
## the same sentence the death screen gives, kept where he can check it.
func death_line() -> String:
	var keeps := "you keep your satchel, your builds and your place in the chain"
	if deaths <= 0:
		return "No suit lost yet  -  going down costs the walk back and nothing else"
	if deaths == 1:
		return "Suit lost once  -  %s" % keeps
	return "Suit lost %d times  -  %s" % [deaths, keeps]


## What leaving right now would cost him, in the one sentence the quit
## question needs. Read from the save clock, not from hope.
func quit_warning() -> String:
	if _last_save_msec <= 0:
		return "Nothing has been saved this session. Quitting loses the run."
	if int((Time.get_ticks_msec() - _last_save_msec) / 1000.0) < 20:
		return "Everything up to a moment ago is already saved."
	return "Progress since the last autosave is lost."


## The line under the title screen: where the save he would continue from is.
## Empty when there is nothing to continue, so the screen says nothing rather
## than printing a build number at him.
func save_footer() -> String:
	if saves == null or not saves.has_save():
		return ""
	var d: Dictionary = saves.read_save()
	if d.is_empty():
		return ""
	var world_name := String(d.get("planet", "Earth"))
	var m = d.get("missions", {})
	var link := 1
	if m is Dictionary:
		link = int((m as Dictionary).get("index", 0)) + 1
	return "Save  -  %s  -  link %d of %d" % [world_name, mini(link, MissionManager.CHAIN.size()), MissionManager.CHAIN.size()]


func has_save_to_continue() -> bool:
	return saves != null and saves.has_save()


## Title card over the parked ship, then the menu.
func play_intro() -> void:
	close_screens()
	_set_world_active(false)
	if _play_intro_video():
		return
	intro = Intro.new()
	intro.name = "Intro"
	add_child(intro)
	intro.setup(self)
	intro.done.connect(func() -> void:
		intro = null
		start_new_run())


## The opening can be delivered as a rendered video: drop it at
## res://video/intro.ogv and it plays full frame instead of the in-engine
## sequence. Godot only decodes Ogg Theora, so the file must be .ogv.
func _play_intro_video() -> bool:
	var path := "res://video/intro.ogv"
	if not ResourceLoader.exists(path):
		return false
	var stream := load(path) as VideoStream
	if stream == null:
		return false
	_intro_layer = CanvasLayer.new()
	_intro_layer.layer = 30
	add_child(_intro_layer)
	intro_video = VideoStreamPlayer.new()
	intro_video.stream = stream
	intro_video.expand = true
	intro_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_video.set_deferred("size", Vector2(1280, 720))
	intro_video.finished.connect(_end_intro_video)
	_intro_layer.add_child(intro_video)
	intro_video.play()
	return true


func _end_intro_video() -> void:
	if _intro_layer != null:
		_intro_layer.queue_free()
		_intro_layer = null
	intro_video = null
	start_new_run()


## Straight from the title card into the world with the guide running: the
## entry is the game, not a menu he has to get past. ESC still opens the menu.
func start_new_run() -> void:
	close_screens()
	# however we got here, the player camera owns the view now
	if intro != null:
		intro.queue_free()
		intro = null
	if player != null and player.camera != null:
		player.camera.current = true
	_set_world_active(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if seed_value != PlanetParams.EARTH_SEED:
		rebuild_world(PlanetParams.EARTH_SEED)
		settings.apply(get_viewport(), world, player)
	# he starts under the ship looking out at open ground, so the first frame
	# after the title is the world rather than a hull two metres from his face
	if player != null and ship != null and is_instance_valid(ship):
		var out: Vector3 = player.global_position - ship.global_position
		if Vector2(out.x, out.z).length() > 0.5:
			player.face(out)
	# No "Earth - first footing" toast here: the planet card already names the
	# world and the mission card already names the mission, and the toast landed
	# in the same band as the first guide line, so the first thing a stranger saw
	# was two sentences printed over each other.
	if teaching_on():
		tutorial.begin(self)
	else:
		point_at_help()


var _first_hunt_sent := false


func _on_tutorial_step(index: int, title: String, key: String, body: String, total: int) -> void:
	hud.show_tutorial(index, title, key, body, total)
	# The line says "Something is coming." That has to be true when he reads it,
	# not true only if a stalker happens to wander in on its own, so the first
	# one is put on the ground in front of him the moment he is told to shoot.
	if title == "Blaster" and not _first_hunt_sent and creatures != null and player != null and world != null:
		_first_hunt_sent = true
		var fwd := -player.camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var at := player.global_position + fwd * 17.0
		at.y = world.height_at(at.x, at.z) + 0.2
		creatures.spawn_hostile_at(at)


func _on_tutorial_finished() -> void:
	hud.hide_tutorial()
	hud.toast("Guide complete - the rest is yours")
	hud.banner("READY")


func _forced_seed() -> int:
	if OS.has_feature("web"):
		var search = JavaScriptBridge.eval("window.location.search", true)
		var s := String(search)
		var at := s.find("seed=")
		if at >= 0:
			var rest := s.substr(at + 5)
			var end := rest.find("&")
			if end >= 0:
				rest = rest.substr(0, end)
			if rest.is_valid_int():
				return int(rest)
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--seed="):
			return int(String(a).substr(7))
	return 0


func rebuild_world(p_seed: int) -> void:
	seed_value = p_seed
	if creatures != null:
		for c in creatures.creatures:
			if is_instance_valid(c):
				c.queue_free()
		creatures.creatures.clear()
	if world != null:
		world.queue_free()
		world = null
	world = World.new()
	world.name = "World"
	add_child(world)
	world.setup(seed_value, settings.quality if settings else 1)
	world.set_player(player)
	player.world = world
	player.air_supplied = world.planet.atmosphere.to_lower().begins_with("breathable")

	var spawn := world.find_spawn()
	player.set_spawn(spawn)
	player.velocity = Vector3.ZERO
	player.health = Player.MAX_HEALTH
	player.shield = player.max_shield
	player.fuel = Player.MAX_FUEL
	player.invulnerable = 0.0
	player._dead = false

	if ship != null:
		ship.queue_free()
		ship = null
	ship = Ship.new()
	ship.name = "Ship"
	add_child(ship)
	ship.setup(world, spawn + Vector3(9.0, 0.0, -15.5))
	ship.rotation.y = deg_to_rad(38.0)
	ship.place_on_ground()
	ship.landed.connect(_on_ship_landed)
	ship.took_off.connect(_on_ship_took_off)
	ship.cine_begin.connect(_on_ship_cine_begin)
	ship.cine_end.connect(_on_ship_cine_end)
	_place_site(spawn)
	# a death puts him back beside the ship, so the ship is what the spawn
	# point follows rather than the spot the world first started him at
	player.spawn_point = ship.global_position + Vector3(6.0, 0.0, 6.0)

	world.spawn_starter_deposit(spawn)
	if creatures != null:
		creatures.setup(world, player)
		# keep the ground around the parked ship clear: the opening shot orbits
		# it and the first thing he does is walk out from under it
		creatures.clear_center = ship.global_position
		creatures.clear_radius = 26.0
		creatures.seed_initial(3 if world.planet.biome == "earth" else 2, spawn, Vector3(0, 0, -1))
		_seed_first_minutes(spawn)
	if interactor != null:
		interactor.world = world
	if player.blaster != null:
		player.blaster.world = world
		player.blaster.clear_bolts()
		player.blaster.refill()
	if beacon != null:
		beacon.queue_free()
		beacon = null
	# only on the world he actually put it on: a beacon that follows him is not
	# a beacon, it is a bug with a light on it
	if missions != null and missions.beacon_built and not missions.beacon_reached and missions.beacon_seed == seed_value:
		_place_beacon(spawn + Vector3(3.0, 0, -7.0), false)
	if missions != null:
		missions.notify_landed(seed_value)
	if audio != null:
		audio.set_biome_ambience(world.planet.biome)
	_build_destinations()
	if hud != null:
		hud.set_planet(world.planet)
		hud.set_health(player.health, Player.MAX_HEALTH)
		hud.set_fuel(player.fuel, Player.MAX_FUEL)
	# the arrival line always names the world that was just built, never a
	# remembered one, so a jump or a rebuild can never announce the wrong planet
	hud.toast("Touched down on " + world.planet.planet_name)


## Used by the developer frame grabber to set up a named shot.
## The first minutes on a new world should not need a map: something to mine,
## something to pick up and something to shoot all sit within sight of the ship.
func _seed_first_minutes(centre: Vector3) -> void:
	if world == null or world.planet == null or world.planet.biome != "earth":
		return
	var near_hostile := false
	for c in creatures.creatures:
		if c.hostile and c.global_position.distance_to(centre) < 45.0:
			near_hostile = true
	if not near_hostile:
		var hp: Vector3 = centre + Vector3(7.0, 0, -27.0)
		hp.y = world.height_at(hp.x, hp.z)
		var c := creatures.spawn_hostile_at(hp)
		# calm until he takes the first shot, so the opening is not a fight he
		# did not ask for
		c.docile = true
	if world.mined.is_empty():
		var dp: Vector3 = centre + Vector3(-6.5, 0, -13.0)
		dp.y = world.height_at(dp.x, dp.z)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(world.planet.seed_value) + 321
		var res := WorldResource.new()
		res.name = "StarterCarbon"
		res.setup("carbon", "starter_carbon_%d" % world.planet.seed_value, world.planet, rng)
		res.position = dp
		world.add_child(res)


## One-off camera for a staged frame: the player camera is driven from yaw every
## frame, so a shot that needs its own angle builds its own camera.
func _ship_aabb() -> AABB:
	var out := AABB()
	var first := true
	for n in ship.get_children():
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			out = box if first else out.merge(box)
			first = false
		for sub in n.get_children():
			var m2 := sub as MeshInstance3D
			if m2 != null and m2.mesh != null:
				var b2: AABB = m2.global_transform * m2.mesh.get_aabb()
				out = b2 if first else out.merge(b2)
				first = false
	return out


func _find_deposit(root: Node) -> WorldResource:
	for c in root.get_children():
		if c is WorldResource:
			return c
		var deep: WorldResource = _find_deposit(c)
		if deep != null:
			return deep
	return null


func _shot(at: Vector3, look: Vector3, fov: float, keep_hud: bool = false) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.near = 0.05
	cam.far = 1400.0
	add_child(cam)
	cam.global_position = at
	cam.look_at(look, Vector3.UP)
	cam.current = true
	player.visual.visible = false
	if not keep_hud:
		hud.visible = false


func capture_view(view: String) -> void:
	# a capture never wants the opening on top of the frame it is taking
	if intro_video != null:
		_end_intro_video()
	if intro != null:
		intro.queue_free()
		intro = null
	_set_world_active(true)
	if view == "auto":
		# leave the launch alone: whatever it decided to show stays on screen
		return
	if view == "night":
		# ten at night, held facing the first moon where the seed put it, so the
		# frame shows the moon in the sky at a real bearing rather than a forced one
		world.day_t = 22.0 / 24.0 * world.DAY_SECONDS
		world._tick_day(0.0)
		_look_at_moon = world.moon_dirs.size() > 0
		return
	if view == "dusk":
		# late afternoon light on the first world, to judge the day cycle where it
		# actually changes what he sees rather than at the landing hour
		world.day_t = 18.2 / 24.0 * world.DAY_SECONDS
		world._tick_day(0.0)
		return
	if view == "hotworld":
		# a volcanic world, so the planet card can be judged where the hazard
		# actually bites instead of on Earth where it says None
		rebuild_world(1004)
		return
	if view == "firsthunt":
		# the blaster step as he meets it: the line says something is coming, and
		# the thing that is coming has to be in front of him when he reads it
		tutorial.index = 5
		tutorial._step_t = 0.0
		_on_tutorial_step(5, "Blaster", "LEFT CLICK", "Something is coming. Left click.", tutorial.STEPS.size())
		if hud != null:
			hud.set("_toast_time", 0.0)
			hud.set("_banner_t", 0.0)
			hud.banner_label.modulate.a = 0.0
		return
	if view == "title":
		# the very first thing a stranger sees, before any world: the opening card
		_set_world_active(false)
		intro = Intro.new()
		intro.name = "Intro"
		add_child(intro)
		intro.setup(self)
		return
	if view == "menu":
		open_menu()
		return
	if view == "pause":
		# show the save line as it reads once the game has actually saved
		_autosave()
		open_pause()
		return
	if view == "death":
		# the death screen as he sees it, over the world he just lost
		hud.on_player_died()
		return
	if view == "pausequit" or view == "pausequitunsaved":
		# the question as he meets it, with and without a save behind him
		if view == "pausequit":
			_autosave()
		else:
			_last_save_msec = 0
		open_pause()
		pause_menu.ask_quit()
		return
	if view == "pausedead":
		# the pause screen after a few lost suits: counted, written to the file,
		# then read back out of it, so the frame shows what survives a reload
		deaths = 3
		saves.save_game(self)
		deaths = 0
		deaths = int(saves.read_save().get("deaths", 0))
		_last_save_msec = Time.get_ticks_msec()
		open_pause()
		return
	if view == "objectives":
		# show the card the way it reads one link in: the first link cleared,
		# taken from the chain itself rather than typed for the camera
		var first: Dictionary = MissionManager.CHAIN[0]
		missions.last_title = String(first.get("title", ""))
		missions.last_reward = String(first.get("reward_text", ""))
		open_objectives()
		return
	if view == "mksave":
		saves.save_game(self)
		return
	if view == "hint":
		missions.index = 1
		missions.progress = 0
		missions.changed.emit()
		# the teaching owns the cue line while it runs: clear it, then let the
		# link hint speak the way it does in play
		if tutorial != null and tutorial.active:
			tutorial.skip()
		# hold it long for the camera: the frame grabber runs far slower than
		# wall time, so the real five-second hold is gone before the shot
		get_tree().create_timer(0.4).timeout.connect(func() -> void:
			hud.say_once(missions.hint(), "", 600.0))
		return
	if view == "site":
		if site != null and is_instance_valid(site):
			var sp := site.global_position
			# stand where the outpost is actually in sight: sample a ring and
			# take the first spot whose straight line to it clears the ground
			var best := sp + Vector3(0, 0, 12)
			var found := false
			for k in 12:
				var a := TAU * float(k) / 12.0
				var stand := sp + Vector3(cos(a), 0, sin(a)) * 11.0
				stand.y = world.height_at(stand.x, stand.z) + 1.2
				var clear := true
				for j in range(1, 6):
					var t := float(j) / 6.0
					var mid := stand.lerp(sp + Vector3(0, 2.2, 0), t)
					if world.height_at(mid.x, mid.z) > mid.y - 0.2:
						clear = false
						break
				if clear:
					best = stand
					found = true
					break
			player.global_position = best
			player.velocity = Vector3.ZERO
			# face() looks away from the vector it is given, so hand it the
			# direction from the outpost back to the camera
			player.face(best - sp)
			player.pitch = -0.05 if found else -0.12
		return
	if view == "flightcraft":
		# in the pilot's seat with C pressed: the panel must not open and the
		# toast must say why. The cockpit is the state a player is actually in.
		begin_jump(3)
		if cockpit != null:
			cockpit.set("_t", 4.9)
			cockpit.hold = true
		player.in_ship = true
		_toggle("craft")
		if hud != null:
			hud.set("_toast_time", 600.0)
		return
	if view == "deathcraft":
		# dead, with C pressed: the death screen has to stay the one thing on
		# screen, so the fabricator must not open behind or over it
		player._dead = true
		player._death_t = 600.0
		hud.on_player_died()
		var deadpress := InputEventKey.new()
		deadpress.keycode = KEY_C
		deadpress.pressed = true
		_unhandled_input(deadpress)
		return
	if view == "contracts":
		# the chain finished, the board built, and the HUD left running so the
		# mission card can be judged where a player actually reads it
		missions.index = MissionManager.CHAIN.size()
		missions.progress = 0
		missions.build_contracts()
		missions.changed.emit()
		return
	if view == "chaindone":
		missions.index = MissionManager.CHAIN.size()
		missions.progress = 0
		missions.changed.emit()
		open_objectives()
		return
	if view.begins_with("chain"):
		# jump the chain to a link by number, to see that link's card
		var n := int(view.substr(5)) - 1
		missions.index = clampi(n, 0, MissionManager.CHAIN.size() - 1)
		missions.progress = 0
		missions.changed.emit()
		open_objectives()
		return
	if intro != null:
		intro.queue_free()
		intro = null
	close_screens()
	match view:
		"map":
			open_map()
		"inv":
			inventory.add("ferrite", 34)
			inventory.add("carbon", 18)
			inventory.add("sodium", 9)
			open_character()
			character.set_process(false)
			character._turntable.rotation.y = 0.5
		"cockpit":
			begin_jump(3)
			cockpit.set("_t", 4.9)
			cockpit.hold = true
		"craft", "settings", "help":
			_toggle(view)
		"ship":
			# the parked ship on flat ground, front lit and low, HUD off. The
			# azimuth stays near the sun (so the hull is lit, not a silhouette)
			# and among those the one with the clearest ground to the camera.
			var pad := ship.best_pad(player.global_position + Vector3(16.0, 0, -22.0), deg_to_rad(38.0))
			ship.global_position = pad
			ship.rotation.y = deg_to_rad(38.0)
			ship.place_on_ground()
			var base: float = ship.global_position.y
			var sun_flat := Vector3(world.sun.global_transform.basis.z.x, 0.0, world.sun.global_transform.basis.z.z).normalized()
			var sun_a := atan2(sun_flat.z, sun_flat.x)
			var pick := Vector3(1, 0, 0)
			var best := INF
			for k in 9:
				var off := deg_to_rad(-80.0 + 20.0 * float(k))
				var a := sun_a + off
				var dir := Vector3(cos(a), 0.0, sin(a))
				var worst := -INF
				for j in range(1, 8):
					var t := float(j) / 8.0
					var px: float = ship.global_position.x + dir.x * 15.0 * t
					var pz: float = ship.global_position.z + dir.z * 15.0 * t
					worst = maxf(worst, world.height_at(px, pz) - base)
				var sc := worst + absf(off) * 3.0
				if sc < best:
					best = sc
					pick = dir
			for c in creatures.creatures:
				if c.global_position.distance_to(ship.global_position) < 26.0:
					c.visible = false
			_shot(ship.global_position + pick * 12.0 + Vector3(0, 2.1, 0), ship.global_position + Vector3(0, 1.7, 0), 62.0)
		"rocks":
			# the biggest boulder within reach, seen from the ground on a slope
			var rock := Vector3.ZERO
			var big := 0.0
			for node in world.get_children():
				if not (node is Node3D):
					continue
				for c in node.get_children():
					if not (c is MultiMeshInstance3D):
						continue
					var mm: MultiMesh = c.multimesh
					if mm == null or mm.mesh != Props.boulder_mesh():
						continue
					for i in mm.instance_count:
						var t: Transform3D = c.global_transform * mm.get_instance_transform(i)
						var sc2: float = t.basis.get_scale().x
						var d := t.origin.distance_to(player.global_position)
						if sc2 > 1.2 and d < 95.0 and sc2 > big:
							big = sc2
							rock = t.origin
			if big > 0.0:
				var away := player.global_position - rock
				away.y = 0.0
				away = away.normalized()
				_shot(rock + away * 7.5 + Vector3(0, 1.7, 0), rock + Vector3(0, 0.9, 0), 62.0)
		"combat", "hurt", "kill":
			_capture_combat(view)
		"gun":
			player.pitch = 0.0
			player.yaw = 0.0
		"range":
			# stand off the highest ground nearby and look up at the range
			var best := Vector3.ZERO
			var best_h := -1e9
			for a in 64:
				var ang := TAU * float(a) / 64.0
				for r: float in [40.0, 55.0, 70.0, 85.0]:
					var px: float = cos(ang) * r
					var pz: float = sin(ang) * r
					var hh := world.height_at(px, pz)
					if hh > best_h:
						best_h = hh
						best = Vector3(px, hh, pz)
			var look: Vector3 = best - Vector3(0, best.y, 0)
			if look.length() > 1.0:
				var stand: Vector3 = best - look.normalized() * 34.0
				stand.y = world.height_at(stand.x, stand.z) + 1.2
				player.global_position = stand
				player.yaw = atan2(-look.x, -look.z)
				player.pitch = 0.08
		"mine":
			# stand within reach of the starter outcrop and look straight at it
			var dep: WorldResource = _find_deposit(world)
			if dep != null:
				var stand: Vector3 = dep.global_position + Vector3(0, 0, 2.2)
				stand.y = world.height_at(stand.x, stand.z) + 0.15
				player.global_position = stand
				player.face(dep.global_position - stand)
				player.pitch = -0.3
		"start":
			# the first playable frame, exactly as he gets it after the title
			start_new_run()

		"rocks":
			# a slope crest, where the outcrop scatter lives, seen from the ground
			var crest := player.global_position
			var top := -INF
			for k in 48:
				var a := TAU * float(k) / 48.0
				for r in [16.0, 24.0, 32.0]:
					var c := player.global_position + Vector3(cos(a) * r, 0.0, sin(a) * r)
					var h := world.height_at(c.x, c.z)
					if h > top:
						top = h
						crest = c
			var look := Vector3(crest.x, 0, crest.z) - Vector3(player.global_position.x, 0, player.global_position.z)
			if look.length() > 1.0:
				var at: Vector3 = crest - look.normalized() * 20.0
				at.y = world.height_at(at.x, at.z) + 1.2
				player.global_position = at
				player.yaw = atan2(-look.x, -look.z)
				player.pitch = 0.04
		"beacon":
			_capture_beacon()
		"craftfull":
			inventory.add("ferrite", 40)
			inventory.add("carbon", 30)
			inventory.add("sodium", 18)
			inventory.add("plating", 1)
			inventory.add("cell", 1)
			_toggle("craft")
		"upgrades":
			inventory.add("ferrite", 40)
			inventory.add("carbon", 30)
			inventory.add("sodium", 18)
			_toggle("upgrades")
		"flight":
			_capture_flight()
		"land":
			_capture_land()
		"touchdown":
			# the arrival word, held long enough for the camera to catch it
			hud.banner("TOUCHDOWN")
			hud.set("_banner_t", 600.0)
		"mission":
			inventory.add("ferrite", 4)
			missions.notify_mined("ferrite", 4)
		"tutorial":
			tutorial.begin(self)
			tutorial.jump_to(4)
			# frame the starter ferrite outcrop: stand the player beside it and
			# shoot from a three-quarter angle so rock, tag and guide card all read
			var dep: WorldResource = _find_deposit(world)
			if dep != null:
				var to_ship: Vector3 = player.global_position - dep.global_position
				to_ship.y = 0.0
				if to_ship.length() < 0.5:
					to_ship = Vector3(0, 0, 1)
				to_ship = to_ship.normalized()
				var side: Vector3 = to_ship.rotated(Vector3.UP, deg_to_rad(58.0))
				var stand: Vector3 = dep.global_position + to_ship * 2.4 + side * 1.5
				stand.y = world.height_at(stand.x, stand.z) + 0.05
				player.global_position = stand
				var cam_at: Vector3 = dep.global_position + to_ship * 3.0 + side * 5.4
				cam_at.y = world.height_at(cam_at.x, cam_at.z) + 1.55
				var look: Vector3 = dep.global_position + Vector3(0, 0.75, 0)
				_shot(cam_at, look, 64.0, true)
		"tutstart":
			tutorial.begin(self)
		"tutend":
			tutorial.begin(self)
			get_tree().create_timer(0.7).timeout.connect(func() -> void: tutorial.skip())
		"intro":
			play_intro()
			if intro != null:
				intro.freeze_t = 3.4
		"dbgbounds":
			play_intro()
			if intro != null:
				intro.freeze_t = 2.6
			print("DBG ship aabb ", _ship_aabb())
		"moment_ship":
			board_ship()
			ship.set("_cine", "")
			ship.set("_cine_t", 9.0)
			_on_ship_cine_end()
			tutorial.begin(self)
			tutorial.jump_to(9)
		"descent1":
			enter_space(1)
			var ds = space
			ds.ship.global_position = ds.target_pos + Vector3(0, 900, ds._dest_radius + 3400.0)
			ds.begin_descent()
		"descent2":
			enter_space(1)
			var ds2 = space
			ds2.ship.global_position = ds2.target_pos + Vector3(0, 900, ds2._dest_radius + 3400.0)
			ds2._spawn_t = 9999.0
			ds2.begin_descent()
		"raider1":
			enter_space(1)
			space.debug_spawn(2, 240.0)
		"raider2":
			enter_space(1)
			space.debug_spawn(2, 62.0)
			hud.toast("")
			hud.set("_toast_time", 0.0)
			hud.hide_cue_if("Controls live behind H.")
		"raider3":
			enter_space(1)
			space.debug_spawn(2, 78.0)
		"moment_space":
			enter_space(1)
			tutorial.begin(self)
			tutorial.jump_to(12)
		"modeground":
			board_ship()
			# skip the takeoff beat so this is a plain taxi frame
			ship.set("_cine", "")
			ship.set("_cine_t", 9.0)
			ship.set("_throttle", 0.0)
			_on_ship_cine_end()
		"modeair":
			board_ship()
			ship.set("_cine", "")
			ship.set("_cine_t", 9.0)
			var ap := player.global_position + Vector3(0, 0, -300.0)
			ship.global_position = Vector3(ap.x, world.height_at(ap.x, ap.z) + 120.0, ap.z)
			ship.set("_flight_pitch", 0.05)
			ship.set("_throttle", 0.8)
			ship.velocity = Vector3(0, 0, -60.0)
			_on_ship_cine_end()
			# hold the throttle key so the instrument reads what a pilot sees
			Input.action_press("ship_throttle_up")
		"climb":
			board_ship()
			var cp := player.global_position + Vector3(0, 0, -260.0)
			ship.global_position = Vector3(cp.x, world.height_at(cp.x, cp.z) + 560.0, cp.z)
			ship.set("_flight_pitch", 0.34)
			ship.set("_throttle", 1.0)
			ship.velocity = Vector3(0, 34.0, -70.0)
			hud.set_prompt("")
		"space1":
			enter_space(1)
		"orbit1":
			board_ship()
			var op := player.global_position + Vector3(0, 0, -260.0)
			ship.global_position = Vector3(op.x, world.height_at(op.x, op.z) + 700.0, op.z)
			ship.set("_flight_pitch", 0.34)
			ship.set("_throttle", 1.0)
			ship.velocity = Vector3(0, 40.0, -80.0)
		"landing1":
			board_ship()
			if ship != null:
				ship.global_position.y += 7.0
				ship.cine_freeze = 0.55
				ship.land()
		"takeoff1":
			board_ship()
			if ship != null:
				ship.cine_freeze = 1.9
		"takeoff2":
			board_ship()
			if ship != null:
				ship.cine_freeze = 0.5
		"intro1":
			play_intro()
			if intro != null:
				intro.freeze_t = 2.6
		"intro1b":
			play_intro()
			if intro != null:
				intro.freeze_t = 4.6
		"intro2":
			play_intro()
			if intro != null:
				intro.freeze_t = 6.6
		"intro3":
			play_intro()
			if intro != null:
				intro.freeze_t = 12.2
		"intro4":
			play_intro()
			if intro != null:
				intro.freeze_t = 17.0
		"intro5":
			play_intro()
			if intro != null:
				intro.freeze_t = 23.6
		"space":
			enter_space(1)
			space.set("_yaw", 0.18)
			space.set("_throttle", 0.9)
		"space_fight":
			enter_space(1)
			space.set("_yaw", 0.1)
			space.set("_throttle", 0.7)
			space.debug_spawn(2, 130.0)
		"creature":
			if not creatures.creatures.is_empty():
				var c: Creature = creatures.creatures[0]
				var at := c.global_position + Vector3(1.0, 0, 5.0)
				at.y = world.height_at(at.x, at.z) + 0.2
				player.global_position = at
				player.velocity = Vector3.ZERO


## Freezes the walkable world while a full-screen view is up.
func _set_world_active(on: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	player.process_mode = mode
	creatures.process_mode = mode
	if ship != null and is_instance_valid(ship):
		ship.process_mode = mode
	hud.visible = on
	player.look_enabled = on
	if not on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func open_menu() -> void:
	close_screens()
	menu = MainMenu.new()
	menu.name = "Menu"
	menu.start_on_continue = has_save_to_continue()
	menu.footer = save_footer()
	add_child(menu)
	menu.chosen.connect(_on_menu)
	_set_world_active(false)


## The bar along the bottom of the phone layout opens what used to need a key.
func _on_touch_panel(name: String) -> void:
	audio.play("ui_move", -12.0, 1.0)
	match name:
		"inv":
			if character.visible:
				close_screens()
			else:
				open_character()
		"craft":
			_toggle("craft")
		"map":
			if star_map.visible:
				close_screens()
			else:
				open_map()
		"upgrades":
			_toggle("upgrades")
		"pause":
			open_pause()


func open_map() -> void:
	close_screens()
	star_map.open(destinations, seed_value, visited, missions.chart_range, missions.sites_looted)
	_set_world_active(false)
	audio.play("ui_move", -12.0, 1.0)


func open_character() -> void:
	close_screens()
	if tutorial != null:
		tutorial.notify("satchel")
	character.refresh()
	character.visible = true
	_set_world_active(false)
	audio.play("ui_move", -12.0, 1.0)


func close_screens() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	star_map.close()
	character.visible = false
	hud.hide_all()
	_set_world_active(true)


## ESC mid-run. The world stops and only this listens, so nothing can wander
## off under the player while the frame is frozen.
func open_pause() -> void:
	if pause_menu != null:
		return
	close_screens()
	pause_menu = PauseMenu.new()
	pause_menu.name = "Pause"
	pause_menu.note = save_note()
	pause_menu.where = run_facts()
	pause_menu.cost = death_line()
	pause_menu.quit_note = quit_warning()
	add_child(pause_menu)
	pause_menu.chosen.connect(_on_pause)
	_set_world_active(false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	audio.play("ui_move", -12.0, 1.0)


func close_pause() -> void:
	if pause_menu != null:
		pause_menu.queue_free()
		pause_menu = null
	get_tree().paused = false
	_set_world_active(true)
	_release_mouse()


func _on_pause(action: String) -> void:
	audio.play("ui_confirm", -10.0, 1.1)
	match action:
		"resume":
			close_pause()
		"settings", "help":
			close_pause()
			_toggle(action)
		"save":
			close_pause()
			if saves.save_game(self):
				_last_save_msec = Time.get_ticks_msec()
				hud.toast("Progress saved")
			else:
				hud.toast("Save failed")
		"title":
			close_pause()
			open_menu()
		"quit_save":
			# the safe way out: write the run down, then close
			if saves.save_game(self):
				_last_save_msec = Time.get_ticks_msec()
			get_tree().quit()
		"quit":
			get_tree().quit()


## The objective, on demand: the same one the HUD names, with its progress.
func open_objectives() -> void:
	if objectives == null:
		objectives = ObjectivesScreen.new()
		objectives.name = "Objectives"
		add_child(objectives)
	objectives.open(missions)
	audio.play("ui_move", -12.0, 1.0)


func close_objectives() -> void:
	if objectives != null:
		objectives.close()


func _on_menu(action: String) -> void:
	audio.play("ui_confirm", -10.0, 1.1)
	match action:
		"new":
			start_new_run()
		"continue":
			close_screens()
			if saves.load_game(self):
				hud.toast("Progress loaded")
			else:
				hud.toast("No save found")
				tutorial.begin(self)
		"map":
			open_map()
		"settings", "help":
			close_screens()
			_toggle(action)
		"replay":
			close_screens()
			_replay_teaching = true
			tutorial.begin(self)
		"quit":
			get_tree().quit()


## Lift off: the cockpit flight, then touchdown on the chosen world.
func begin_jump(index: int) -> void:
	# the chart sets a course; it does not move him. He flies there.
	_course = index
	close_screens()
	if space != null:
		hud.toast("Course set - keep flying")
		return
	if ship != null and is_instance_valid(ship) and ship.flying:
		hud.toast("Course set - climb to leave the atmosphere")
	else:
		hud.toast("Course set - take off and climb to reach it")


## Orbital flight: the world is hidden, the ship flies in space, raiders come.
## He climbs out of the sky under his own power: the world sky has already
## darkened and the ship keeps its speed and heading into orbit.
func _leave_atmosphere() -> void:
	if space != null or cockpit != null or ship == null or not is_instance_valid(ship):
		return
	var handoff := {
		"velocity": ship.velocity,
		"yaw": float(ship.get("_flight_yaw")),
		"pitch": float(ship.get("_flight_pitch")),
	}
	enter_space(_course, handoff)


func enter_space(index: int, handoff: Dictionary = {}) -> void:
	if space != null:
		return
	close_screens()
	_set_world_active(false)
	world.visible = false
	if world.world_env != null:
		_saved_env = world.world_env.environment
		world.world_env.environment = null
	creatures.visible = false
	creatures.process_mode = Node.PROCESS_MODE_DISABLED
	player.visual.visible = false
	player.in_ship = true
	if ship != null and is_instance_valid(ship):
		ship.visible = false
	space = SpaceScene.new()
	space.name = "Space"
	add_child(space)
	var origin_p := PlanetParams.create(seed_value)
	var dest_p := PlanetParams.create(int(destinations[index]["seed"]))
	space.setup(index, origin_p, dest_p, handoff)
	space.land_requested.connect(_on_space_land)
	space.player_lost.connect(_on_space_lost)
	space.status.connect(_on_space_status)
	hud.visible = true
	hud.set_space_mode(true)
	hud.set_ship_mode("space", _ship_legend("space"))
	# the takeoff beat fades the HUD out; entering space mid-climb must not
	# inherit that fade, or he arrives with no instruments
	_hud_fade(1.0, 0.25)
	audio.set_engine(true)
	audio.stop_ambient()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	player.look_enabled = false


func exit_space() -> void:
	if space == null:
		return
	space.queue_free()
	space = null
	world.visible = true
	world.set_space_blend(0.0)
	if world.world_env != null and _saved_env != null:
		world.world_env.environment = _saved_env
	creatures.visible = true
	creatures.process_mode = Node.PROCESS_MODE_INHERIT
	player.visual.visible = true
	player.in_ship = false
	player.look_enabled = true
	if ship != null and is_instance_valid(ship):
		ship.visible = true
	hud.set_space_mode(false)
	hud.set_ship_mode("", "")
	audio.set_engine(false)


func _on_space_land(index: int) -> void:
	var handoff: Dictionary = {}
	if space != null:
		handoff = space.descent_handoff()
	exit_space()
	_arrive_in_atmosphere(index, handoff)


## Coming down: the new world is already streaming while he is still falling,
## and he is handed the ship in the air with his speed and heading, so the sky
## he was in a moment ago is the sky he is in now.
func _arrive_in_atmosphere(index: int, handoff: Dictionary) -> void:
	# he is standing on the world he dived at, so the next one is what is
	# charted: taking off again continues the journey instead of flying him
	# back to the planet he just landed on
	_course = (index + 1) % destinations.size()
	var dest: Dictionary = destinations[index]
	rebuild_world(int(dest["seed"]))
	settings.apply(get_viewport(), world, player)
	_set_world_active(true)
	var v: Vector3 = handoff.get("velocity", Vector3(0, 0, -60))
	if v.length() < 1.0:
		v = Vector3(0, 0, -60)
	v = v.limit_length(120.0)
	var dir := v.normalized()
	var at := Vector3(0.0, 0.0, 0.0)
	# below the 640 m line that hands him back to space: he arrives on the way
	# down, so the handover can never bounce him straight back into orbit
	at.y = world.height_at(at.x, at.z) + 600.0
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	ship.enter_airborne(player, audio, at, v, yaw, pitch)
	# the sky starts at the dark end and clears as he comes down
	world.set_space_blend(1.0)
	hud.set_ship_mode("atmosphere", _ship_legend("atmosphere"))
	_hud_fade(1.0, 0.25)
	hud.toast(String(dest["name"]) + " - atmosphere")
	audio.set_engine(true)
	audio.set_biome_ambience(world.planet.biome)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_space_lost() -> void:
	exit_space()
	# the hull is gone, and so is half of what he was carrying
	var lost: Array[String] = []
	for id in inventory.items.keys():
		var have := int(inventory.items[id])
		if have >= 2:
			inventory.remove(String(id), have / 2)
			lost.append(String(id))
	if lost.is_empty():
		hud.toast("Ship destroyed - recovered, and the hold was already empty")
	else:
		hud.toast("Ship destroyed - half the hold is gone with it")
	player.health = Player.MAX_HEALTH * 0.5
	player.shield = player.max_shield * 0.35
	player.global_position = player.spawn_point
	# the wreck is gone but he still has a ship: it is the one on the pad he
	# took off from, and it has to be standing on the ground and ready to board
	if ship != null and is_instance_valid(ship):
		ship.velocity = Vector3.ZERO
		ship.set("flying", false)
		ship.visible = true
		ship.place_on_ground()
	audio.set_biome_ambience(world.planet.biome)


func _on_space_status(shield: float, shield_max: float, hull: float, hull_max: float, target_m: float, _raiders: int) -> void:
	hud.set_ship_status(shield, shield_max, hull, hull_max, target_m)
	if space != null and space.landing_ready():
		hud.set_prompt("F  -  BEGIN DESCENT")
	else:
		hud.set_prompt("")


func _build_destinations() -> void:
	# Earth plus ten fixed-seed worlds: the same planet every time you return
	destinations.clear()
	var earth := PlanetParams.create(PlanetParams.EARTH_SEED)
	destinations.append({"seed": PlanetParams.EARTH_SEED, "name": earth.planet_name, "biome": earth.biome, "class": earth.atmosphere, "hazard": earth.hazard})
	for i in 10:
		var s := 7100 + i * 137
		var p := PlanetParams.create(s)
		destinations.append({"seed": s, "name": p.planet_name, "biome": p.biome, "class": p.atmosphere, "hazard": p.hazard})


## Touch layer: only on a phone, or when a capture asks for it by environment.
func _setup_touch() -> void:
	# Windows desktops with a touch panel must not lose the planet card to a
	# thumbstick they will never use, so only a real phone or an explicit ask.
	if not Device.wants_touch():
		return
	touch_layer = load("res://scripts/touch_controls.gd").new()
	add_child(touch_layer)
	touch_layer.panel.connect(_on_touch_panel)
	if hud != null:
		hud.set_touch_layout(true)


## Test hook: with ?probe in the page URL the game writes one line of its own
## state into the document title, so a browser test can assert what the input
## actually did instead of trusting a screenshot.
func _publish_probe() -> void:
	if not Device.probe or not Engine.has_singleton("JavaScriptBridge"):
		return
	var jb := Engine.get_singleton("JavaScriptBridge")
	var ammo := player.blaster.ammo if player.blaster != null else -1
	var mag := player.blaster.mag if player.blaster != null else -1
	var line := "x=%.2f,z=%.2f,yaw=%.3f,ammo=%d,bag=%d,craft=%d,w=%d,trig=%d,act=%d,mag=%d,look=%d,shots=%d,ib=%d,rel=%d,cd=%.2f,ship=%d" % [
		player.global_position.x, player.global_position.z, player.yaw, ammo,
		1 if character.visible else 0, 1 if hud.craft_panel.visible else 0,
		1 if Touch.down(KEY_W) else 0, 1 if Touch.trigger else 0,
		1 if Touch.active else 0, mag, 1 if player.look_enabled else 0,
		int(player.blaster.shots) if player.blaster != null else -1,
		1 if (interactor != null and interactor.blaster != null) else 0,
		1 if (player.blaster != null and player.blaster.reloading) else 0,
		player.blaster.cooldown if player.blaster != null else -1.0,
		1 if player.in_ship else 0]
	jb.eval("document.title = '%s'" % line)


var _clock_t := 0.0
var _clock_text := ""


## The planet card carries the world's clock, refreshed once a second rather
## than every frame: the label only changes when the minute does.
func _tick_clock(delta: float) -> void:
	_clock_t += delta
	if _clock_t < 1.0 or world == null or hud == null or hud.planet_time == null:
		return
	_clock_t = 0.0
	var line: String = world.day_text()
	if line != _clock_text:
		_clock_text = line
		hud.planet_time.text = line


var _moons_wired := false
var _look_at_moon := false


func _process(delta: float) -> void:
	_t += delta
	_tick_clock(delta)
	if _look_at_moon and world != null and player != null and world.moon_dirs.size() > 0:
		# the rig sits out along the player's facing and looks back past him, so
		# the sky the camera sees is behind that facing; settle the aim onto the
		# moon with a few steps of hill climbing on the real camera
		var md: Vector3 = world.moon_dirs[0]
		for _k in 24:
			player._update_camera(0.5)
			var f0: float = (-player.camera.global_transform.basis.z).dot(md)
			var y0: float = player.yaw
			var p0: float = player.pitch
			player.yaw = y0 + 0.04
			player._update_camera(0.5)
			var fy: float = (-player.camera.global_transform.basis.z).dot(md)
			player.yaw = y0
			player.pitch = clampf(p0 + 0.04, -1.2, 1.2)
			player._update_camera(0.5)
			var fp: float = (-player.camera.global_transform.basis.z).dot(md)
			player.yaw = y0 + (fy - f0) / 0.04 * 0.12
			player.pitch = clampf(p0 + (fp - f0) / 0.04 * 0.12, -1.2, 1.2)
		# then lift the aim so the moon clears his head in the frame
		var want_y := 210.0
		for _k in 6:
			player._update_camera(0.5)
			var y0: float = player.camera.unproject_position(player.camera.global_position + md * 1000.0).y
			player.pitch = clampf(player.pitch + 0.02, -1.2, 1.2)
			player._update_camera(0.5)
			var y1: float = player.camera.unproject_position(player.camera.global_position + md * 1000.0).y
			var slope: float = (y1 - y0) / 0.02
			if absf(slope) < 1.0:
				break
			player.pitch = clampf(player.pitch + (want_y - y0) / slope, -1.2, 1.2)
	if not _moons_wired and world != null and hud != null and hud.moon_layer != null:
		hud.moon_layer.setup(player, world)
		_moons_wired = true
	if player == null or world == null:
		return
	if space != null:
		hud.set_mission(missions.title(), missions.objective_text(), 0.0, missions.fraction(), missions.reward_text())
		return
	_process_combat_capture(delta)

	var flying := ship != null and is_instance_valid(ship) and ship.flying
	if flying and space == null and cockpit == null:
		var alt := ship.altitude()
		world.set_space_blend(clampf((alt - 220.0) / 420.0, 0.0, 1.0))
		if alt >= 640.0:
			_leave_atmosphere()
			return
	# the screen changes with the seat, once, when he gets in or out of it
	_publish_probe()
	if flying != _hud_flight:
		_hud_flight = flying
		hud.set_cockpit_mode(flying)
		if touch_layer != null:
			touch_layer.set_flight(flying)
	var near_ship := ship != null and is_instance_valid(ship) and not flying and player.global_position.distance_to(ship.global_position) < 9.5
	var prompt := ""
	if flying:
		prompt = ""
	elif near_ship:
		prompt = "F  -  BOARD SHIP"
	elif interactor != null:
		prompt = interactor.prompt_text()
	hud.set_prompt(prompt)
	if flying and ship != null and is_instance_valid(ship):
		hud.set_ship_mode(ship.mode_name, _ship_legend(ship.mode_name))
		hud.set_flight_state(true, ship.throttle_level(), ship.gear_down, ship.shields_up)
	else:
		hud.set_ship_mode("", "")
		hud.set_flight_state(false)
	hud.set_mine(interactor.mine_progress if interactor else 0.0)
	var fwd := -player.camera.global_transform.basis.z
	var heading := rad_to_deg(atan2(fwd.x, -fwd.z))
	var ship_dist := 0.0
	if ship != null and is_instance_valid(ship):
		ship_dist = player.global_position.distance_to(ship.global_position)
	hud.set_compass(heading, (ship.altitude() if flying else ship_dist))
	# one waypoint for the nearest pylon, never a crowd of them
	if beacon != null and is_instance_valid(beacon):
		var tb := beacon.global_position - player.global_position
		var bdelta := wrapf(rad_to_deg(atan2(tb.x, -tb.z)) - heading, -180.0, 180.0)
		hud.set_beacon_waypoint(bdelta, Vector2(tb.x, tb.z).length())
	else:
		hud.clear_beacon_waypoint()
	# the outpost speaks only when he is close to it: it is a find, not a chore
	if site != null and is_instance_valid(site):
		var ts := site.global_position - player.global_position
		var sd := Vector2(ts.x, ts.z).length()
		if sd < 150.0:
			hud.set_site_waypoint(wrapf(rad_to_deg(atan2(ts.x, -ts.z)) - heading, -180.0, 180.0), sd, site.looted)
			var to_cache := site.cache_position - player.camera.global_position
			var look := (-player.camera.global_transform.basis.z).dot(to_cache.normalized())
			if not site.looted and to_cache.length() < Site.CACHE_REACH and look > 0.8 and Touch.down(KEY_E):
				site.open_cache()
		else:
			hud.clear_site_waypoint()
	else:
		hud.clear_site_waypoint()
	# the contract board settles on its own, once a second, so a payout never
	# depends on the player opening a screen to notice it
	if missions.done() and missions.contracts_ready() and _t - _contract_t > 1.0:
		_contract_t = _t
		var paid: Dictionary = missions.settle_contracts()
		if not paid.is_empty():
			_quiet_gain = true
			for k in paid.keys():
				inventory.add(String(k), int(paid[k]))
			_quiet_gain = false
			hud.toast("Contract complete - " + missions._contract_reward_text(paid))
	# mission readout: distance follows whatever the current objective points at.
	# -1 means "there is nothing to walk to yet", which is not the ship's range.
	var mdist := -1.0 if missions.current_id() == "beacon" and (beacon == null or not is_instance_valid(beacon)) else ship_dist
	var cur := missions.current()
	if missions.current_id() == "beacon" and beacon != null and is_instance_valid(beacon):
		mdist = player.global_position.distance_to(beacon.global_position)
	elif bool(cur.get("kill", false)):
		var nearest := 1e9
		for c in creatures.creatures:
			if is_instance_valid(c) and c.hostile and c.hp > 0.0:
				nearest = minf(nearest, player.global_position.distance_to(c.global_position))
		mdist = -1.0 if nearest > 1e8 else nearest
	elif String(cur.get("ore", "")) != "":
		# point at the nearest deposit of the ore this link asks for, so the
		# readout never sends him to a rock that cannot count
		var want := String(cur.get("ore", ""))
		var ore_d := 1e9
		for chunk in world.chunks.values():
			for child in chunk.get_children():
				if child is WorldResource and String(child.kind) == want:
					ore_d = minf(ore_d, player.global_position.distance_to(child.global_position))
		mdist = -1.0 if ore_d > 1e8 else ore_d
	if missions.done() and not missions.contracts.is_empty():
		# with the chain finished the card used to read "all objectives complete"
		# and a distance to the ship, which is a dead readout where the player's
		# only guide should be. It now shows the first contract still open.
		var open_c: Dictionary = {}
		for c in missions.contracts:
			if missions.contract_progress(c) < int(c["need"]):
				open_c = c
				break
		if open_c.is_empty():
			open_c = missions.contracts[0]
		var frac := clampf(float(missions.contract_progress(open_c)) / float(int(open_c["need"])), 0.0, 1.0)
		hud.set_mission("Standing contracts",
			"%s   -   %d of 3 done" % [missions.contract_line(open_c), _contracts_done_count()],
			-1.0, frac, String(open_c["reward_text"]))
	else:
		hud.set_mission(missions.title(), missions.objective_text(), mdist, missions.fraction(), missions.reward_text())
	hud.set_exploration(float(world.mined.size()) / 30.0)
	if audio != null:
		audio.set_jet(player.jet_active)
	if ship != null and is_instance_valid(ship) and ship_dist < 10.0 and not flying:
		player.refill_oxygen(28.0 * delta)

	var gh := world.height_at(player.global_position.x, player.global_position.z)
	var camd := player.camera.global_position.distance_to(player.global_position)
	var d := "chunks %d   -   %d fps\n%s   -   %.1f m/s   vy %.1f\npos %.1f, %.1f, %.1f   ground %.1f   dy %.1f\ncam %.1f   floor %s\ncreatures %d   -   quality %s" % [
		world.chunks.size(), Engine.get_frames_per_second(), player.state_name(),
		player.move_speed, player.velocity.y,
		player.global_position.x, player.global_position.y, player.global_position.z,
		gh, player.global_position.y - gh, camd, str(player.is_on_floor()),
		creatures.creatures.size() if creatures else 0, settings.quality_name()
	]
	hud.set_debug(d)


## The keys that matter in the context he is in, shown under the mode word.
func _ship_legend(mode: String) -> String:
	match mode:
		"ground":
			return "W/S THROTTLE   A/D STEER   SPACE BRAKE   SHIFT TAKEOFF   G GEAR   X SHIELDS   V WEAPONS   ALT LOOK"
		"atmosphere":
			return "W/S THROTTLE   MOUSE STEER   A/D ROLL   Q/E RUDDER   SPACE CLIMB   SHIFT BOOST   X SHIELDS   ALT LOOK"
		_:
			return "W/S THROTTLE   MOUSE STEER   A/D ROLL   Q/E STRAFE   SPACE THRUST   Z DAMPERS   TAB TARGET   CLICK FIRE   ALT LOOK"


func _unhandled_input(event: InputEvent) -> void:
	if intro_video != null:
		if (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
			_end_intro_video()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	# A dead suit is a state, not a menu. While he is down the only keys that
	# answer are waking up and pausing, so the fabricator cannot open on top of
	# the death screen and the screen stays the one thing he has to read.
	if player != null and player._dead and k != KEY_ESCAPE:
		return
	match k:
		KEY_I:
			if character.visible:
				close_screens()
			elif cockpit == null:
				open_character()
		KEY_C:
			_toggle("craft")
		KEY_M:
			if cockpit == null:
				# one key, one action: M closes the chart it opened instead of
				# rebuilding it under him and losing the planet he had picked
				if star_map.visible:
					close_screens()
				else:
					open_map()
				get_viewport().set_input_as_handled()
		KEY_P:
			_toggle("settings")
		KEY_H:
			_toggle("help")
		KEY_F3:
			hud.set_debug_visible(not hud.debug_label.visible)
		KEY_F:
			if cockpit != null:
				pass
			elif space != null:
				if not space.begin_descent():
					hud.toast("Not close enough to the planet")
			elif ship != null and is_instance_valid(ship) and ship.flying:
				if ship.altitude() < 14.0:
					ship.land()
					hud.toast("Touchdown")
					audio.play("ui_move", -10.0, 0.9)
				else:
					hud.toast("Too high to land - descend first")
			elif _near_ship():
				board_ship()
			elif star_map.visible:
				close_screens()
				get_viewport().set_input_as_handled()
			else:
				open_map()
				get_viewport().set_input_as_handled()
		KEY_O:
			if objectives != null and objectives.visible:
				close_objectives()
			else:
				open_objectives()
		KEY_U:
			_toggle("upgrades")
		KEY_ESCAPE:
			if cockpit != null:
				pass
			elif star_map.visible:
				# the chart is the outermost screen he can be looking at, so it is
				# the first thing Escape closes, whatever is flagged open behind it
				close_screens()
			elif objectives != null and objectives.visible:
				close_objectives()
			elif hud.any_panel_open():
				hud.hide_all()
				_release_mouse()
			elif character.visible or star_map.visible:
				close_screens()
			elif menu != null:
				close_screens()
			elif pause_menu != null:
				close_pause()
			else:
				open_pause()
		KEY_F5:
			if saves.save_game(self):
				hud.toast("Progress saved")
				audio.play("ui_move", -10.0, 1.1)
			else:
				hud.toast("Save failed")
		KEY_F9:
			if saves.load_game(self):
				hud.toast("Progress loaded")
				audio.play("ui_move", -10.0, 0.9)
			else:
				hud.toast("No save found")
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			_number(k - KEY_1)
		KEY_0:
			_number(9)
		KEY_MINUS:
			_number(10)
		KEY_BACKSPACE:
			if tutorial.active:
				tutorial.skip()
				hud.toast("Teaching off - H has the controls")


func _number(i: int) -> void:
	if hud.is_open("settings") and i >= 5 and i <= 7:
		var kind: String = ["music", "sfx", "amb"][i - 5]
		settings.step_volume(kind)
		audio.apply_volumes()
		hud.refresh_settings(settings)
		audio.play("ui_confirm", -10.0, 1.0)
		return
	if hud.is_open("craft"):
		if crafting.craft(i, inventory, player):
			audio.play("ui_switch", -9.0, 1.2)
		else:
			hud.toast("Missing materials")
			audio.play("ui_confirm", -12.0, 0.8)
		hud.refresh_crafting(crafting, inventory)
	elif hud.is_open("map"):
		if i < destinations.size():
			travel(i)
	elif hud.is_open("upgrades"):
		if i < upgrades.TRACKS.size():
			var tid := String(upgrades.TRACKS[i]["id"])
			if upgrades.cost_text(tid) == "MAX":
				hud.toast("Already at max level")
			elif upgrades.buy(tid, inventory):
				audio.play("ui_switch", -8.0, 1.3)
			else:
				hud.toast("Missing materials")
				audio.play("ui_confirm", -12.0, 0.8)
			hud.refresh_upgrades(upgrades, inventory)
	elif hud.is_open("settings"):
		if i < 3:
			settings.set_quality(i)
			settings.apply(get_viewport(), world, player)
			hud.refresh_settings(settings)
			hud.toast("Graphics: " + settings.quality_name())


func _toggle(name: String) -> void:
	# the fabricator, the satchel and the upgrades are places he stands in, not
	# things he does in the pilot's seat
	if player != null and player.in_ship and (name == "craft" or name == "inv" or name == "upgrades"):
		hud.toast("Not while flying - land first")
		audio.play("ui_switch", -12.0, 0.9)
		return
	var was := hud.is_open(name)
	hud.hide_all()
	if was:
		_release_mouse()
		return
	hud.show_panel(name, true)
	match name:
		"inv":
			hud.refresh_inventory()
			if tutorial != null:
				tutorial.notify("satchel")
		"craft":
			hud.refresh_crafting(crafting, inventory)
		"craftfull":
			inventory.add("ferrite", 40)
			inventory.add("carbon", 30)
			inventory.add("sodium", 18)
			inventory.add("plating", 1)
			inventory.add("cell", 1)
			_toggle("craft")
		"upgrades":
			hud.refresh_upgrades(upgrades, inventory)
		"map":
			hud.set_orbital(destinations)
		"settings":
			hud.refresh_settings(settings)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.look_enabled = false
	audio.play("ui_move", -12.0, 1.0)


func _release_mouse() -> void:
	player.look_enabled = true


func travel(index: int) -> void:
	var dest: Dictionary = destinations[index]
	if ship != null and is_instance_valid(ship) and ship.flying:
		ship.land()
	hud.hide_all()
	_release_mouse()
	hud.toast("Jumping to " + String(dest["name"]))
	audio.play("engine_loop", -8.0, 1.0)
	rebuild_world(int(dest["seed"]))
	settings.apply(get_viewport(), world, player)


func _on_crafted(id: String, message: String) -> void:
	if id == "beacon":
		missions.beacon_seed = seed_value
		var fwd := -player.camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		_place_beacon(player.global_position + fwd * 2.8)
		message = "Signal beacon deployed - reach it"
	hud.toast(message)
	if tutorial != null:
		tutorial.notify("craft")
	hud.refresh_inventory()
	if hud.is_open("upgrades"):
		hud.refresh_upgrades(upgrades, inventory)


func on_creature_died(kind: String, species: String, pos: Vector3) -> void:
	if species == "stalker":
		missions.notify_hostile_killed()
	var amount := 3 if species == "grazer" else 5
	_quiet_gain = true
	inventory.add(kind, amount)
	_quiet_gain = false
	hud.toast("Recovered %d %s" % [amount, inventory.label_for(kind)])
	audio.play("pickup_clink", -10.0, 1.3)


## --- missions, upgrades, the beacon and free flight -----------------------

var _full_t := -99.0


func _on_inventory_full(left: int) -> void:
	# said once every few seconds, not on every rock: the satchel being full is
	# a fact he needs to learn, not a message he needs to read forty times
	if _t - _full_t < 3.0:
		return
	_full_t = _t
	hud.toast("Satchel full - %d left on the ground" % left)


func _on_gained(id: String, amount: int) -> void:
	if missions != null and not _quiet_gain:
		missions.notify_mined(id, amount)


func _on_step(loud: bool) -> void:
	if audio != null:
		audio.play_step(-13.0 if loud else -16.0)


## The link that just began, said once, in the world. The teaching keeps its
## own voice; this only speaks when the teaching is not.
func _announce_link() -> void:
	if missions == null or missions.done() or hud == null:
		return
	if tutorial != null and tutorial.active:
		return
	var hint := missions.hint()
	if hint == "":
		return
	# the plan changing gets its own weight: a soft rising cue under the line
	if audio != null:
		audio.play("link", -10.0, 1.0)
	hud.say_once(hint)


func _on_objective_complete(_index: int, title: String, reward_text: String) -> void:
	var c: Dictionary = MissionManager.CHAIN[_index]
	var reward: Dictionary = c.get("reward", {})
	# the reward for one link must not pay for the next one: a carbon payout
	# would otherwise complete a carbon objective the moment it was handed over
	_quiet_gain = true
	for k in reward.keys():
		inventory.add(String(k), int(reward[k]))
	_quiet_gain = false
	var up := String(c.get("reward_upgrade", ""))
	if up != "":
		upgrades.grant(up)
	upgrades.apply(player, player.blaster)
	missions.last_title = title
	missions.last_reward = reward_text
	# one link is not the mission: the banner says which of the two happened
	hud.banner("LINK COMPLETE")
	hud.toast("%s  -  %s" % [title, reward_text])
	audio.play("link", -6.0, 1.0)
	hud.refresh_inventory()
	# a link is the natural checkpoint: write it down before he wanders off
	_autosave()
	# let the completion land, then say what the new link wants, once
	await get_tree().create_timer(1.1).timeout
	_announce_link()


func _contracts_done_count() -> int:
	var n := 0
	for c in missions.contracts:
		if missions.contract_progress(c) >= int(c["need"]):
			n += 1
	return n


func _on_chain_complete() -> void:
	missions.build_contracts()
	hud.banner("MISSION COMPLETE")
	hud.toast("Every objective cleared. The system is yours.")
	audio.play("mission", -4.0, 1.0)


func _on_upgrade_bought(_id: String, level: int, label: String) -> void:
	upgrades.apply(player, player.blaster)
	hud.toast("%s  level %d" % [label, level])
	audio.play("upgrade", -5.0, 1.0)
	hud.refresh_inventory()


## One outpost per world, at a place the seed picks. It is placed from the
## landing site outward so he can walk to it, and never under water.
func _place_site(spawn: Vector3) -> void:
	if site != null and is_instance_valid(site):
		site.queue_free()
		site = null
	if world == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var planet: PlanetParams = world.planet
	var pos := spawn + Vector3(0.0, 0.0, -120.0)
	pos.y = world.height_at(pos.x, pos.z)
	var best_score := -1.0
	for attempt in 28:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(70.0, 150.0)
		var p := spawn + Vector3(cos(ang), 0.0, sin(ang)) * dist
		p.y = world.height_at(p.x, p.z)
		if planet.has_water and p.y < planet.sea_level + 2.5:
			continue
		# an outpost needs level ground: it is a building, and a building on a
		# cliff either floats or buries itself. The flattest spot found wins even
		# if none is perfect, because falling back to the spawn puts a dome in
		# the player's face on the first frame of a new run.
		var lo := p.y
		var hi := p.y
		for k in 4:
			var a := TAU * float(k) / 4.0
			var hh := world.height_at(p.x + cos(a) * 3.6, p.z + sin(a) * 3.6)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		var slope := planet.slope_at(p.x, p.z)
		var score := 1.0 / (1.0 + (hi - lo) + slope * 4.0)
		if score > best_score:
			best_score = score
			pos = p
			if hi - lo < 0.5 and slope < 0.2:
				break
	site = Site.new()
	site.name = "Site"
	add_child(site)
	site.global_position = pos
	site.build(seed_value, planet, missions.sites_looted.has(str(seed_value)), spawn - pos)
	site.cache_opened.connect(_on_cache_opened)


func _on_cache_opened(reward: Dictionary) -> void:
	missions.sites_looted[str(seed_value)] = true
	_quiet_gain = true
	for k in reward.keys():
		inventory.add(String(k), int(reward[k]))
	_quiet_gain = false
	audio.play("ui_confirm", -8.0, 1.0)
	hud.toast("Cache opened - " + site.reward_text())


func _place_beacon(pos: Vector3, announce: bool = true) -> void:
	if beacon != null and is_instance_valid(beacon):
		beacon.queue_free()
	beacon = Beacon.new()
	beacon.name = "SignalBeacon"
	add_child(beacon)
	var p := pos
	p.y = world.height_at(p.x, p.z)
	beacon.setup(world, p, player)
	beacon.reached.connect(_on_beacon_reached)
	if announce:
		missions.notify_beacon_built()


func _on_beacon_reached() -> void:
	var before: int = missions.chart_range
	missions.notify_beacon_reached()
	if missions.chart_range > before:
		hud.toast("Signal beacon reached - chart range %d of %d" % [missions.chart_range, destinations.size()])
	else:
		hud.toast("Signal beacon reached")
	audio.play("link", -7.0, 1.1)


## Cinematic beats own the frame: the HUD leaves while the ship moves and
## comes back when control does.
var _hud_tween: Tween
## Teaching is a first-run thing. A save means he has played, so the moments
## stay quiet until he asks for them again from the menu.
var _replay_teaching := false


func teaching_on() -> bool:
	return _replay_teaching or saves == null or not saves.has_save()


## One line, once: the keys live behind H, and now he knows.
func point_at_help() -> void:
	var line := "Controls live behind H."
	hud.show_tutorial(-1, "", "H", line, 0)
	get_tree().create_timer(4.5).timeout.connect(func() -> void: hud.hide_cue_if(line))


## One owner for the HUD fade, so a new fade always cancels the old one
## instead of fighting it for the same property.
func _hud_fade(to: float, secs: float) -> void:
	if hud == null or hud.root == null:
		return
	if _hud_tween != null and _hud_tween.is_valid():
		_hud_tween.kill()
	_hud_tween = create_tween()
	_hud_tween.tween_property(hud.root, "modulate:a", to, secs)


func _on_ship_cine_begin() -> void:
	_hud_fade(0.0, 0.3)


func _on_ship_cine_end() -> void:
	_hud_fade(1.0, 0.45)


## An arrival is worth one word, not a status line.
func _on_ship_took_off() -> void:
	hud.banner("LIFT OFF")


func _on_ship_landed(at: Vector3) -> void:
	hud.banner("TOUCHDOWN")
	visited[str(seed_value)] = true
	_autosave()
	if player != null and ship != null:
		player.spawn_point = ship.global_position + Vector3(6.0, 0.0, 6.0)


func _near_ship() -> bool:
	return ship != null and is_instance_valid(ship) and not ship.flying and player.global_position.distance_to(ship.global_position) < 9.5


func board_ship() -> void:
	if ship == null or not is_instance_valid(ship):
		return
	close_screens()
	ship.board(player, audio)
	audio.set_jet(false)
	hud.toast("Engines up - W to fly")


var _contract_t := -99.0
var _cap_combat := ""
var _cap_t := 0.0
var _cap_c: Creature
var _cap_hits := 0
var _cap_hurt := 0
var _cap_dead := false


## Beacon on the ground ahead with the mission panel tracking it.
func _capture_beacon() -> void:
	missions.index = 1
	missions.progress = 1
	missions.beacon_built = true
	var fwd := Vector3(0, 0, -1)
	var p := player.global_position + fwd * 8.0 + Vector3(2.0, 0, 0)
	p.y = world.height_at(p.x, p.z)
	_place_beacon(p, false)
	player.yaw = 0.0
	player.pitch = 0.02


## Airborne: the ship climbing away from the landing site, chase camera on.
func _capture_flight() -> void:
	board_ship()
	var fwd := Vector3(0, 0, -1)
	var p := player.global_position + fwd * 70.0
	ship.global_position = Vector3(p.x, world.height_at(p.x, p.z) + 46.0, p.z)
	ship.set("_flight_yaw", 0.4)
	ship.set("_flight_pitch", -0.12)
	ship.set("_throttle", 0.85)
	ship.velocity = Vector3(0, 2.0, -30.0)
	hud.set_prompt("W / S  THROTTLE     MOUSE  STEER     SPACE  CLIMB     F  LAND     M  ORBITAL JUMP")


## Landed somewhere new: fly out, set down, climb out and look back at the ship.
func _capture_land() -> void:
	board_ship()
	# set down on the flattest patch out there, so the hull is not half behind a crest
	var best := Vector3(90.0, 0, -190.0)
	var score := INF
	for k in 24:
		var dir := Vector3(sin(k * 0.37), 0, -cos(k * 0.37))
		var c := player.global_position + dir * 165.0
		var hs: Array[float] = []
		for off in [Vector3(0, 0, -3.1), Vector3(-1.75, 0, 2.2), Vector3(1.75, 0, 2.2), Vector3(0, 0, 9.0)]:
			hs.append(world.height_at(c.x + off.x, c.z + off.z))
		var spread: float = hs.max() - hs.min()
		# the steepest patch out there, which is where a hull set down badly shows
		# it: the fit has to take the slope instead of burying a wing
		var s2 := -spread
		if s2 < score:
			score = s2
			best = c
	var dest := best
	var h := world.height_at(dest.x, dest.z)
	ship.global_position = Vector3(dest.x, h + 34.0, dest.z)
	ship.velocity = Vector3(0, -6.0, -12.0)
	ship.land()
	# step clear of the hull so the chase camera is not pressed into it
	var away := (player.global_position - ship.global_position)
	away.y = 0.0
	away = away.normalized()
	var stand := ship.global_position + away * 16.0
	stand.y = world.height_at(stand.x, stand.z) + 1.2
	player.global_position = stand
	var to_ship := ship.global_position - player.global_position
	player.yaw = atan2(-to_ship.x, -to_ship.z)
	player.pitch = 0.02
	var fit := ship.ground_fit(ship.global_position, ship.rotation.y)
	var rb := Basis.from_euler(fit["rot"])
	var legs := ""
	for off in [Vector3(0, 0, -3.1), Vector3(-1.75, 0, 2.2), Vector3(1.75, 0, 2.2)]:
		var w: Vector3 = ship.global_position + rb * off
		legs += " %.2f" % (w.y - world.height_at(w.x, w.z))
	print("LAND FIT pitch=%.3f roll=%.3f spread=%.2f leg_clearance=%s" % [fit["rot"].x, fit["rot"].z, score, legs])
	hud.toast("Touchdown - 190 m from the landing site")


## Sets up a stalker a few metres ahead and drives the fight for the frame grabber.
func _capture_combat(view: String) -> void:
	_cap_combat = view
	_cap_t = 0.0
	var th := world.planet.threat()
	if th <= 0.0:
		# force a hostile world for the shot
		rebuild_world(7374)
		settings.apply(get_viewport(), world, player)
		close_screens()
	var fwd := Vector3(0, 0, -1)
	var side := Vector3(-2.1, 0, 0) if view == "combat" else Vector3(0.9, 0, 0)
	var p := player.global_position + fwd * (5.2 if view == "combat" else 4.2) + side
	p.y = world.height_at(p.x, p.z) + 0.1
	_cap_c = creatures.spawn_hostile_at(p)
	_cap_c.docile = view == "combat"
	_cap_hits = 0
	_cap_hurt = 0
	_cap_dead = false
	if not _cap_c.died.is_connected(_cap_on_died):
		_cap_c.died.connect(_cap_on_died)
	player.invulnerable = 9999.0 if view == "combat" else 0.0
	if not player.blaster.hit_marker.is_connected(_cap_on_hit):
		player.blaster.hit_marker.connect(_cap_on_hit)
	player.yaw = 0.0
	player.pitch = 0.08


func _cap_on_hit(_lethal: bool) -> void:
	_cap_hits += 1


func _cap_on_died(_c: Creature) -> void:
	_cap_dead = true


func _cap_on_damaged(amount: float, _from: Vector3) -> void:
	if amount >= 5.0:
		_cap_hurt += 1


func _process_combat_capture(delta: float) -> void:
	if _cap_combat == "":
		return
	_cap_t += delta
	if _cap_c == null or not is_instance_valid(_cap_c):
		return
	var b := player.blaster
	var to := _cap_c.global_position + Vector3(0, 0.9 * _cap_c.size, 0)
	var flat := Vector3(to.x - player.global_position.x, 0, to.z - player.global_position.z)
	player.yaw = atan2(-flat.x, -flat.z)
	var dy := to.y - player.camera.global_position.y
	player.pitch = clampf(atan2(dy, flat.length()), -0.5, 1.0)
	if _cap_combat == "combat":
		# two hits in, stop firing so the frame lands on the impact
		if _cap_t > 0.3 and _cap_hits < 2:
			b.try_fire()
	elif _cap_combat == "hurt":
		pass
	elif _cap_combat == "kill":
		if _cap_c.hp > 0.0:
			b.try_fire()
