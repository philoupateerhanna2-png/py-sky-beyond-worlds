class_name Ship
extends Node3D
## The explorer ship: lofted hull, canopy, swept wings, twin engines and
## landing gear, all modelled in code. The nose points along -Z.

signal landed(at: Vector3)
signal took_off
## The HUD steps out of the way while a ship beat plays, and comes back after.
signal cine_begin
signal cine_end

const FLY_ACCEL := 22.0
const FLY_MAX := 62.0
const FLY_BOOST := 105.0
const FLY_GRAVITY := 6.5
const LAND_TIME := 1.05

var world: World
var flying := false
var velocity := Vector3.ZERO
var _pilot: Player
var _audio: AudioSynth
var _cam: Camera3D
var _flight_yaw := 0.0
var _flight_pitch := 0.0
var _flight_roll := 0.0
var _throttle := 0.0
var _prev_yaw := 0.0
var _cam_yaw := 0.0
var _cam_pitch := 0.0
var _cam_ready := false
var _engine_on := false
var _t := 0.0
var _landing := false
var _land_t := 0.0
var _land_from := Vector3.ZERO
var _land_goal := Vector3.ZERO
var _land_rot_from := Vector3.ZERO
var _land_rot_to := Vector3.ZERO
var _settle := 0.0
var _settle_base := 0.0
var _spool := 0.0
var _glow: Array[StandardMaterial3D] = []
var _lamp: OmniLight3D
var landed_height := 0.0
# takeoff cinematic: the hull spools on the ground, rises past a low camera,
# then hands the view back to the chase camera
var gear_down := true

## What the seat hands the instruments: how far the throttle is open.
func throttle_level() -> float:
	return clampf(_throttle, 0.0, 1.0)
var lights_on := false
var shields_up := true
var weapons_hot := false
var engine_mode := 0          # 0 idle/cruise, 1 climb/combat
var _look_yaw := 0.0
var _look_pitch := 0.0
var _look_t := 0.0
var mode_name := "ground"     # ground | atmosphere | space
var _cine := ""
var _cine_t := 0.0
var _ground_y := 0.0
## Frame grabber hook: pin the takeoff beat so a shot is repeatable.
var cine_freeze := -1.0


func setup(p_world: World, pos: Vector3) -> void:
	world = p_world
	global_position = pos
	_build()


## Arrive already flying: the descent from orbit hands the ship over in the air
## with its speed and heading intact, so nothing about it reads as a cut.
func enter_airborne(pilot: Player, audio: AudioSynth, at: Vector3, vel: Vector3, yaw: float, pitch: float) -> void:
	if flying:
		return
	_pilot = pilot
	_audio = audio
	flying = true
	_landing = false
	_settle = 0.0
	_spool = 1.0
	_cine = ""
	global_position = at
	velocity = vel
	_flight_yaw = yaw
	_prev_yaw = yaw
	_flight_pitch = pitch
	_flight_roll = 0.0
	_throttle = clampf(vel.length() / FLY_MAX, 0.3, 1.0)
	pilot.in_ship = true
	pilot.velocity = Vector3.ZERO
	if pilot.visual:
		pilot.visual.visible = false
	if pilot.blaster:
		pilot.blaster.clear_bolts()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "FlightCamera"
		_cam.fov = 76.0
		_cam.near = 0.1
		_cam.far = 1600.0
		_cam.top_level = true
		add_child(_cam)
	_cam_ready = false
	_cam_yaw = yaw
	_cam_pitch = pitch
	_cam.current = true
	if audio:
		audio.set_engine(true)


func _build() -> void:
	var body_col := StaticBody3D.new()
	body_col.collision_layer = 8
	body_col.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 3.0, 11.0)
	cs.shape = box
	cs.position = Vector3(0, 2.0, 0.3)
	body_col.add_child(cs)
	add_child(body_col)
	_glow = build_model(self)

	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.45, 0.8, 1.0)
	_lamp.light_energy = 1.6
	_lamp.omni_range = 9.0
	_lamp.position = Vector3(0, 1.9, 6.4)
	_lamp.shadow_enabled = false
	add_child(_lamp)


