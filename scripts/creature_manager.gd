class_name CreatureManager
extends Node3D
## Keeps a handful of creatures alive around the player and recycles them.

signal creature_died(creature: Creature)

var world: World
var player: Player
var max_creatures := 8
var spawn_radius_min := 16.0
var spawn_radius_max := 40.0
var despawn_radius := 95.0
var creatures: Array[Creature] = []
var _timer := 0.0
var _calm := 30.0
var hostile_cap := 0
var _rng := RandomNumberGenerator.new()
## The landing clearing: nothing spawns or is seeded inside this radius of the
## parked ship, so the opening shot and the first steps are never blocked by
## an animal standing in the camera.
var clear_center := Vector3.ZERO
var clear_radius := 0.0


func _in_clearing(p: Vector3) -> bool:
	if clear_radius <= 0.0:
		return false
	return Vector2(p.x - clear_center.x, p.z - clear_center.z).length() < clear_radius


func setup(p_world: World, p_player: Player) -> void:
	world = p_world
	player = p_player
	_rng.seed = int(world.planet.seed_value) * 7 + 13
	max_creatures = clampi(int(round(6.0 * world.planet.fauna_density)), 2, 12)
	_timer = 0.4
	_calm = 4.0
	hostile_cap = 1 + int(round(world.planet.threat() * 2.0)) if world.planet.threat() > 0.0 else 0


func seed_initial(count: int, center: Vector3, dir: Vector3) -> void:
	# wildlife that is actually in view of the landing site: search a fan of
	# directions ahead of the astronaut for flat, dry ground
	var fwd := Vector3(dir.x, 0, dir.z).normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var placed := 0
	for i in count:
		var best: Vector3 = Vector3.ZERO
		var best_score := -1.0
		for k in 9:
			var ang := (float(k) - 4.0) * 0.16 + 0.34
			var dist := 26.0 + float(i) * 7.0 + _rng.randf_range(-2.0, 2.0)
			var p := center + (fwd * cos(ang) + right * sin(ang)) * dist
			var h: float = world.height_at(p.x, p.z)
			if world.planet.has_water and h < world.planet.sea_level + 1.5:
				continue
			if _in_clearing(p):
				continue
			var slope: float = world.planet.slope_at(p.x, p.z)
			if slope > best_score:
				best_score = slope
				best = Vector3(p.x, h + 0.4, p.z)
		if best_score < 0.0:
			continue
		var species := "grazer" if i % 2 == 0 else "floater"
		if world.planet.biome == "earth":
			species = "grazer"
		elif i == 0 and world.planet.threat() > 0.0:
			species = "stalker"
		var c := Creature.new()
		c.name = "Creature_seed_%d" % i
		add_child(c)
		c.setup(world, player, species, _rng, best)
		c.died.connect(_on_died)
		creatures.append(c)
		placed += 1


func _process(delta: float) -> void:
	if world == null or player == null:
		return
	_timer -= delta
	_calm -= delta
	_cleanup()
	if _timer <= 0.0 and creatures.size() < max_creatures:
		_timer = 1.1
		_try_spawn()


func _cleanup() -> void:
	var keep: Array[Creature] = []
	for c in creatures:
		if not is_instance_valid(c) or c.is_queued_for_deletion():
			continue
		if c.global_position.distance_to(player.global_position) > despawn_radius:
			c.queue_free()
			continue
		keep.append(c)
	creatures = keep


func _try_spawn() -> void:
	for attempt in 12:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(spawn_radius_min, spawn_radius_max)
		var p := player.global_position + Vector3(cos(a) * r, 0, sin(a) * r)
		var h: float = world.height_at(p.x, p.z)
		if world.planet.has_water and h < world.planet.sea_level + 1.5:
			continue
		p.y = h + 0.4
		var species := "grazer"
		var th: float = world.planet.threat()
		var roll := _rng.randf()
		if roll < 0.6:
			species = "grazer"
		elif roll < 0.8:
			species = "floater"
		else:
			species = "stalker"
		if th <= 0.0 or species == "stalker":
			# hostile spawn chance scales with the planet's hazard rating
			if _calm > 0.0 or _hostile_count() >= hostile_cap or _rng.randf() > 0.25 + th * 0.55:
				species = "grazer" if roll < 0.75 else "floater"
		if p.distance_to(player.global_position) < 24.0:
			continue
		if _in_clearing(p):
			continue
		var c := Creature.new()
		c.name = "Creature_%d" % (_rng.randi() % 100000)
		add_child(c)
		c.setup(world, player, species, _rng, p)
		c.died.connect(_on_died)
		creatures.append(c)
		return


func _hostile_count() -> int:
	var n := 0
	for c in creatures:
		if is_instance_valid(c) and c.hostile:
			n += 1
	return n


## Developer hook: put one hostile animal a set distance in front of the player.
func spawn_hostile_at(pos: Vector3) -> Creature:
	var c := Creature.new()
	c.name = "Creature_hostile"
	add_child(c)
	c.setup(world, player, "stalker", _rng, pos)
	c.died.connect(_on_died)
	creatures.append(c)
	return c


func _on_died(c: Creature) -> void:
	var pos := c.global_position
	var kind := "carbon" if not c.hostile else "sodium"
	creature_died.emit(c)
	var parent := get_parent()
	if parent and parent.has_method("on_creature_died"):
		parent.on_creature_died(kind, c.species, pos)
