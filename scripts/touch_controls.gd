extends CanvasLayer
## The phone layout, drawn for a thumb rather than translated from a keyboard.
## The stick owns its ring and nothing else, a drag anywhere else looks, and the
## bar along the bottom opens the screens that used to need a key. Every button
## writes to Touch, never into the input queue, so a press cannot trip a key
## handler somewhere else in the game.
##
## Positions come from the viewport every time it changes, so a phone that is
## wider, taller or squarer than 1280x720 still gets its thumbs where they go.

signal panel(name: String)

const STICK_R := 88.0
const KNOB_R := 40.0
const DEAD := 0.2

const BUTTONS := ["fire", "run", "jump", "gather", "use"]
const LABELS := {"fire": "FIRE", "run": "RUN", "jump": "JUMP", "gather": "HOLD", "use": "USE"}
const BAR := [
	{"id": "inv", "label": "BAG"},
	{"id": "craft", "label": "BUILD"},
	{"id": "map", "label": "CHART"},
	{"id": "upgrades", "label": "GEAR"},
	{"id": "pause", "label": "PAUSE"},
]

var flight := false

var _canvas: Control
var _size := Vector2(1280, 720)
var _stick_home := Vector2(150, 552)
var _spots := {}
var _bar := []
var _portrait := false
var _stick_index := -1
var _stick := Vector2.ZERO
var _buttons_down := {}
var _bar_down := -1


func _ready() -> void:
	# above every HUD panel: a thumb control he cannot see is not a control
	layer = 20
	Touch.active = true
	Touch.reset()
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.draw.connect(_on_draw)
	_canvas.resized.connect(_layout)
	_layout()


func set_flight(on: bool) -> void:
	if flight == on:
		return
	flight = on
	_release_all()
	_canvas.queue_redraw()


func _layout() -> void:
	_size = get_viewport().get_visible_rect().size
	_portrait = _size.y > _size.x
	var w := _size.x
	var h := _size.y
	# thumbs live at the bottom corners whatever the shape of the glass
	_stick_home = Vector2(150.0, h - 168.0)
	_spots = {
		"fire": {"pos": Vector2(w - 228.0, h - 208.0), "r": 60.0},
		"run": {"pos": Vector2(w - 92.0, h - 208.0), "r": 44.0},
		"jump": {"pos": Vector2(w - 112.0, h - 312.0), "r": 44.0},
		"gather": {"pos": Vector2(330.0, h - 90.0), "r": 46.0},
		"use": {"pos": Vector2(w - 560.0, h - 150.0), "r": 44.0},
	}
	_bar.clear()
	var bar_w := 76.0
	var step := 82.0
	var total := step * (BAR.size() - 1) + bar_w
	var x0 := w * 0.5 - total * 0.5
	for i in BAR.size():
		_bar.append(Rect2(Vector2(x0 + step * i, h - 60.0), Vector2(bar_w, 46.0)))
	_canvas.queue_redraw()


func _on_draw() -> void:
	var c := _canvas
	var f := ThemeDB.fallback_font
	if _portrait:
		var t := "turn the phone - this plays in landscape"
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var tp := Vector2(_size.x * 0.5 - tw * 0.5, 150)
		c.draw_rect(Rect2(tp + Vector2(-16, -22), Vector2(tw + 32, 34)), Color(0.02, 0.05, 0.08, 0.6), true)
		c.draw_string(f, tp, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.9, 0.97, 1.0, 0.95))
	c.draw_circle(_stick_home, STICK_R, Color(0.05, 0.09, 0.12, 0.34))
	c.draw_arc(_stick_home, STICK_R, 0.0, TAU, 48, Color(0.55, 0.85, 1.0, 0.5), 2.0, true)
	c.draw_circle(_stick_home + _stick * STICK_R, KNOB_R, Color(0.6, 0.9, 1.0, 0.5))
	for id in BUTTONS:
		if flight and (id == "gather" or id == "use"):
			continue
		var at: Vector2 = _spots[id]["pos"]
		var r: float = _spots[id]["r"]
		var down: bool = _buttons_down.get(id, false)
		c.draw_circle(at, r, Color(0.06, 0.12, 0.16, 0.62 if down else 0.42))
		c.draw_arc(at, r, 0.0, TAU, 40, Color(0.55, 0.9, 1.0, 0.75 if down else 0.45), 2.0, true)
		var label: String = LABELS[id]
		var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		c.draw_string(f, at + Vector2(-lw * 0.5, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.92, 0.98, 1.0, 0.95))
	for i in _bar.size():
		var r: Rect2 = _bar[i]
		var down: bool = _bar_down == i
		c.draw_rect(r, Color(0.06, 0.12, 0.16, 0.62 if down else 0.4), true)
		c.draw_rect(r, Color(0.55, 0.9, 1.0, 0.6 if down else 0.32), false, 1.0)
		var label := String(BAR[i]["label"])
		var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		c.draw_string(f, r.position + Vector2(r.size.x * 0.5 - lw * 0.5, r.size.y * 0.5 + 4), label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.97, 1.0, 0.9))
	# which branch ran, in the corner, so a frame can prove it
	var d := Device.describe()
	var dw := f.get_string_size(d, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	c.draw_rect(Rect2(Vector2(18, 114), Vector2(dw + 14, 18)), Color(0.02, 0.05, 0.08, 0.5), true)
	c.draw_string(f, Vector2(25, 127), d, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.78, 0.93, 1.0, 0.8))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, Vector2(event.position))
		else:
			_on_release(event.index, Vector2(event.position))
	elif event is InputEventScreenDrag:
		# a browser and a phone do not agree on touch indices, so the stick is
		# decided by where the finger is, not by which finger it claims to be
		if _stick_index >= 0 and Vector2(event.position).distance_to(_stick_home) <= STICK_R * 2.2:
			var d := (Vector2(event.position) - _stick_home) / STICK_R
			_stick = d.limit_length(1.0)
			_steer(_stick)
			_canvas.queue_redraw()
		else:
			# the drag that is not the stick is the look: one source, read by
			# the player, never the browser's emulated mouse
			Touch.look += Vector2(event.relative)