static func build_model(root: Node3D) -> Array[StandardMaterial3D]:
	var hull := MeshKit.textured("hull", 0.35)
	hull.resource_name = "hull"
	var hull2 := MeshKit.textured("hull2", 0.35)
	hull2.resource_name = "hull2"
	var dark := MeshKit.textured("dark", 0.35)
	dark.resource_name = "dark"
	var red := MeshKit.textured("red", 0.35)
	red.resource_name = "red"
	var glass := MeshKit.material(Color(0.03, 0.09, 0.14), 0.03, 1.0)
	var glows: Array[StandardMaterial3D] = []

	# main hull, nose to tail
	MeshKit.add(root, MeshKit.loft([
		[-5.05, 0.30, 0.17, 1.80], [-4.62, 0.62, 0.34, 1.84], [-3.9, 0.88, 0.50, 1.90],
		[-2.8, 1.08, 0.66, 2.02], [-0.9, 1.34, 0.82, 2.12], [1.2, 1.42, 0.86, 2.16],
		[3.0, 1.25, 0.78, 2.14], [3.9, 0.95, 0.6, 2.1], [4.0, 0.02, 0.02, 2.1]]), hull, Vector3.ZERO)
	MeshKit.add(root, MeshKit.loft([
		[-4.6, 0.02, 0.02, 1.55], [-3.6, 0.6, 0.2, 1.48], [-0.5, 1.05, 0.3, 1.45],
		[2.8, 1.0, 0.3, 1.5], [3.6, 0.02, 0.02, 1.6]], 20, 0.4), dark, Vector3.ZERO)
	# canopy
	MeshKit.add(root, MeshKit.rounded(Vector3(1.05, 0.72, 2.3), 0.85, 28, 18), glass, Vector3(0, 2.55, -2.65), Vector3(9, 0, 0))
	# canopy frame: a spine rib and two hoops, so the glass reads as a window
	MeshKit.add(root, MeshKit.rounded(Vector3(0.055, 0.06, 2.25), 0.4), dark, Vector3(0, 2.91, -2.65), Vector3(9, 0, 0))
	for cz in [-1.85, -2.65, -3.35]:
		MeshKit.add(root, MeshKit.rounded(Vector3(1.02, 0.05, 0.075), 0.4), dark, Vector3(0, 2.63, cz), Vector3(9, 0, 0))
	for z in [-3.15, -2.35]:
		MeshKit.add(root, MeshKit.torus(0.46, 0.53), hull2, Vector3(0, 2.52, z), Vector3(99, 0, 0), Vector3(1, 0.7, 0.7))
	# dorsal spine and accent stripes
	MeshKit.add(root, MeshKit.rounded(Vector3(1.0, 0.5, 4.0), 0.35), hull2, Vector3(0, 2.92, 1.0))
	MeshKit.add(root, MeshKit.rounded(Vector3(0.45, 0.06, 2.6), 0.2), red, Vector3(0, 3.19, 1.1))
	for side in [-1.0, 1.0]:
		MeshKit.add(root, MeshKit.rounded(Vector3(0.1, 0.26, 3.4), 0.2), red, Vector3(1.38 * side, 2.2, 0.2), Vector3(0, -3.0 * side, 0))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.12, 0.12, 1.6), 0.25), dark, Vector3(1.28 * side, 1.82, -1.3), Vector3(0, -8.0 * side, 0))
		for k in 3:
			MeshKit.add(root, MeshKit.rounded(Vector3(0.05, 0.16, 0.34), 0.2), MeshKit.glowing(Color(1.0, 0.72, 0.38), 1.6), Vector3(1.41 * side, 2.45, -0.6 + k * 0.6))

		# swept wing with red leading edge and a tip fin
		var wing := PackedVector2Array([Vector2(1.1 * side, -1.2), Vector2(4.6 * side, 1.9), Vector2(4.7 * side, 3.1), Vector2(1.1 * side, 3.0)])
		MeshKit.add(root, MeshKit.plate(wing, 0.16), hull, Vector3(0, 1.78, 0), Vector3(0, 0, -4.0 * side))
		var edge := PackedVector2Array([Vector2(1.3 * side, -1.0), Vector2(4.6 * side, 1.9), Vector2(4.6 * side, 2.35), Vector2(1.3 * side, -0.5)])
		MeshKit.add(root, MeshKit.plate(edge, 0.19), red, Vector3(0, 1.78, 0), Vector3(0, 0, -4.0 * side))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.18, 0.2, 2.1), 0.3), dark, Vector3(4.65 * side, 2.08, 2.3))
		MeshKit.add(root, MeshKit.cyl(0.05, 0.05, 1.5, 8), hull2, Vector3(4.65 * side, 2.08, 0.6), Vector3(90, 0, 0))

		# engine nacelle
		var nx: float = 1.52 * side
		MeshKit.add(root, MeshKit.loft([
			[0.2, 0.3, 0.3, 0.0], [0.5, 0.56, 0.56, 0.0], [2.2, 0.68, 0.68, 0.0],
			[4.2, 0.62, 0.62, 0.0], [4.9, 0.5, 0.5, 0.0]], 24, 0.85), hull, Vector3(nx, 2.2, 0))
		# the intake is a slot cut into the outboard face: a dark oval with a lip
		# and a glow inside it, flush with the hull, nothing sitting proud
		MeshKit.add(root, MeshKit.rounded(Vector3(0.06, 0.34, 1.30), 0.95, 26, 18), dark, Vector3(nx + 0.64 * side, 2.2, 0.95))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.03, 0.075, 1.12), 0.85, 20, 12), MeshKit.glowing(Color(0.16, 0.45, 0.95), 0.75), Vector3(nx + 0.665 * side, 2.2, 0.95))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.02, 0.20, 1.24), 0.9, 20, 12), dark, Vector3(nx + 0.675 * side, 2.2, 0.95))
		MeshKit.add(root, MeshKit.torus(0.6, 0.72), red, Vector3(nx, 2.2, 1.5), Vector3(90, 0, 0), Vector3(1, 0.8, 1))
		MeshKit.add(root, MeshKit.torus(0.42, 0.56), dark, Vector3(nx, 2.2, 4.95), Vector3(90, 0, 0), Vector3(1, 1.8, 1))
		var gm := MeshKit.glowing(Color(0.12, 0.55, 1.0), 2.2)
		MeshKit.add(root, MeshKit.cyl(0.43, 0.43, 0.06), gm, Vector3(nx, 2.2, 4.94), Vector3(90, 0, 0))
		var core := MeshKit.glowing(Color(0.65, 0.92, 1.0), 3.0)
		MeshKit.add(root, MeshKit.cyl(0.2, 0.2, 0.08), core, Vector3(nx, 2.2, 4.96), Vector3(90, 0, 0))
		glows.append(gm)

		# tail fin
		# two short, wide blades instead of one tall fin: a jet tail is what made
		# the ship read as an aircraft
		# two short, wide blades canted out, not one tall fin: a jet tail is what
		# made the ship read as an aircraft
		var blade_a := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.95, 0.10), Vector2(1.15, 1.85), Vector2(0.35, 1.95)])
		MeshKit.add(root, MeshKit.plate(blade_a, 0.07), red, Vector3(0.35 * side, 3.02, 2.10), Vector3(-90, 0, -14.0 * side))
		var blade_b := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.70, 0.08), Vector2(0.85, 1.45), Vector2(0.25, 1.50)])
		MeshKit.add(root, MeshKit.plate(blade_b, 0.055), hull2, Vector3(1.05 * side, 2.86, 2.15), Vector3(-90, 0, -30.0 * side))

		# rear landing gear
		MeshKit.add(root, MeshKit.cyl(0.09, 0.09, 1.55, 10), hull2, Vector3(1.55 * side, 0.85, 2.2), Vector3(0, 0, 14.0 * side))
		MeshKit.add(root, MeshKit.cyl(0.05, 0.05, 1.3, 8), dark, Vector3(1.3 * side, 1.0, 1.7), Vector3(35, 0, 10.0 * side))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.55, 0.16, 0.8), 0.35), dark, Vector3(1.75 * side, 0.1, 2.2))

	# nose gear and boarding ramp
	MeshKit.add(root, MeshKit.cyl(0.09, 0.09, 1.45, 10), hull2, Vector3(0, 0.8, -3.1))
	MeshKit.add(root, MeshKit.rounded(Vector3(0.45, 0.16, 0.7), 0.35), dark, Vector3(0, 0.1, -3.1))
	MeshKit.add(root, MeshKit.rounded(Vector3(0.9, 0.08, 1.9), 0.15), hull2, Vector3(-1.55, 0.7, -0.7), Vector3(0, 0, 46))
	for k in 5:
		MeshKit.add(root, MeshKit.rounded(Vector3(0.05, 0.02, 0.06), 0.3), MeshKit.glowing(Color(0.3, 0.85, 1.0), 2.0), Vector3(-1.86 + k * 0.14, 0.39 + k * 0.145, 0.22))
	return glows


