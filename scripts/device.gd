extends Node
## One answer to "what is this thing", decided once at startup, from what the
## device reports rather than from a name. Everything downstream reads this:
## the touch layer, the player's look, the weapon. The answer is printed in the
## corner of the touch layout so a frame proves which branch ran.

enum Mode { KEYS, TOUCH, BOTH }

var mode: int = Mode.KEYS
var coarse := false
var touch_points := 0
var screen := Vector2.ZERO
var source := "default"
var probe := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screen = Vector2(DisplayServer.window_get_size())
	probe = OS.get_environment("PYSKY_PROBE") == "1"
	coarse = _coarse_pointer()
	touch_points = _touch_points()
	var mobile := OS.has_feature("mobile")
	var touch_screen := DisplayServer.is_touchscreen_available()
	if OS.get_environment("PYSKY_KEYS") == "1":
		mode = Mode.KEYS
		source = "forced keys"
	elif OS.get_environment("PYSKY_TOUCH") == "1":
		mode = Mode.TOUCH
		source = "forced touch"
	elif mobile:
		mode = Mode.TOUCH
		source = "mobile build"
	elif OS.has_feature("web") and _url_asks_probe():
		probe = true
		mode = Mode.TOUCH if _url_asks_touch() else mode
		source = "url probe"
	elif OS.has_feature("web") and _url_asks_touch():
		mode = Mode.TOUCH
		source = "url ?touch"
	elif coarse or touch_points > 0:
		mode = Mode.TOUCH
		source = "coarse pointer" if coarse else "touch points"
	elif touch_screen:
		# a laptop with a touch panel keeps its mouse and gains the thumb layout
		mode = Mode.BOTH
		source = "touch screen"
	else:
		mode = Mode.KEYS
		source = "keyboard"


func wants_touch() -> bool:
	return mode != Mode.KEYS


func describe() -> String:
	var m := "keys"
	if mode == Mode.TOUCH:
		m = "touch"
	elif mode == Mode.BOTH:
		m = "touch+mouse"
	return "%s  ·  %s  ·  coarse %s  ·  %d pt  ·  %dx%d" % [
		m, source, "yes" if coarse else "no", touch_points,
		int(screen.x), int(screen.y)]


func _url_asks_probe() -> bool:
	if not Engine.has_singleton("JavaScriptBridge"):
		return false
	var jb := Engine.get_singleton("JavaScriptBridge")
	return str(jb.eval("(location.search.indexOf('probe') >= 0 ? 1 : 0).toString()")) == "1"


## A page can be asked for the phone layout by hand, for testing on a desktop.
func _url_asks_touch() -> bool:
	if not Engine.has_singleton("JavaScriptBridge"):
		return false
	var jb := Engine.get_singleton("JavaScriptBridge")
	return str(jb.eval("(location.search.indexOf('touch') >= 0 ? 1 : 0).toString()")) == "1"


func _coarse_pointer() -> bool:
	if not Engine.has_singleton("JavaScriptBridge"):
		return false
	var jb := Engine.get_singleton("JavaScriptBridge")
	var v := str(jb.eval("((window.matchMedia && window.matchMedia('(pointer: coarse)').matches) ? 1 : 0).toString()"))
	return v == "1"


func _touch_points() -> int:
	if not Engine.has_singleton("JavaScriptBridge"):
		return 1 if DisplayServer.is_touchscreen_available() else 0
	var jb := Engine.get_singleton("JavaScriptBridge")
	var v := str(jb.eval("((navigator.maxTouchPoints || 0)).toString()"))
	return int(v) if v.is_valid_int() else 0
