class_name SpaceScene
extends Node3D
## Orbital flight: the explorer's ship in space, the destination world growing
## ahead, and raiders that chase and shoot. Owns its own sky, sun and camera.

signal land_requested(index: int)
signal player_lost
signal status(shield: float, shield_max: float, hull: float, hull_max: float, target_m: float, raiders: int)

const MAX_SPEED := 240.0
const BOOST := 1.9
const ACCEL := 46.0
const TURN := 0.0021
const FIRE_CD := 0.22
const BOLT_SPEED := 420.0
const BOLT_DAMAGE := 14.0
const LAND_RANGE := 1400.0

var index := 0
var dest: PlanetParams
var origin: PlanetParams
var ship: Node3D
var camera: Camera3D
var _reticle: Control


## Target brackets drawn over the nearest raider, with its range underneath.
class TargetReticle extends Control:
	func _draw() -> void:
		var box: float = float(get_meta("box", 26.0))
		var range_m: int = int(get_meta("range", 0))
		var c := Color(1.0, 0.45, 0.32, 0.92)
		var h := box * 0.5
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var corner := Vector2(sx * h, sy * h)
				draw_line(corner, corner - Vector2(sx * box * 0.34, 0.0), c, 2.0)
				draw_line(corner, corner - Vector2(0.0, sy * box * 0.34), c, 2.0)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-40.0, h + 18.0), "%d m" % range_m, HORIZONTAL_ALIGNMENT_CENTER, 80.0, 14, c)
var shield := 100.0
var shield_max := 100.0
var hull := 120.0
var hull_max := 120.0
var velocity := Vector3.ZERO
var pirates: Array[PirateShip] = []
var target_pos := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _throttle := 0.0
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _cam_ready := false
var _fire_t := 0.0
var _shield_delay := 0.0
var _bolts: Array = []
var _bolt_mesh: ArrayMesh
var _bolt_mat: StandardMaterial3D
var _t := 0.0
var _spawn_t := 6.0
var _rng := RandomNumberGenerator.new()
var _planet_below: MeshInstance3D
var _dest_globe: MeshInstance3D
var _engine_glow: Array[StandardMaterial3D] = []
var _dest_radius := 6200.0
var _descending := false
var dampers_on := true
var weapons_hot := true
var shields_up := true
var engine_mode := 0
var _lock := -1
var _look_yaw := 0.0
var _look_pitch := 0.0
var _dead := false
var _dead_t := 0.0


func setup(p_index: int, p_origin: PlanetParams, p_dest: PlanetParams, handoff: Dictionary = {}) -> void:
	index = p_index
	origin = p_origin
	dest = p_dest
	_rng.seed = 9001 + p_index * 31
	_bolt_mesh = CombatFX.bolt_mesh()
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(0.7, 0.95, 1.0)
	_bolt_mat.emission_enabled = true
	_bolt_mat.emission = Color(0.5, 0.9, 1.0)
	_bolt_mat.emission_energy_multiplier = 8.0
	_build_sky()
	_build_reticle()
	_build_world()
	_build_ship()
	_build_camera()
	# he arrives here mid-flight, not at the start of a scene: keep his speed,
	# his heading and his nose so nothing about the crossing reads as a cut
	if not handoff.is_empty():
		_yaw = float(handoff.get("yaw", 0.0))
		_pitch = float(handoff.get("pitch", 0.0))
		var v: Vector3 = handoff.get("velocity", Vector3.ZERO)
		velocity = v.limit_length(MAX_SPEED)
		_throttle = clampf(v.length() / MAX_SPEED, 0.35, 1.0)


func _build_sky() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/space.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.26, 0.4)
	env.ambient_light_energy = 0.5
	env.glow_enabled = true
	env.glow_bloom = 0.2
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26, 38, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = false
	add_child(sun)