## Climb in and start flying from wherever the ship is parked.
func board(pilot: Player, audio: AudioSynth) -> void:
	if flying or pilot == null:
		return
	_pilot = pilot
	_audio = audio
	flying = true
	_landing = false
	_settle = 0.0
	_spool = 0.0
	velocity = Vector3.ZERO
	_cine = "takeoff"
	_cine_t = 0.0
	_ground_y = global_position.y
	cine_begin.emit()
	_flight_yaw = rotation.y
	_prev_yaw = rotation.y
	_flight_pitch = 0.0
	_flight_roll = 0.0
	_throttle = 0.0
	pilot.in_ship = true
	pilot.velocity = Vector3.ZERO
	if pilot.visual:
		pilot.visual.visible = false
	if pilot.blaster:
		pilot.blaster.clear_bolts()
	if _cam == null:
		_cam = Camera3D.new()
		_cam.name = "FlightCamera"
		_cam.fov = 76.0
		_cam.near = 0.1
		_cam.far = 1600.0
		_cam.top_level = true
		add_child(_cam)
	_cam_ready = false
	_cam_yaw = _flight_yaw
	_cam_pitch = _flight_pitch
	_cam.current = true
	if audio:
		audio.set_engine(true)
		audio.play("engine_loop", -10.0, 1.0)
		audio.play("lift", -11.0, 1.0)
	if world != null:
		var b := Basis.from_euler(Vector3(0, _flight_yaw, 0))
		for off in [Vector3(0, 0.1, -3.1), Vector3(-1.75, 0.1, 2.2), Vector3(1.75, 0.1, 2.2)]:
			CombatFX.dust_puff(self, off)
	took_off.emit()


