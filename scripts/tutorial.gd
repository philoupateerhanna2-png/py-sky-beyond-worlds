class_name Tutorial
extends Node
## On-screen onboarding. One step at a time, each gated on the action actually
## being done, so it teaches by playing rather than by reading a wall of keys.

signal step_changed(index: int, title: String, key: String, body: String, total: int)
signal finished
signal ding

const STEPS := [
	{"id": "move", "title": "Walk", "key": "W A S D", "body": "Walk out from under the ship."},
	{"id": "look", "title": "Look", "key": "MOUSE", "body": "Look at the horizon."},
	{"id": "sprint", "title": "Run", "key": "SHIFT", "body": "Hold it and run."},
	{"id": "jet", "title": "Jetpack", "key": "SPACE", "body": "Jump, then hold it up there."},
	{"id": "mine", "title": "Ferrite", "key": "HOLD E", "body": "That pale rock is ferrite. Hold E."},
	{"id": "shoot", "title": "Blaster", "key": "LEFT CLICK", "body": "Something is coming. Left click."},
	{"id": "satchel", "title": "Satchel", "key": "I", "body": "What you mine lands in here."},
	{"id": "craft", "title": "Fabricator", "key": "C", "body": "Make the plating."},
	{"id": "board", "title": "The ship", "key": "F", "body": "Get in."},
	{"id": "ship_ground", "title": "Roll", "key": "W", "body": "Throttle up. She rolls."},
	{"id": "ship_lift", "title": "Lift", "key": "SHIFT", "body": "Throttle open, then hold SHIFT. Lift her off."},
	{"id": "atmo", "title": "Climb", "key": "SPACE", "body": "SPACE climbs. Take her up."},
	{"id": "space", "title": "Space", "key": "MOUSE", "body": "Out here she keeps her momentum. Steer with the mouse."},
	{"id": "planetfall", "title": "Descent", "key": "F", "body": "In range. F starts the descent."},
]

var index := 0
var active := false
var done := false
var main: Node
var _start_pos := Vector3.ZERO
var _start_yaw := 0.0
var _moved := 0.0
var _seen_air := false
var _steps_done := {}
var _step_t := 0.0
var _marker: Label3D
var _marker_target: Node3D


## A floating tag over whatever the current step is about, so the instruction
## sits on the thing he should be looking at instead of only in a card.
func _ensure_marker() -> void:
	if _marker != null or main == null:
		return
	_marker = Label3D.new()
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.font_size = 22
	_marker.pixel_size = 0.0011
	_marker.fixed_size = true
	_marker.modulate = Color(1.0, 0.9, 0.62, 0.85)
	_marker.outline_modulate = Color(0.02, 0.04, 0.06, 0.9)
	_marker.outline_size = 8
	_marker.render_priority = 4
	_marker.visible = false
	main.add_child(_marker)


func _marker_text() -> String:
	match String(STEPS[index]["id"]):
		# the tag names the thing; the line carries the instruction
		"mine": return "FERRITE"
		"shoot": return "HOSTILE"
		"board": return "SHIP"
	return ""


func _nearest(group_check: String) -> Node3D:
	if main == null or main.player == null:
		return null
	var from: Vector3 = main.player.global_position
	var best: Node3D = null
	var best_d := 1e9
	match group_check:
		"resource":
			if main.world == null:
				return null
			for n in main.world.get_children():
				if n is WorldResource:
					var d: float = n.global_position.distance_to(from)
					if d < best_d:
						best_d = d
						best = n
		"creature":
			if main.creatures == null:
				return null
			for c in main.creatures.creatures:
				if is_instance_valid(c) and not c._dead:
					var d: float = c.global_position.distance_to(from)
					if d < best_d:
						best_d = d
						best = c
		"ship":
			if main.ship != null and is_instance_valid(main.ship):
				return main.ship
	return best


