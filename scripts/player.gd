class_name Player
extends CharacterBody3D
## Astronaut controller: locomotion, jetpack, camera rig, procedural animation,
## health, fuel and hazard exposure.

signal health_changed(hp: float, max_hp: float)
signal shield_changed(v: float, max_v: float)
signal oxygen_changed(v: float, max_v: float)
signal damaged(amount: float, from_pos: Vector3)
signal died()
signal respawned(penalty: String)
signal fuel_changed(f: float, max_f: float)
signal toast(text: String)
signal stepped(loud: bool)

const WALK_SPEED := 4.4
const RUN_SPEED := 8.6
const ACCEL := 11.0
const AIR_ACCEL := 3.5
const JUMP_VELOCITY := 6.2
const JET_ACCEL := 26.0
const JET_MAX_RISE := 7.5
const JET_BURN := 26.0
const JET_REFILL := 22.0
const MAX_HEALTH := 100.0
const MAX_FUEL := 100.0
const MAX_SHIELD := 100.0
const SHIELD_REGEN := 7.0
const CAM_DISTANCE := 3.35

var world: World
var inventory: Node
var health := MAX_HEALTH
var shield := 100.0
var oxygen := 100.0
var air_supplied := false
var max_shield := MAX_SHIELD
var shield_regen := SHIELD_REGEN
var jet_power := 1.0
var max_oxygen := 100.0
var _shield_delay := 0.0
var invulnerable := 0.0
var _shake := 0.0
var _dead := false
var _death_t := 0.0
var blaster: ArcBlaster
var fuel := MAX_FUEL
var max_fuel := MAX_FUEL
var yaw := 0.0
var pitch := 0.14
var look_enabled := true
var in_ship := false
var armed := true
var spawn_point := Vector3.ZERO
var move_speed := 0.0
var jet_active := false
var has_jetted := false
var top_speed := 0.0
var on_ground := true

var camera: Camera3D
var pivot: Node3D
var _cam_ready := false
var visual: Node3D
var jet_particles: CPUParticles3D
var headlamp: SpotLight3D

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _torso: Node3D
var _phase := 0.0
var _jump_edge := false
var _space_was_down := false
var _last_step := 0
var _hurt_timer := 0.0
var _land_t := 0.0
var _jump_t := 0.0
var fov_punch := 0.0
var _coyote := 0.0
var _jump_buffer := 0.0
var _jet_since_press := false
var _land_amt := 0.0
var _lead := 0.0
var _yaw_last := 0.0
var _kick := 0.0
var _hazard_accum := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 8
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	_build_camera()
	_build_astronaut()
	health_changed.emit(health, MAX_HEALTH)
	fuel_changed.emit(fuel, MAX_FUEL)
	shield_changed.emit(shield, max_shield)
	oxygen_changed.emit(oxygen, max_oxygen)


func _build_camera() -> void:
	pivot = Node3D.new()
	pivot.name = "CameraPivot"
	pivot.position = Vector3(0, 1.55, 0)
	add_child(pivot)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 74.0
	camera.near = 0.08
	camera.far = 1400.0
	camera.current = true
	add_child(camera)
	_update_camera(1.0)