## Touch down where the ship is, climb out and hand control back to the suit.
func land() -> void:
	if not flying:
		return
	flying = false
	_landing = false
	_touchdown()


## F while airborne: fly the last stretch down instead of dropping the hull.
func request_land() -> bool:
	if not flying or world == null:
		return false
	flying = false
	velocity = Vector3.ZERO
	_landing = true
	_land_t = 0.0
	_land_from = global_position
	_land_rot_from = rotation
	var fit := ground_fit(best_pad(global_position, _flight_yaw), _flight_yaw)
	_land_goal = fit["pos"]
	_land_rot_to = fit["rot"]
	_engine_on = false
	if _audio:
		_audio.set_engine(false)
		_audio.play("engine_loop", -14.0, 0.85)
	return true


## A reload lands him back in the world with the ship parked: whatever beat the
## ship was in when the game was written down - climbing, flying, halfway down a
## landing - is over. Without this the hull kept descending toward a goal from
## the old world and the pilot stayed strapped in on the ground.
func settle_after_load() -> void:
	flying = false
	_landing = false
	_cine = ""
	_cine_t = 0.0
	velocity = Vector3.ZERO
	_flight_roll = 0.0
	_engine_on = false
	_spool = 1.0
	rotation.x = 0.0
	rotation.z = 0.0
	if _cam != null and is_instance_valid(_cam):
		_cam.current = false
	if _pilot != null and is_instance_valid(_pilot):
		_pilot.in_ship = false
		if _pilot.visual:
			_pilot.visual.visible = true
		_pilot.velocity = Vector3.ZERO
	_pilot = null
	if _audio:
		_audio.set_engine(false)
	place_on_ground()


func _land_step(delta: float) -> void:
	_land_t += delta
	var k := clampf(_land_t / LAND_TIME, 0.0, 1.0)
	var e := k * k
	position = _land_from.lerp(_land_goal, e)
	rotation = _land_rot_from.lerp(_land_rot_to, e)
	if k >= 1.0:
		_landing = false
		_touchdown()