func _globe(p: PlanetParams, radius: float, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 64
	sphere.rings = 32
	mi.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = SpaceKit.globe(p)
	mat.roughness = 0.9
	mat.metallic = 0.0
	mi.material_override = mat
	mi.position = at
	mi.rotation_degrees = Vector3(12, 20, 0)
	add_child(mi)
	return mi


func _build_reticle() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_reticle = TargetReticle.new()
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reticle.size = Vector2.ZERO
	_reticle.visible = false
	layer.add_child(_reticle)


func _build_world() -> void:
	# the world just left, filling the lower sky
	_planet_below = _globe(origin, 1400.0, Vector3(0, -2100.0, 0))
	# the destination, ahead and to one side
	# far enough that crossing is a trip, not a hop: about two minutes at cruise
	target_pos = Vector3(1800.0, 900.0, -28000.0)
	_dest_radius = 6200.0
	_dest_globe = _globe(dest, _dest_radius, target_pos)
	# a couple of distant neighbours for depth
	var names := [7100, 7237, 7374]
	for k in names.size():
		var p := PlanetParams.create(int(names[k]))
		var far := Vector3(-2600.0 + k * 2400.0, 700.0 - k * 500.0, -7200.0 - k * 1400.0)
		_globe(p, 190.0, far)
	# a marker so the destination is findable
	var marker := Label3D.new()
	marker.text = dest.planet_name.to_upper()
	marker.font_size = 96
	# a constant size on screen: the name reads at any range instead of
	# shrinking to a smudge over the ship as he closes on the planet
	marker.fixed_size = true
	marker.pixel_size = 0.00062
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.modulate = Color(0.6, 0.95, 1.0)
	marker.outline_modulate = Color(0.02, 0.05, 0.08, 0.85)
	marker.outline_size = 22
	# high on the disc, clear of the ship he is looking past
	marker.position = target_pos + Vector3(0, 3200.0, 0)
	add_child(marker)


func _build_ship() -> void:
	ship = Node3D.new()
	ship.name = "Explorer"
	add_child(ship)
	_engine_glow = Ship.build_model(ship)
	ship.position = Vector3(0, 0, 0)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.2
	camera.far = 60000.0
	camera.current = true
	add_child(camera)
	_cam_ready = false


func _unhandled_input(event: InputEvent) -> void:
	if _dead:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Controls.down("ship_freelook"):
			_look_yaw = clampf(_look_yaw - event.relative.x * 0.0026, -1.6, 1.6)
			_look_pitch = clampf(_look_pitch - event.relative.y * 0.0022, -0.9, 0.9)
		else:
			_yaw -= event.relative.x * TURN
			_pitch = clampf(_pitch - event.relative.y * TURN * 0.9, -1.25, 1.25)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Z:
				dampers_on = not dampers_on
			KEY_X:
				shields_up = not shields_up
			KEY_V:
				weapons_hot = not weapons_hot
			KEY_T:
				engine_mode = 1 - engine_mode
			KEY_TAB:
				if pirates.size() > 0:
					_lock = (_lock + 1) % pirates.size()


func _process(delta: float) -> void:
	_t += delta
	if _descending and not _dead:
		var to_planet: Vector3 = (target_pos - ship.global_position).normalized()
		velocity = velocity.move_toward(to_planet * MAX_SPEED * 1.6, ACCEL * 2.2 * delta)
		ship.position += velocity * delta
		ship.look_at(ship.global_position + to_planet, Vector3.UP)
		if surface_distance() < 420.0:
			_descending = false
			land_requested.emit(index)
			return
	_update_target_reticle()
	if _dead:
		_dead_t -= delta
		ship.rotate_object_local(Vector3(1, 0.4, 0.2), delta * 0.6)
		ship.position += velocity * delta
		velocity = velocity.lerp(Vector3.ZERO, delta * 0.2)
		_update_camera(delta)
		if _dead_t <= 0.0:
			player_lost.emit()
		return
	_fly(delta)
	_update_camera(delta)
	_fire(delta)
	_step_bolts(delta)
	_spawn_pirates(delta)
	_vitals(delta)
	status.emit(shield, shield_max, hull, hull_max, ship.global_position.distance_to(target_pos), pirates.size())


## A bracket on the nearest raider with its range, so a fight in the dark is
## readable: which ship is the threat and how far it is.
func _update_target_reticle() -> void:
	if _reticle == null or camera == null:
		return
	var best: PirateShip = null
	var best_d := 1e9
	for p in pirates:
		if not is_instance_valid(p) or p.wrecked:
			continue
		var d: float = p.global_position.distance_to(ship.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null or best_d > 900.0 or camera.is_position_behind(best.global_position):
		_reticle.visible = false
		return
	var sp: Vector2 = camera.unproject_position(best.global_position)
	if sp.x < -80 or sp.x > 1360 or sp.y < -80 or sp.y > 800:
		_reticle.visible = false
		return
	_reticle.visible = true
	_reticle.position = sp
	var size: float = clampf(3200.0 / maxf(best_d, 1.0), 34.0, 96.0)
	_reticle.set_meta("box", size)
	_reticle.set_meta("range", int(best_d))
	_reticle.queue_redraw()


func _fly(delta: float) -> void:
	var want := 0.0
	if Controls.down("ship_throttle_up"):
		want = 1.0
	elif Controls.down("ship_throttle_down"):
		want = -0.4
	_throttle = move_toward(_throttle, want, delta * 1.8)
	var boost_on := Controls.down("ship_boost")
	var top := MAX_SPEED * (BOOST if boost_on else 1.0) * (0.86 if engine_mode == 1 else 1.0)
	var b := Basis.from_euler(Vector3(-_pitch, _yaw, _roll))
	var fwd := -b.z
	var lift := 0.0
	if Controls.down("ship_climb"):
		lift += 1.0
	if Controls.down("ship_descend"):
		lift -= 1.0
	# Q/E strafe, A/D rolls the hull
	var side := 0.0
	if Controls.down("ship_rudder_left"):
		side += 1.0
	if Controls.down("ship_rudder_right"):
		side -= 1.0
	var roll_in := 0.0
	if Controls.down("ship_roll_left"):
		roll_in += 1.0
	if Controls.down("ship_roll_right"):
		roll_in -= 1.0
	var accel := ACCEL * (1.15 if engine_mode == 1 else 1.0)
	var target_v := fwd * _throttle * top + b.x * side * 40.0 + Vector3.UP * lift * 40.0
	if dampers_on:
		velocity = velocity.move_toward(target_v, accel * delta)
	else:
		# dampers off: he keeps his momentum and has to counter it himself
		velocity += (fwd * _throttle + b.x * side * 0.55 + Vector3.UP * lift * 0.55) * accel * delta
		velocity = velocity.limit_length(top * 1.5)
	ship.position += velocity * delta
	var yaw_delta := 0.0
	_roll = lerpf(_roll, clampf(roll_in * 0.55 - side * 0.12, -0.7, 0.7), delta * 3.0)
	ship.rotation = Vector3(-_pitch, _yaw, _roll)
	for g in _engine_glow:
		g.emission_energy_multiplier = 1.4 + 2.2 * absf(_throttle)


func _update_camera(delta: float) -> void:
	_cam_yaw = lerp_angle(_cam_yaw, _yaw, clampf(delta * 2.2, 0.0, 1.0))
	_cam_pitch = lerpf(_cam_pitch, _pitch, clampf(delta * 2.2, 0.0, 1.0))
	if not Controls.down("ship_freelook"):
		_look_yaw = lerpf(_look_yaw, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		_look_pitch = lerpf(_look_pitch, 0.0, clampf(delta * 3.0, 0.0, 1.0))
	var b := Basis.from_euler(Vector3(-_cam_pitch + _look_pitch, _cam_yaw + _look_yaw, 0.0))
	var desired := ship.global_position + b * Vector3(0, 4.6, 17.0)
	if not _cam_ready:
		camera.global_position = desired
		_cam_ready = true
	else:
		camera.global_position = camera.global_position.lerp(desired, clampf(delta * 4.0, 0.0, 1.0))
	var ahead := ship.global_position - b.z * 30.0
	var up := Vector3.UP.rotated(-b.z, _roll * 0.5)
	if camera.global_position.distance_to(ahead) > 0.4:
		camera.look_at(ahead, up)


func _fire(delta: float) -> void:
	_fire_t = maxf(0.0, _fire_t - delta)
	if not weapons_hot:
		return
	if _fire_t > 0.0 or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_fire_t = FIRE_CD
	for side in [-1.0, 1.0]:
		var from: Vector3 = ship.global_transform * Vector3(1.5 * side, -0.2, -5.5)
		var dir: Vector3 = -ship.global_transform.basis.z
		var b := MeshInstance3D.new()
		b.mesh = _bolt_mesh
		b.material_override = _bolt_mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.top_level = true
		add_child(b)
		b.look_at_from_position(from, from + dir, Vector3.UP)
		var l := OmniLight3D.new()
		l.light_color = Color(0.45, 0.85, 1.0)
		l.light_energy = 2.0
		l.omni_range = 10.0
		b.add_child(l)
		_bolts.append({"node": b, "dir": dir, "life": 3.0, "prev": from})


func _step_bolts(delta: float) -> void:
	var i := _bolts.size() - 1
	while i >= 0:
		var b: Dictionary = _bolts[i]
		b["life"] -= delta
		var node: MeshInstance3D = b["node"]
		if b["life"] <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_bolts.remove_at(i)
			i -= 1
			continue
		var prev: Vector3 = b["prev"]
		var next: Vector3 = prev + b["dir"] * BOLT_SPEED * delta
		var struck: PirateShip = null
		for p in pirates:
			if is_instance_valid(p) and not p.wrecked and next.distance_to(p.global_position) < 11.0:
				struck = p
				break
		if struck != null:
			struck.take_damage(BOLT_DAMAGE, next)
			node.queue_free()
			_bolts.remove_at(i)
			i -= 1
			continue
		node.global_position = next
		b["prev"] = next
		i -= 1


func _spawn_pirates(delta: float) -> void:
	if _spawn_t > 0.0:
		_spawn_t -= delta
		return
	if raiders_alive() >= 2:
		return
	_spawn_t = 24.0
	var count := 2 if raiders_alive() == 0 else 1
	for k in count:
		var p := PirateShip.new()
		p.name = "Raider"
		add_child(p)
		# they come at him along the route he is flying, not from a ring around
		# a fixed point, so a trip is a run of passes rather than an arena
		var fwd := -ship.global_transform.basis.z
		var side := fwd.cross(Vector3.UP).normalized()
		var at := ship.global_position + fwd * _rng.randf_range(900.0, 1500.0) \
			+ side * _rng.randf_range(-260.0, 260.0) + Vector3.UP * _rng.randf_range(-90.0, 160.0)
		p.position = at
		p.setup(ship, int(_rng.randi()))
		p.hit_player.connect(_on_pirate_hit)
		p.destroyed.connect(_on_pirate_destroyed)
		pirates.append(p)


func _on_pirate_hit(amount: float) -> void:
	if _dead:
		return
	_shield_delay = 3.5
	var absorbed := minf(shield, amount)
	shield -= absorbed
	hull -= amount - absorbed
	if hull <= 0.0:
		_die()


func _on_pirate_destroyed(_at: Vector3, _by: bool) -> void:
	# a raider that comes apart leaves a drifting wreck behind in the list
	var alive := 0
	for p in pirates:
		if is_instance_valid(p) and not p.wrecked:
			alive += 1
	if alive == 0:
		_spawn_t = minf(_spawn_t, 18.0)


func _vitals(delta: float) -> void:
	if _shield_delay > 0.0:
		_shield_delay -= delta
	elif shield < shield_max:
		shield = minf(shield_max, shield + 6.0 * delta)


func _die() -> void:
	if _dead:
		return
	_dead = true
	_dead_t = 3.2
	shield = 0.0
	hull = 0.0
	CombatFX.flash(self, ship.global_position, 5.0, Color(1.0, 0.6, 0.25), 0.6)
	for g in _engine_glow:
		g.emission_energy_multiplier = 0.0


## Frame-grabber helper: put raiders ahead of the ship right now.
func debug_spawn(count: int, dist: float) -> void:
	for k in count:
		var p := PirateShip.new()
		p.name = "Raider"
		add_child(p)
		var side := -1.0 if k % 2 == 0 else 1.0
		p.position = ship.global_position + Vector3(side * (70.0 + k * 30.0), 6.0 + k * 10.0, -dist - k * 40.0)
		p.setup(ship, 4000 + k * 17)
		p.hit_player.connect(_on_pirate_hit)
		p.destroyed.connect(_on_pirate_destroyed)
		pirates.append(p)


## Height above the destination's surface, not distance to its centre.
func surface_distance() -> float:
	return ship.global_position.distance_to(target_pos) - _dest_radius


func landing_ready() -> bool:
	return surface_distance() < LAND_RANGE and not _dead


## Press F in range: the ship dives and the planet grows until the world takes
## over underneath. No cut, no menu, no rebuild he can see.
func begin_descent() -> bool:
	if _descending or not landing_ready():
		return false
	_descending = true
	for p in pirates:
		if is_instance_valid(p) and not p.wrecked:
			p.break_off()
	return true


func descent_handoff() -> Dictionary:
	return {"velocity": velocity, "yaw": _yaw, "pitch": _pitch}


func raiders_alive() -> int:
	var n := 0
	for p in pirates:
		if is_instance_valid(p) and not p.wrecked:
			n += 1
	return n


func _exit_tree() -> void:
	for b in _bolts:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	_bolts.clear()