func _update_marker() -> void:
	_ensure_marker()
	if _marker == null:
		return
	var text := _marker_text()
	if text == "":
		_marker.visible = false
		return
	# nothing on foot to point at while he is flying: the tag would sit on his
	# own hull in the middle of the screen
	if main.space != null or (main.ship != null and main.ship.flying):
		_marker.visible = false
		return
	var id := String(STEPS[index]["id"])
	if _marker_target == null or not is_instance_valid(_marker_target):
		_marker_target = _nearest("resource") if id == "mine" else (_nearest("creature") if id == "shoot" else _nearest("ship"))
	if _marker_target == null or not is_instance_valid(_marker_target):
		_marker.visible = false
		return
	var top := 1.7
	if id == "shoot" and _marker_target is Creature:
		top = 2.2 * float(_marker_target.size)
	elif id == "board":
		top = 3.2
	_marker.text = text
	# the tag breathes rather than blinks: slow, small, never jumpy
	var bob := sin(Time.get_ticks_msec() * 0.0011) * 0.07
	_marker.global_position = _marker_target.global_position + Vector3(0, top + bob, 0)
	_marker.visible = true


func begin(main_ref: Node) -> void:
	main = main_ref
	_step_t = 0.0
	if main != null and main.player != null:
		_start_pos = main.player.global_position
		_start_yaw = main.player.yaw
	index = 0
	_moved = 0.0
	_seen_air = false
	active = true
	done = false
	_emit()


func jump_to(i: int) -> void:
	_step_t = 0.0
	index = clampi(i, 0, STEPS.size() - 1)
	active = true
	_emit()


func skip() -> void:
	if not active:
		return
	active = false
	if _marker != null:
		_marker.visible = false
	finished.emit()


func _emit() -> void:
	_step_t = 0.0
	_marker_target = null
	if _marker != null:
		_marker.visible = false
	if index >= STEPS.size():
		return
	var s: Dictionary = STEPS[index]
	step_changed.emit(index, String(s["title"]), String(s["key"]), String(s["body"]), STEPS.size())


func notify(event: String) -> void:
	if not active or index >= STEPS.size():
		return
	if String(STEPS[index]["id"]) == event:
		_advance()


func _advance() -> void:
	if index < STEPS.size():
		_steps_done[String(STEPS[index]["id"])] = true
	index += 1
	ding.emit()
	if index >= STEPS.size():
		active = false
		done = true
		finished.emit()
		return
	_emit()


func _process(delta: float) -> void:
	if not active or main == null or index >= STEPS.size():
		if _marker != null:
			_marker.visible = false
		return
	_update_marker()
	var p = main.player
	if p == null:
		return
	_step_t += delta
	var id := String(STEPS[index]["id"])
	if id == "jet" and not p.is_on_floor():
		_seen_air = true
	# every step is a real action, and a step he has already done is not repeated:
	# the card shows for a beat so he can read it, then it moves on
	if _step_t >= 0.7 and _satisfied(id):
		_advance()


## Is the action this step teaches already true? Used both to advance and to
## skip a step he came in already knowing.
func _satisfied(id: String) -> bool:
	var p = main.player
	if p == null:
		return false
	match id:
		"move":
			return p.global_position.distance_to(_start_pos) > 7.0
		"look":
			return absf(wrapf(p.yaw - _start_yaw, -PI, PI)) > 0.9
		"sprint":
			return p.top_speed > 7.2
		"jet":
			return _seen_air and p.has_jetted
		"mine":
			return main.inventory != null and main.inventory.count("ferrite") > 0
		"shoot":
			return p.blaster != null and p.blaster.shots > 0
		"satchel":
			return _panel_open("inv") or (main.character != null and main.character.visible)
		"craft":
			return _panel_open("craft")
		"board":
			return p.in_ship
		"ship_ground":
			return main.ship != null and is_instance_valid(main.ship) and main.ship.flying \
				and absf(float(main.ship.get("_throttle"))) > 0.1
		"ship_lift":
			return main.ship != null and is_instance_valid(main.ship) and main.ship.altitude() > 8.0
		"atmo":
			return main.ship != null and is_instance_valid(main.ship) and main.ship.altitude() > 80.0
		"space":
			return main.space != null
		"planetfall":
			return main.space != null and main.space.landing_ready()
	return false


func _panel_open(name: String) -> bool:
	return main.hud != null and main.hud.is_open(name)


func step_done(id: String) -> bool:
	return _steps_done.has(id)