func _touchdown() -> void:
	velocity = Vector3.ZERO
	_flight_roll = 0.0
	rotation.x = 0.0
	rotation.z = 0.0
	place_on_ground()
	if _engine_on and _audio:
		_audio.set_engine(false)
	_engine_on = false
	if _audio:
		_audio.play("engine_loop", -13.0, 0.8)
		_audio.play("land_thump", -8.0, 1.0)
	# dust off the pads and a compress of the legs, so the hull arrives with weight
	for off in [Vector3(0, 0.1, -3.1), Vector3(-1.75, 0.1, 2.2), Vector3(1.75, 0.1, 2.2)]:
		CombatFX.dust_puff(self, off)
	_settle_base = position.y
	_settle = 1.0
	if _pilot:
		_pilot.in_ship = false
		if _pilot.visual:
			_pilot.visual.visible = true
		var off := global_transform.basis * Vector3(-4.2, 0, 1.0)
		var at := global_position + off
		at.y = world.height_at(at.x, at.z) + 1.2 if world != null else global_position.y
		_pilot.global_position = at
		_pilot.velocity = Vector3.ZERO
		_pilot.yaw = _flight_yaw
		_pilot.pitch = 0.1
		# the suit camera waits: a ground camera watches the hull settle first
		_cine = "landing"
		_cine_t = 0.0
		cine_begin.emit()
	landed.emit(global_position)


## Ground, spool, lift: the hull rises past a camera planted at the pad, dust
## rolling out under it, then the chase view takes over.
func _takeoff_step(delta: float) -> void:
	if cine_freeze >= 0.0:
		_cine_t = cine_freeze
	else:
		_cine_t += delta
	var t := _cine_t
	var lift := 0.0
	if t > 0.85:
		var k := clampf((t - 0.85) / 1.45, 0.0, 1.0)
		lift = (k * k * (3.0 - 2.0 * k)) * 3.8
	global_position.y = _ground_y + lift
	if t >= 0.85 and t - delta < 0.85:
		for off in [Vector3(0, 0.1, -3.1), Vector3(-1.75, 0.1, 2.2), Vector3(1.75, 0.1, 2.2)]:
			CombatFX.dust_puff(self, off)
	if _cam != null:
		# stand the camera on the sunlit side so the hull is lit rather than a
		# silhouette against the sun
		var to_sun := Vector3(0.35, 0.0, 0.25).normalized()
		if world != null:
			var sn := world.get_node_or_null("Sun")
			if sn is DirectionalLight3D:
				to_sun = ((sn as DirectionalLight3D).global_transform.basis.z).normalized()
				to_sun.y = 0.0
				to_sun = to_sun.normalized()
		var pick := Vector3(0, 0, 1)
		var best := -2.0
		for i in 16:
			var a := TAU * float(i) / 16.0
			var d := Vector3(cos(a), 0.0, sin(a))
			var score: float = d.dot(to_sun)
			if score > best:
				best = score
				pick = d
		var rise := clampf(lift / 3.8, 0.0, 1.0)
		var at := global_position + pick * 11.0
		at.y = _ground_y + 1.4 + rise * 2.2
		_cam.global_position = at
		_cam.look_at(global_position + Vector3(0, 2.1 + rise * 0.9, 0), Vector3.UP)
		_cam.fov = 58.0
		_cam.current = true
	if t >= 2.5:
		_cine = ""
		cine_end.emit()
		_cam_ready = false
		velocity = Vector3(0, 1.6, 0)
		if _audio:
			_audio.set_engine(true)


