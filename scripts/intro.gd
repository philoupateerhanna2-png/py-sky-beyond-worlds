class_name Intro
extends CanvasLayer
## The opening: a directed sequence of five shots on the parked ship, with
## letterbox bars, a title beat and a synth sting. Any key skips it. It never
## blocks the game behind a menu: it ends in the world with the guide running.
##
## Every shot is a camera move on the ship's own ground, so the sequence reads
## as one scene rather than a slideshow.

signal done

const TOTAL := 27.0

var _main: Node
var _t := 0.0
var _shot := -1
var _cam: Camera3D
var _shots: Array[Dictionary] = []
var _bars: Array[ColorRect] = []
var _title: Label
var _sub: Label
var _line: Label
var _press: Label
var _veil: ColorRect
var _finished := false
var _player_home := Vector3.ZERO
var _player_was_visible := true
## Frame grabber hook: pin the sequence at a moment so a shot is repeatable.
var freeze_t := -1.0


func setup(main_ref: Node) -> void:
	_main = main_ref
	if _main != null and _main.player != null:
		_player_home = _main.player.global_position
		_player_was_visible = _main.player.visual.visible if _main.player.visual != null else true
	# _ready runs when this is added to the tree, before the main node is handed
	# over, so the shot list is built here
	_build_shots()


func _ready() -> void:
	layer = 30
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	for i in 2:
		var bar := ColorRect.new()
		bar.color = Color(0.01, 0.012, 0.016, 1.0)
		bar.size = Vector2(1280, 96)
		bar.position = Vector2(0, -96 if i == 0 else 720)
		root.add_child(bar)
		_bars.append(bar)

	_veil = ColorRect.new()
	_veil.color = Color(0.004, 0.006, 0.01, 1.0)
	_veil.position = Vector2.ZERO
	_veil.size = Vector2(1280, 720)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_veil)

	_title = _label("PY SKY", 72, Color(0.95, 0.98, 1.0))
	_title.position = Vector2(0, 236)
	_title.size = Vector2(1280, 86)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	root.add_child(_title)

	_sub = _label("B E Y O N D   W O R L D S", 17, Color(0.55, 0.85, 1.0))
	_sub.position = Vector2(0, 322)
	_sub.size = Vector2(1280, 24)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.modulate.a = 0.0
	root.add_child(_sub)

	_line = _label("", 15, Color(0.82, 0.9, 0.96, 0.95))
	_line.position = Vector2(0, 358)
	_line.size = Vector2(1280, 22)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.text = "A lone explorer, a borrowed ship, and eleven worlds that have never had a visitor."
	_line.modulate.a = 0.0
	root.add_child(_line)

	_press = _label("PRESS ANY KEY", 13, Color(0.6, 0.9, 1.0, 0.0))
	_press.position = Vector2(0, 402)
	_press.size = Vector2(1280, 20)
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_press)

	_build_shots()
	_enter_shot(0)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Five shots on the parked ship, in order, each with its own move.
func _build_shots() -> void:
	_shots.clear()
	if _main == null or _main.player == null or _main.ship == null:
		return
	if not is_instance_valid(_main.ship):
		return
	var ship: Node3D = _main.ship
	var p: Vector3 = ship.global_position
	var yaw: float = ship.rotation.y
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))

	# 0. black, sound only: the sequence opens on nothing, then cuts in hard
	_shots.append({
		"t0": 0.0, "t1": 1.4, "fov": 40.0,
		"a": p + fwd * (maxf(11.0, 11.0) * 0.5 + 1.9) - right * 0.7 + Vector3(0, 0.55, 0),
		"b": p + fwd * (maxf(11.0, 11.0) * 0.5 + 1.9) - right * 0.7 + Vector3(0, 0.55, 0),
		"la": p + fwd * 3.0 + Vector3(0, 1.35, 0), "lb": p + fwd * 3.0 + Vector3(0, 1.35, 0),
	})
	# 1. hard cut to the nose filling the frame, low enough that the hull looms,
	# then pull back and rise so the whole ship arrives at once
	var sz := _ship_size()
	var half := maxf(sz.x, sz.z) * 0.5
	var nose := p + fwd * (half - 0.5)
	_shots.append({
		"t0": 1.4, "t1": 6.6, "fov": 40.0,
		"a": nose + fwd * 2.4 - right * 0.7 + Vector3(0, 0.55, 0),
		"b": nose + fwd * 5.6 - right * 2.2 + Vector3(0, 1.5, 0),
		"la": nose - fwd * 1.4 + Vector3(0, 1.35, 0), "lb": p + Vector3(0, 2.0, 0),
	})
	# 2. tight on the front pad and the cooling engine: the machine, not the view
	_shots.append({
		"t0": 6.6, "t1": 9.6, "fov": 34.0,
		"a": p + fwd * 5.6 + right * 2.9 + Vector3(0, 0.55, 0),
		"b": p + fwd * 4.6 + right * 2.4 + Vector3(0, 0.75, 0),
		"la": p + fwd * 1.2 + Vector3(0, 1.35, 0), "lb": p + fwd * 1.6 + Vector3(0, 1.55, 0),
	})
	# 3. crane up and back: the ship small, the valley behind it
	_shots.append({
		"t0": 9.6, "t1": 14.6, "fov": 58.0,
		"a": p - fwd * 9.0 + right * 6.0 + Vector3(0, 1.6, 0),
		"b": p - fwd * 22.0 + right * 13.0 + Vector3(0, 15.0, 0),
		"la": p + Vector3(0, 2.4, 0), "lb": p + fwd * 26.0 + Vector3(0, 6.0, 0),
	})
	# 4. the explorer: he stands at the foot of the ramp, the hull over him
	var walker := p + fwd * 8.2 - right * 1.4
	walker.y = _ground(walker)
	_shots.append({
		"t0": 14.6, "t1": 19.8, "fov": 46.0,
		"a": walker + fwd * 3.6 + right * 3.4 + Vector3(0, 1.25, 0),
		"b": walker + fwd * 5.2 + right * 1.2 + Vector3(0, 1.45, 0),
		"la": walker + Vector3(0, 1.35, 0), "lb": walker + Vector3(0, 1.6, 0),
		"walker": walker, "walker_yaw": yaw + PI,
	})
	# 5. push in past the nose, and the title lands on the beat
	_shots.append({
		"t0": 19.8, "t1": TOTAL, "fov": 44.0,
		"a": p + fwd * 15.0 + right * 7.5 + Vector3(0, 2.2, 0),
		"b": p + fwd * 9.0 + right * 4.2 + Vector3(0, 2.9, 0),
		"la": p + Vector3(0, 2.6, 0), "lb": p + Vector3(0, 3.1, 0),
	})