func _mat(c: Color, rough: float = 0.55, metal: float = 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _prim(mesh: Mesh, mat: Material, pos: Vector3, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	return mi


func _build_astronaut() -> void:
	visual = Node3D.new()
	visual.name = "Astronaut"
	add_child(visual)
	_torso = Node3D.new()
	_torso.name = "Torso"
	visual.add_child(_torso)
	AstronautModel.build(_torso, _arms, _legs)

	headlamp = SpotLight3D.new()
	headlamp.light_color = Color(1.0, 0.95, 0.85)
	headlamp.light_energy = 3.4
	headlamp.visible = false
	headlamp.spot_range = 34.0
	headlamp.spot_angle = 30.0
	headlamp.position = Vector3(0, 1.88, -0.2)
	headlamp.shadow_enabled = false
	_torso.add_child(headlamp)

	jet_particles = CPUParticles3D.new()
	jet_particles.emitting = false
	jet_particles.amount = 90
	jet_particles.lifetime = 0.55
	jet_particles.local_coords = false
	jet_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	jet_particles.emission_box_extents = Vector3(0.18, 0.04, 0.05)
	jet_particles.direction = Vector3(0, -1, 0)
	jet_particles.spread = 14.0
	jet_particles.gravity = Vector3(0, -2.0, 0)
	jet_particles.initial_velocity_min = 5.0
	jet_particles.initial_velocity_max = 9.0
	jet_particles.scale_amount_min = 0.07
	jet_particles.scale_amount_max = 0.18
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.vertex_color_use_as_albedo = true
	pm.albedo_color = Color(1.0, 0.7, 0.32, 0.9)
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	jet_particles.material_override = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	jet_particles.mesh = q
	jet_particles.position = Vector3(0, 1.02, 0.44)
	_torso.add_child(jet_particles)


func weapon_mount() -> Node3D:
	# the chest carries the rifle in the suit's hands
	return _torso if _torso != null else self


func set_spawn(p: Vector3) -> void:
	spawn_point = p
	global_position = p


func _input(event: InputEvent) -> void:
	if not look_enabled:
		return
	if event is InputEventMouseMotion and not Touch.active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0026
		pitch += event.relative.y * 0.0022
		pitch = clamp(pitch, -0.55, 1.15)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# a phone never captures the pointer: it would fight the page
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Touch.active:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Point the view at a world direction, without the turn-rate spike that
## setting yaw alone would give the camera and the weapon lead.
func face(dir: Vector3) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.001:
		return
	flat = flat.normalized()
	yaw = atan2(flat.x, flat.z)
	_yaw_last = yaw
	pitch = -0.06


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if in_ship:
		velocity = Vector3.ZERO
		return
	if _dead:
		_death_t -= delta
		if _death_t <= 0.0:
			respawn()
		return
	var g := world.planet.gravity if world != null and world.planet != null else 16.0
	if not is_on_floor():
		velocity.y -= g * delta
	else:
		on_ground = true

	# --- look from the thumb: one source, consumed here
	if Touch.active:
		var drag := Touch.take_look()
		if drag != Vector2.ZERO:
			yaw -= drag.x * 0.0038
			pitch += drag.y * 0.0032
			pitch = clamp(pitch, -0.55, 1.15)

	# --- look with arrow keys as an alternative to the mouse
	if Input.is_key_pressed(KEY_LEFT):
		yaw += delta * 2.0
	if Input.is_key_pressed(KEY_RIGHT):
		yaw -= delta * 2.0
	if Input.is_key_pressed(KEY_UP):
		pitch -= delta * 1.3
	if Input.is_key_pressed(KEY_DOWN):
		pitch += delta * 1.3
	pitch = clamp(pitch, -0.55, 1.15)
	_update_camera(delta)

	# --- movement
	var wish := Vector3.ZERO
	var fwd := -camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := camera.global_transform.basis.x
	right.y = 0.0
	right = right.normalized()
	if Touch.down(KEY_W):
		wish += fwd
	if Touch.down(KEY_S):
		wish -= fwd
	if Touch.down(KEY_D):
		wish += right
	if Touch.down(KEY_A):
		wish -= right
	if wish.length() > 0.01:
		wish = wish.normalized()

	var running := Touch.down(KEY_SHIFT)
	var target_speed := RUN_SPEED if running else WALK_SPEED
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	# he carries weight: starting takes a beat, and stopping slides instead of
	# clipping to a halt
	if wish.length() < 0.01 and is_on_floor():
		accel *= 0.42
	var horiz := Vector3(velocity.x, 0, velocity.z)
	var want := wish * target_speed
	horiz = horiz.move_toward(want, accel * target_speed * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z
	move_speed = horiz.length()
	top_speed = maxf(top_speed, move_speed)

	# --- jump / jetpack
	var space_down := Touch.down(KEY_SPACE)
	var jump_pressed := space_down and not _space_was_down
	_space_was_down = space_down
	# forgiving jump: a press just before landing still fires, and stepping off
	# a ledge still allows a jump for a moment afterwards
	if jump_pressed:
		_jump_buffer = 0.13
		_jet_since_press = false
	_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if is_on_floor():
		_coyote = 0.11
	else:
		_coyote = maxf(0.0, _coyote - delta)
	if buffered_jump_ready():
		_jump_buffer = 0.0
		_coyote = 0.0
		velocity.y = JUMP_VELOCITY
		on_ground = false
		# push off: the suit extends out of the crouch, and the view lifts with it
		_jump_t = 0.26
		kick(0.32)
	jet_active = false
	if space_down and not is_on_floor() and fuel > 0.0 and not jump_pressed:
		velocity.y = min(velocity.y + JET_ACCEL * jet_power * delta, JET_MAX_RISE * jet_power)
		fuel = max(0.0, fuel - JET_BURN * delta)
		jet_active = true
		has_jetted = true
		_jet_since_press = true
		fuel_changed.emit(fuel, max_fuel)
	elif is_on_floor() and fuel < max_fuel:
		fuel = min(max_fuel, fuel + JET_REFILL * delta)
		fuel_changed.emit(fuel, max_fuel)
	if jet_particles:
		jet_particles.emitting = jet_active

	var fall_speed := velocity.y
	move_and_slide()
	var landed := is_on_floor() and not on_ground
	on_ground = is_on_floor()
	if landed:
		_land_amt = clampf(absf(fall_speed) / 13.0, 0.0, 1.0)
		_land_t = 0.18 + _land_amt * 0.22
	if global_position.y < world.planet.sea_level - 30.0:
		respawn()

	_animate(delta, running)
	_apply_hazard(delta)
	_vitals(delta)


## A press still waiting in the buffer fires as a jump when the feet touch
## down - unless he was on the jets in between. Holding the thrusters to set
## down softly must not bounce him straight back into the air on touchdown.
func buffered_jump_ready() -> bool:
	return _jump_buffer > 0.0 and _coyote > 0.0 and not _jet_since_press


## Short camera punch when the rifle fires; it settles by itself.
func kick(amount: float) -> void:
	_kick = minf(_kick + amount, 1.0)


func _update_camera(delta: float) -> void:
	if camera == null or pivot == null:
		return
	_land_t = maxf(0.0, _land_t - delta)
	_jump_t = maxf(0.0, _jump_t - delta)
	_kick = lerpf(_kick, 0.0, clampf(delta * 7.0, 0.0, 1.0))
	var yaw_delta := wrapf(yaw - _yaw_last, -PI, PI)
	_yaw_last = yaw
	var turn_rate := yaw_delta / maxf(delta, 0.0001)
	_lead = lerpf(_lead, clampf(turn_rate * 0.022, -0.4, 0.4), clampf(delta * 5.0, 0.0, 1.0))
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var origin := pivot.global_position
	var dist := CAM_DISTANCE
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * CAM_DISTANCE, 1 | 8)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			dist = max(1.1, origin.distance_to(hit["position"]) - 0.45)
	var side := Vector3(cos(yaw), 0.0, -sin(yaw)) * (1.4 - _lead * 0.9)
	# crouch on impact: the view drops and comes back up
	var dip := 0.0
	if _land_t > 0.0:
		dip = sin(clampf(1.0 - _land_t / 0.4, 0.0, 1.0) * PI) * _land_amt * 0.22
	# walking bob and the lift off a jump, so weight reads in the view as well
	# as in the legs
	var bob_v := 0.0
	if on_ground and move_speed > 0.3:
		bob_v = absf(sin(_phase)) * 0.042 * clampf(move_speed / RUN_SPEED, 0.0, 1.0)
	if _jump_t > 0.0:
		bob_v += sin(clampf(1.0 - _jump_t / 0.26, 0.0, 1.0) * PI) * 0.05
	var desired := origin + dir * dist + side - Vector3(0, dip + bob_v + _kick * 0.05, 0)
	if _cam_ready:
		camera.global_position = camera.global_position.lerp(desired, clamp(delta * 16.0, 0.0, 1.0))
	else:
		camera.global_position = desired
		_cam_ready = true
	var look_target := origin + Vector3(0, 0.45 - dip * 0.7, 0) + side * 0.35 + Vector3(0, _kick * 0.05, 0)
	if _shake > 0.01:
		look_target += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.09
	if camera.global_position.distance_to(look_target) > 0.05:
		camera.look_at(look_target, Vector3.UP)
	# a short widening on each shot: the punch of the rifle in the view
	camera.fov = lerpf(camera.fov, 74.0 + fov_punch, clampf(delta * 20.0, 0.0, 1.0))


func _animate(delta: float, running: bool) -> void:
	if _torso == null:
		return
	var stride := 0.0
	if on_ground and move_speed > 0.3:
		stride = clamp(move_speed / RUN_SPEED, 0.0, 1.0)
		_phase += delta * (5.0 + stride * 9.0)
	elif jet_active:
		_phase += delta * 2.0
	var swing := sin(_phase) * (0.25 + stride * 0.85)
	if _legs.size() == 2:
		_legs[0].rotation.x = swing
		_legs[1].rotation.x = -swing
	if _arms.size() == 2:
		_arms[0].rotation.x = -swing * 0.8
		_arms[1].rotation.x = swing * 0.8
		_arms[0].rotation.z = -0.08
		_arms[1].rotation.z = 0.08
	if not on_ground:
		# tuck the legs in flight
		if _legs.size() == 2:
			_legs[0].rotation.x = lerp(_legs[0].rotation.x, -0.25, delta * 6.0)
			_legs[1].rotation.x = lerp(_legs[1].rotation.x, 0.2, delta * 6.0)
		if _arms.size() == 2:
			_arms[0].rotation.x = lerp(_arms[0].rotation.x, -0.5, delta * 6.0)
			_arms[1].rotation.x = lerp(_arms[1].rotation.x, -0.5, delta * 6.0)
	var _land_bend := 0.0
	if _land_t > 0.0 and _legs.size() == 2:
		var bend := sin(clampf(1.0 - _land_t / 0.4, 0.0, 1.0) * PI) * _land_amt
		_land_bend = bend
		_legs[0].rotation.x = -0.55 * bend
		_legs[1].rotation.x = -0.55 * bend
	var bob: float = abs(sin(_phase * 2.0)) * 0.03 * stride
	_torso.position.y = bob - 0.12 * _land_bend
	# push off: a short stretch as he leaves the ground
	if _jump_t > 0.0:
		var up := sin(clampf(1.0 - _jump_t / 0.26, 0.0, 1.0) * PI)
		_torso.position.y += up * 0.09
		if _legs.size() == 2:
			_legs[0].rotation.x = -0.3 * up
			_legs[1].rotation.x = -0.15 * up
	# The suit turns with the camera, so the rifle in his hands points where
	# the crosshair is instead of swinging with his legs.
	visual.rotation.y = lerp_angle(visual.rotation.y, yaw, delta * 10.0)
	# carry pose: right hand on the grip, left hand under the fore-end
	if armed and _arms.size() == 2:
		_arms[1].rotation = Vector3(0.72, 0.0, -0.22)
		_arms[0].rotation = Vector3(0.62, 0.0, 0.34)
	# a footstep on every half stride
	var step_index := int(floor(_phase / PI))
	if on_ground and move_speed > 0.5 and step_index != _last_step:
		_last_step = step_index
		stepped.emit(move_speed > RUN_SPEED * 0.7)


func _vitals(delta: float) -> void:
	if _shield_delay > 0.0:
		_shield_delay -= delta
	elif shield < max_shield:
		shield = minf(max_shield, shield + shield_regen * delta)
		shield_changed.emit(shield, max_shield)
	if not in_ship:
		# a breathable sky refills the suit; only a thin or toxic one drains it,
		# which is what the planet card has always claimed
		if air_supplied:
			if oxygen < max_oxygen:
				oxygen = minf(max_oxygen, oxygen + 26.0 * delta)
				oxygen_changed.emit(oxygen, max_oxygen)
		else:
			oxygen = maxf(0.0, oxygen - 0.22 * delta)
			oxygen_changed.emit(oxygen, max_oxygen)
			if oxygen <= 0.0:
				damage(2.0 * delta, false)
	invulnerable = maxf(0.0, invulnerable - delta)
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 3.0)


func refill_oxygen(amount: float) -> void:
	oxygen = minf(max_oxygen, oxygen + amount)
	oxygen_changed.emit(oxygen, max_oxygen)


func _apply_hazard(delta: float) -> void:
	if world == null or world.planet == null:
		return
	var dmg := world.planet.hazard_damage
	if dmg <= 0.0:
		return
	_hazard_accum += delta * dmg
	if _hazard_accum >= 1.0:
		_hazard_accum -= 1.0
		damage(1.0, false)


## Shield absorbs the hit first; whatever is left comes off health.
func damage(amount: float, flash: bool = true, from_pos: Vector3 = Vector3.INF) -> void:
	if health <= 0.0 or invulnerable > 0.0 or _dead:
		return
	_shield_delay = 3.5
	var absorbed := minf(shield, amount)
	shield -= absorbed
	amount -= absorbed
	shield_changed.emit(shield, max_shield)
	health = max(0.0, health - amount)
	health_changed.emit(health, MAX_HEALTH)
	if flash:
		_hurt_timer = 0.35
		_shake = 1.0
	if from_pos != Vector3.INF:
		damaged.emit(absorbed + amount, from_pos)
	if health <= 0.0:
		_die()


func _die() -> void:
	_dead = true
	_death_t = 1.4
	velocity = Vector3.ZERO
	damaged.emit(0.0, global_position)
	died.emit()
	if blaster:
		blaster.clear_bolts()
func heal(amount: float) -> void:
	health = min(MAX_HEALTH, health + amount)
	health_changed.emit(health, MAX_HEALTH)


func add_fuel(amount: float) -> void:
	fuel = min(MAX_FUEL, fuel + amount)
	fuel_changed.emit(fuel, MAX_FUEL)


## Respawn beside the ship after a death. Costs half the carried ammo and
## damages the shield: the suit reboots on backup cells.
func respawn() -> void:
	_dead = false
	global_position = spawn_point + Vector3(1.2, 0.2, 0.8)
	velocity = Vector3.ZERO
	health = MAX_HEALTH
	shield = max_shield * 0.35
	oxygen = max_oxygen
	fuel = MAX_FUEL
	invulnerable = 2.5
	health_changed.emit(health, MAX_HEALTH)
	shield_changed.emit(shield, max_shield)
	oxygen_changed.emit(oxygen, max_oxygen)
	fuel_changed.emit(fuel, MAX_FUEL)
	if blaster:
		blaster.refill()
	respawned.emit("Respawned at the ship  -  shield at 35%")


func aim_origin() -> Vector3:
	return camera.global_position


func aim_direction() -> Vector3:
	return -camera.global_transform.basis.z


func state_name() -> String:
	if jet_active:
		return "JETPACK"
	if not on_ground:
		return "AIRBORNE"
	if move_speed > WALK_SPEED + 0.6:
		return "RUNNING"
	if move_speed > 0.4:
		return "WALKING"
	return "IDLE"