## After touchdown: a low camera at the pad holds on the hull while the legs
## take the weight and the dust settles, then the suit camera comes back.
func _landing_step(delta: float) -> void:
	if cine_freeze >= 0.0:
		_cine_t = cine_freeze
	else:
		_cine_t += delta
	var t := _cine_t
	if _cam != null:
		var to_sun := Vector3(0.35, 0.0, 0.25).normalized()
		if world != null:
			var sn := world.get_node_or_null("Sun")
			if sn is DirectionalLight3D:
				to_sun = ((sn as DirectionalLight3D).global_transform.basis.z).normalized()
				to_sun.y = 0.0
				to_sun = to_sun.normalized()
		var pick := Vector3(0, 0, 1)
		var best := -2.0
		for i in 16:
			var a := TAU * float(i) / 16.0
			var d := Vector3(cos(a), 0.0, sin(a))
			var score: float = d.dot(to_sun)
			if score > best:
				best = score
				pick = d
		var k := clampf(t / 1.6, 0.0, 1.0)
		var at := global_position + pick * lerpf(10.5, 8.6, k)
		at.y = global_position.y + lerpf(1.7, 2.0, k)
		_cam.global_position = at
		_cam.look_at(global_position + Vector3(0, 1.8, 0), Vector3.UP)
		_cam.fov = 56.0
		_cam.current = true
	if t >= 1.6:
		_cine = ""
		cine_end.emit()
		if _pilot != null and _pilot.camera != null:
			_pilot.camera.current = true


func _flight_input(event: InputEvent) -> void:
	if not flying:
		return
	if event is InputEventMouseMotion and not Touch.suppress_look and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Touch.active):
		if Controls.down("ship_freelook"):
			# ALT: he looks around, the hull keeps its heading
			_look_yaw = clampf(_look_yaw - event.relative.x * 0.0026, -1.5, 1.5)
			_look_pitch = clampf(_look_pitch - event.relative.y * 0.0022, -0.85, 0.85)
			_look_t = 1.0
		else:
			_flight_yaw -= event.relative.x * 0.0022
			_flight_pitch = clampf(_flight_pitch - event.relative.y * 0.0019, -1.15, 1.15)


func _unhandled_input(event: InputEvent) -> void:
	_flight_input(event)
	if not flying or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_G:
			gear_down = not gear_down
			if _audio != null:
				_audio.play("reload", -12.0, 0.8)
		KEY_L:
			lights_on = not lights_on
			if _lamp != null:
				_lamp.visible = lights_on
		KEY_X:
			shields_up = not shields_up
		KEY_V:
			weapons_hot = not weapons_hot
		KEY_T:
			engine_mode = 1 - engine_mode


## Which control context he is in, worked out every frame from where the
## ship actually is, never from which key he last pressed.
func mode() -> String:
	if not flying:
		return "ground"
	if altitude() < 6.0 and velocity.length() < 26.0:
		return "ground"
	return "atmosphere"


func _fly(delta: float) -> void:
	if _cine != "":
		return
	if world == null:
		return
	mode_name = mode()
	# ALT released: the view eases back behind the nose
	if not Controls.down("ship_freelook"):
		_look_yaw = lerpf(_look_yaw, 0.0, clampf(delta * 3.2, 0.0, 1.0))
		_look_pitch = lerpf(_look_pitch, 0.0, clampf(delta * 3.2, 0.0, 1.0))
	if mode_name == "ground":
		_ground(delta)
	else:
		_air(delta)
	if _pilot:
		_pilot.global_position = global_position + Vector3(0, 1.0, 0)
	_update_flight_camera(delta)
	if _audio:
		var eng := _throttle > 0.05 or velocity.length() > 1.0
		if eng != _engine_on:
			_engine_on = eng
			_audio.set_engine(eng)