## The ship's real extent, so a close shot is placed against the hull rather
## than a guessed distance from its origin.
func _ship_size() -> Vector3:
	if _main == null or _main.ship == null:
		return Vector3(11.0, 4.5, 11.0)
	var out := AABB()
	var first := true
	var stack: Array[Node] = [_main.ship]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			out = box if first else out.merge(box)
			first = false
		for c in n.get_children():
			stack.append(c)
	return out.size if not first else Vector3(11.0, 4.5, 11.0)


func _ground(at: Vector3) -> float:
	if _main != null and _main.world != null:
		return _main.world.height_at(at.x, at.z) + 0.05
	return at.y


func _enter_shot(i: int) -> void:
	if i < 0 or i >= _shots.size():
		return
	_shot = i
	var s: Dictionary = _shots[i]
	if _cam == null:
		_cam = Camera3D.new()
		_cam.near = 0.06
		_cam.far = 1600.0
		_main.add_child(_cam)
	_cam.fov = float(s["fov"])
	_cam.global_position = s["a"]
	_cam.look_at(s["la"], Vector3.UP)
	_cam.current = true
	# the explorer only exists in shot 4; the rest of the sequence is the ship
	if _main != null and _main.player != null and _main.player.visual != null:
		if s.has("walker"):
			_main.player.global_position = s["walker"]
			_main.player.yaw = float(s["walker_yaw"])
			_main.player.visual.visible = true
			_main.player.visual.rotation.y = float(s["walker_yaw"])
		else:
			_main.player.visual.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		_close()


func _process(delta: float) -> void:
	if _finished:
		return
	if freeze_t >= 0.0:
		_t = freeze_t
	else:
		_t += delta

	# pick the shot for this moment, so a cut is a cut and not a blend
	var want := 0
	for i in _shots.size():
		if _t >= float(_shots[i]["t0"]):
			want = i
	if want != _shot:
		_enter_shot(want)

	if _shot >= 0 and _shot < _shots.size():
		var s: Dictionary = _shots[_shot]
		var span: float = maxf(float(s["t1"]) - float(s["t0"]), 0.001)
		var k: float = clampf((_t - float(s["t0"])) / span, 0.0, 1.0)
		# ease out of the move so the camera settles instead of stopping dead
		var e := 1.0 - pow(1.0 - k, 2.0)
		if _cam != null:
			_cam.global_position = (s["a"] as Vector3).lerp(s["b"], e)
			var look: Vector3 = (s["la"] as Vector3).lerp(s["lb"], e)
			if _cam.global_position.distance_to(look) > 0.1:
				_cam.look_at(look, Vector3.UP)
			_cam.fov = float(s["fov"])

	_animate_text()

	if _t >= TOTAL:
		_close()


func _animate_text() -> void:
	# bars slide in over the first beat and stay for the sequence
	var bar_k := clampf(_t / 0.9, 0.0, 1.0)
	var bar_e := 1.0 - pow(1.0 - bar_k, 3.0)
	_bars[0].position.y = -96.0 + 96.0 * bar_e
	_bars[1].position.y = 720.0 - 96.0 * bar_e

	# the world arrives out of black, and the title lands as the last shot starts
	_veil.color.a = 1.0 - clampf((_t - 1.35) / 0.3, 0.0, 1.0)

	var t_in := 20.3
	if _t < t_in:
		_title.modulate.a = 0.0
		_sub.modulate.a = 0.0
		_line.modulate.a = 0.0
		_press.modulate.a = 0.0
		return
	# the title punches in and settles, then the lines follow on their own beats
	var tk := clampf((_t - t_in) / 0.55, 0.0, 1.0)
	_title.modulate.a = tk
	_title.scale = Vector2.ONE * lerpf(1.12, 1.0, tk)
	_title.pivot_offset = Vector2(640, 43)
	_sub.modulate.a = clampf((_t - (t_in + 0.7)) / 0.6, 0.0, 1.0)
	_line.modulate.a = clampf((_t - (t_in + 1.7)) / 0.8, 0.0, 1.0) * 0.92
	var pk := clampf((_t - (t_in + 2.9)) / 0.7, 0.0, 1.0)
	_press.modulate.a = pk * (0.55 + 0.45 * sin(_t * 3.0))


func _close() -> void:
	if _finished:
		return
	_finished = true
	if _main != null:
		if _main.player != null:
			if _main.player.visual != null:
				_main.player.visual.visible = _player_was_visible
			_main.player.global_position = _player_home
			if _main.player.camera != null:
				_main.player.camera.current = true
		if _main.has_method("audio") and _main.audio != null:
			_main.audio.play("ui_confirm", -13.0, 0.85)
	# fade out rather than cutting, then hand over to the game
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		done.emit()
		queue_free())
