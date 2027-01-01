extends CanvasLayer
## Touch controls for the phone build: a stick to walk, a drag on the right to
## look, and the four things he does most. Every control speaks the same keys
## the keyboard does, so the game itself is untouched and both input paths work.

const STICK_HOME := Vector2(160, 548)
const STICK_R := 84.0
const KNOB_R := 38.0
const DEAD := 0.22

const BUTTONS := [
	{"id": "fire", "pos": Vector2(1078, 520), "r": 58.0, "label": "FIRE"},
	{"id": "jump", "pos": Vector2(1194, 452), "r": 44.0, "label": "JUMP"},
	{"id": "run", "pos": Vector2(1128, 540), "r": 40.0, "label": "RUN"},
	{"id": "gather", "pos": Vector2(966, 452), "r": 44.0, "label": "HOLD"},
	{"id": "use", "pos": Vector2(962, 592), "r": 42.0, "label": "F"},
]

var _canvas: Control
var _stick_index := -1
var _look_index := -1
var _stick := Vector2.ZERO
var _held := {}
var _buttons_down := {}
var _look_accum := Vector2.ZERO


func _ready() -> void:
	# above every HUD panel: a thumb control he cannot see is not a control
	layer = 20
	Touch.active = true
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_on_draw)
	set_process_input(true)


func _on_draw() -> void:
	var c := _canvas
	# stick: the ring is the reach, the knob is where his thumb is
	c.draw_circle(STICK_HOME, STICK_R, Color(0.05, 0.09, 0.12, 0.34))
	c.draw_arc(STICK_HOME, STICK_R, 0.0, TAU, 48, Color(0.55, 0.85, 1.0, 0.5), 2.0, true)
	c.draw_circle(STICK_HOME + _stick * STICK_R, KNOB_R, Color(0.6, 0.9, 1.0, 0.55))
	for b in BUTTONS:
		var at: Vector2 = b["pos"]
		var r: float = b["r"]
		var down: bool = _buttons_down.get(String(b["id"]), false)
		c.draw_circle(at, r, Color(0.06, 0.12, 0.16, 0.42 if not down else 0.62))
		c.draw_arc(at, r, 0.0, TAU, 40, Color(0.55, 0.9, 1.0, 0.75 if down else 0.45), 2.0, true)
		var f := ThemeDB.fallback_font
		var label := String(b["label"])
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		c.draw_string(f, at + Vector2(-w * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.92, 0.98, 1.0, 0.95))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			for b in BUTTONS:
				if Vector2(event.position).distance_to(b["pos"]) <= float(b["r"]):
					_buttons_down[String(b["id"])] = true
					_press(String(b["id"]), true)
					_canvas.queue_redraw()
					return
			if event.position.x < 640.0 and event.position.y > 300.0 and _stick_index < 0:
				_stick_index = event.index
				_stick = Vector2.ZERO
				_canvas.queue_redraw()
			elif _look_index < 0:
				_look_index = event.index
		else:
			for b in BUTTONS:
				if _buttons_down.get(String(b["id"]), false) and Vector2(event.position).distance_to(b["pos"]) <= float(b["r"]) * 1.6:
					_buttons_down[String(b["id"])] = false
					_press(String(b["id"]), false)
					_canvas.queue_redraw()
					return
			if event.index == _stick_index:
				_stick_index = -1
				_stick = Vector2.ZERO
				_walk(Vector2.ZERO)
				_canvas.queue_redraw()
			elif event.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		if event.index == _stick_index:
			var d := (Vector2(event.position) - STICK_HOME) / STICK_R
			_stick = d.limit_length(1.0)
			_walk(_stick)
			_canvas.queue_redraw()
		elif event.index == _look_index:
			# the same relative motion a captured mouse would report
			var m := InputEventMouseMotion.new()
			m.relative = event.relative * 1.35
			Input.parse_input_event(m)


## Stick to WASD, so the player's own movement code does the walking.
func _walk(v: Vector2) -> void:
	_set_key(KEY_W, v.y < -DEAD)
	_set_key(KEY_S, v.y > DEAD)
	_set_key(KEY_A, v.x < -DEAD)
	_set_key(KEY_D, v.x > DEAD)


func _press(id: String, on: bool) -> void:
	match id:
		"fire":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = on
			Input.parse_input_event(e)
		"jump":
			_set_key(KEY_SPACE, on)
		"run":
			_set_key(KEY_SHIFT, on)
		"gather":
			_set_key(KEY_E, on)
		"use":
			_set_key(KEY_F, on)


func _set_key(code: int, on: bool) -> void:
	if bool(_held.get(code, false)) == on:
		return
	_held[code] = on
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)