## Wheels on the ground: W/S drive him along, A/D steer the nose wheel, SPACE
## brakes, SHIFT lifts him off once he has throttle on.
func _ground(delta: float) -> void:
	var want := 0.0
	if Controls.down("ship_throttle_up"):
		want = 1.0
	elif Controls.down("ship_throttle_down"):
		want = -0.6
	_throttle = move_toward(_throttle, want, delta * 1.5)
	var steer := 0.0
	if Controls.down("ship_steer_left"):
		steer += 1.0
	if Controls.down("ship_steer_right"):
		steer -= 1.0
	if absf(_throttle) > 0.05:
		_flight_yaw += steer * delta * 0.85 * clampf(absf(_throttle), 0.0, 1.0)
	_flight_pitch = lerpf(_flight_pitch, 0.0, delta * 3.0)
	_flight_roll = lerpf(_flight_roll, 0.0, delta * 3.0)
	var basis := Basis.from_euler(Vector3(0.0, _flight_yaw, 0.0))
	var taxi := _throttle * 13.0
	var v := -basis.z * taxi
	if Controls.down("ship_brake"):
		# braking also pulls the throttle back, or the drive would just fight it
		_throttle = move_toward(_throttle, 0.0, delta * 4.0)
		v = v.move_toward(Vector3.ZERO, delta * 26.0)
	var ground: float = world.height_at(global_position.x, global_position.z)
	global_position += v * delta
	global_position.y = ground + 1.6
	velocity = Vector3(v.x, 0.0, v.z)
	rotation = Vector3(0.0, _flight_yaw, 0.0)
	# takeoff: throttle on, then SHIFT raises the hull off the pads
	if Controls.down("ship_boost") and _throttle > 0.6:
		velocity.y = FLY_ACCEL * 1.5
		global_position.y = ground + 1.7
		if _throttle > 0.85:
			_throttle = 1.0


func _air(delta: float) -> void:
	var want := 0.0
	if Controls.down("ship_throttle_up"):
		want = 1.0
	elif Controls.down("ship_throttle_down"):
		want = -0.35
	_throttle = move_toward(_throttle, want, delta * 1.6)
	var boost := 1.0
	if Controls.down("ship_boost"):
		boost = FLY_BOOST / FLY_MAX
	# A/D rolls the hull, Q/E works the rudder
	var roll_in := 0.0
	if Controls.down("ship_roll_left"):
		roll_in += 1.0
	if Controls.down("ship_roll_right"):
		roll_in -= 1.0
	var rudder := 0.0
	if Controls.down("ship_rudder_left"):
		rudder += 1.0
	if Controls.down("ship_rudder_right"):
		rudder -= 1.0
	_flight_yaw += rudder * delta * 0.55
	_flight_roll = lerpf(_flight_roll, roll_in * 0.55, delta * 3.0)
	var top: float = FLY_MAX * boost
	var basis := Basis.from_euler(Vector3(-_flight_pitch, _flight_yaw, _flight_roll))
	var fwd := -basis.z
	var target_v := fwd * _throttle * top
	# vertical thrust from the jets, so it can hover and lift off
	var lift := 0.0
	if Controls.down("ship_climb"):
		lift += FLY_ACCEL * 1.4
	if Controls.down("ship_descend"):
		lift -= FLY_ACCEL * 1.2
	if _throttle < 0.0:
		lift += FLY_ACCEL * 0.5
	target_v.y += lift
	velocity = velocity.move_toward(target_v, FLY_ACCEL * delta * 1.6)
	# the same pull the pilot feels on foot, so a heavy world is heavy in the air
	var g_scale := 1.0
	if world != null and world.planet != null:
		g_scale = clampf(world.planet.gravity / 9.8, 0.6, 1.7)
	velocity.y -= FLY_GRAVITY * g_scale * delta * clampf(1.0 - absf(_throttle), 0.15, 1.0)
	global_position += velocity * delta
	# bank into turns and pitch the hull with the nose
	var yaw_delta := wrapf(_flight_yaw - _prev_yaw, -PI, PI) / maxf(delta, 0.0001)
	_prev_yaw = _flight_yaw
	if absf(roll_in) < 0.01:
		_flight_roll = lerpf(_flight_roll, clampf(-yaw_delta * 0.14, -0.5, 0.5), delta * 2.5)
	rotation = Vector3(-_flight_pitch, _flight_yaw, _flight_roll)
	var ground: float = world.height_at(global_position.x, global_position.z)
	if global_position.y < ground + 1.6:
		global_position.y = ground + 1.6
		velocity.y = maxf(velocity.y, 0.0)
	if global_position.y < world.planet.sea_level - 4.0:
		global_position.y = world.planet.sea_level + 6.0