func _on_press(index: int, at: Vector2) -> void:
	for i in _bar.size():
		if (_bar[i] as Rect2).has_point(at):
			_bar_down = i
			_release_all()
			panel.emit(String(BAR[i]["id"]))
			_canvas.queue_redraw()
			return
	for id in BUTTONS:
		if flight and (id == "gather" or id == "use"):
			continue
		if at.distance_to(_spots[id]["pos"]) <= float(_spots[id]["r"]):
			_buttons_down[id] = true
			_press(id, true)
			_canvas.queue_redraw()
			return
	if at.distance_to(_stick_home) <= STICK_R * 1.25 and _stick_index < 0:
		_stick_index = index
		_stick = Vector2.ZERO
		# the stick finger must not also turn the view through the emulated mouse
		Touch.suppress_look = true
		_canvas.queue_redraw()
	else:
		Touch.suppress_look = false


func _on_release(index: int, at: Vector2 = Vector2.ZERO) -> void:
	var _at_near_stick := _stick_index >= 0 and at.distance_to(_stick_home) <= STICK_R * 2.2
	if index != _stick_index and not _buttons_down.has("fire") and _bar_down < 0 and _stick_index >= 0 and not _any_button_down():
		# a release we cannot place: let go of everything rather than walk on
		_release_all()
		_stick_index = -1
		_stick = Vector2.ZERO
		_canvas.queue_redraw()
		return
	if _bar_down >= 0:
		_bar_down = -1
		_canvas.queue_redraw()
		return
	for id in _buttons_down.keys():
		if bool(_buttons_down[id]):
			_buttons_down[id] = false
			_press(String(id), false)
			_canvas.queue_redraw()
			return
	if _stick_index >= 0 and (_at_near_stick or index == _stick_index):
		_stick_index = -1
		_stick = Vector2.ZERO
		_steer(Vector2.ZERO)
		Touch.suppress_look = false
		_canvas.queue_redraw()


## Stick to the game's own movement keys on foot, and to the ship's actions in
## the air, so nothing has to know a thumb exists.
func _steer(v: Vector2) -> void:
	if flight:
		_action("ship_throttle_up", v.y < -DEAD)
		_action("ship_throttle_down", v.y > DEAD)
		_action("ship_roll_left", v.x < -DEAD)
		_action("ship_roll_right", v.x > DEAD)
		return
	Touch.set_key(KEY_W, v.y < -DEAD)
	Touch.set_key(KEY_S, v.y > DEAD)
	Touch.set_key(KEY_A, v.x < -DEAD)
	Touch.set_key(KEY_D, v.x > DEAD)


func _press(id: String, on: bool) -> void:
	match id:
		"fire":
			Touch.trigger = on
		"jump":
			Touch.set_key(KEY_SPACE, on)
			if flight:
				_action("ship_climb", on)
		"run":
			Touch.set_key(KEY_SHIFT, on)
			if flight:
				_action("ship_boost", on)
		"gather":
			Touch.set_key(KEY_E, on)
		"use":
			Touch.set_key(KEY_F, on)


func _any_button_down() -> bool:
	for id in _buttons_down.keys():
		if bool(_buttons_down[id]):
			return true
	return false


func _action(name: String, on: bool) -> void:
	if not InputMap.has_action(name):
		return
	if on:
		Input.action_press(name)
	else:
		Input.action_release(name)


func _release_all() -> void:
	for id in _buttons_down.keys():
		_buttons_down[id] = false
	for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE, KEY_SHIFT, KEY_E, KEY_F]:
		Touch.set_key(k, false)
	Touch.trigger = false
	for a in ["ship_throttle_up", "ship_throttle_down", "ship_roll_left", "ship_roll_right", "ship_climb", "ship_boost"]:
		_action(a, false)