## Chase camera with lag: it trails the hull's yaw and pitch, and picks up a
## fraction of the bank so a turn reads as a turn instead of a snap.
func _update_flight_camera(delta: float) -> void:
	if _cam == null:
		return
	if not _cam.current and _cine == "":
		_cam.current = true
	_cam_yaw = lerp_angle(_cam_yaw, _flight_yaw, clampf(delta * 2.6, 0.0, 1.0))
	_cam_pitch = lerpf(_cam_pitch, _flight_pitch, clampf(delta * 2.6, 0.0, 1.0))
	var b := Basis.from_euler(Vector3(-_cam_pitch + _look_pitch, _cam_yaw + _look_yaw, 0.0))
	var desired := global_position + b * Vector3(0, 4.0, 13.5)
	if not _cam_ready:
		_cam.global_position = desired
		_cam_ready = true
	else:
		_cam.global_position = _cam.global_position.lerp(desired, clampf(delta * 4.5, 0.0, 1.0))
	var ahead := global_position - b.z * 16.0
	var up := Vector3.UP.rotated(-b.z, _flight_roll * 0.45)
	if _cam.global_position.distance_to(ahead) > 0.2:
		_cam.look_at(ahead, up)


func altitude() -> float:
	if world == null:
		return 0.0
	return global_position.y - world.height_at(global_position.x, global_position.z)


func _process(delta: float) -> void:
	_t += delta
	if _cine == "takeoff":
		_takeoff_step(delta)
	elif _cine == "landing":
		_landing_step(delta)
	elif _landing:
		_land_step(delta)
	elif flying:
		_fly(delta)
	if _spool < 1.0:
		_spool = minf(1.0, _spool + delta * 1.2)
	var fire := 2.0 + 0.35 * sin(_t * 2.4)
	if flying:
		fire *= 0.35 + 0.65 * _spool
	elif not _landing:
		fire *= 0.12
	for g in _glow:
		g.emission_energy_multiplier = fire
	if _settle > 0.0:
		_settle = maxf(0.0, _settle - delta * 2.2)
		position.y = _settle_base - 0.26 * sin((1.0 - _settle) * PI)


func place_on_ground() -> void:
	if world == null:
		return
	var pad := best_pad(global_position, rotation.y)
	var fit := ground_fit(pad, rotation.y)
	position = fit["pos"]
	rotation = fit["rot"]
	landed_height = position.y


## The flattest ground within a short hop: a ship does not perch on a cliff
## edge, it slides to the nearest pad it can stand on.
func best_pad(at: Vector3, yaw: float) -> Vector3:
	var best := at
	var best_score := INF
	for r in [0.0, 4.0, 8.0, 12.0]:
		for k in (1 if r == 0.0 else 8):
			var a := TAU * float(k) / 8.0
			var c := at + Vector3(cos(a) * r, 0.0, sin(a) * r)
			var b := Basis.from_euler(Vector3(0, yaw, 0))
			var hs: Array[float] = []
			for leg in [Vector3(0, 0, -3.1), Vector3(-1.75, 0, 2.2), Vector3(1.75, 0, 2.2)]:
				var w: Vector3 = c + b * leg
				hs.append(world.height_at(w.x, w.z))
			# a pad has to be flat and close; flatness matters more than distance
			var sc: float = (hs.max() - hs.min()) + r * 0.12
			if sc < best_score:
				best_score = sc
				best = c
	return best


## Fit the hull to the terrain under its three gear legs: a ship set down on a
## hillside takes the slope instead of burying a wing in it.
func ground_fit(at: Vector3, yaw: float) -> Dictionary:
	var b := Basis.from_euler(Vector3(0, yaw, 0))
	var legs := [Vector3(0, 0, -3.1), Vector3(-1.75, 0, 2.2), Vector3(1.75, 0, 2.2)]
	var h := []
	for leg in legs:
		var w: Vector3 = at + b * leg
		h.append(world.height_at(w.x, w.z))
	var pitch := clampf(atan2(float(h[0]) - (float(h[1]) + float(h[2])) * 0.5, 5.3), -0.3, 0.3)
	var roll := clampf(atan2(float(h[2]) - float(h[1]), 3.5), -0.24, 0.24)
	var rot := Vector3(pitch, yaw, roll)
	var rb := Basis.from_euler(rot)
	var y := -INF
	for leg in legs:
		var off: Vector3 = rb * leg
		var w: Vector3 = at + off
		y = maxf(y, world.height_at(w.x, w.z) - 0.05 - off.y)
	return {"pos": Vector3(at.x, y, at.z), "rot": rot}
