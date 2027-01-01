extends Node
## Developer-only frame grabber. Inert unless running under the editor binary
## with PYSKY_CAPTURE_PATH set, so it does nothing in the shipped game.

var _path := ""
var _at := 45
var _n := 0
var _dead_at := -1


func _ready() -> void:
	# keeps counting while the tree is paused, so a paused frame still saves
	process_mode = Node.PROCESS_MODE_ALWAYS
	_path = OS.get_environment("PYSKY_CAPTURE_PATH")
	if _path == "" or not OS.has_feature("editor"):
		set_process(false)
		return
	var f := OS.get_environment("PYSKY_CAPTURE_FRAME")
	if f.is_valid_int():
		_at = int(f)


func _process(_delta: float) -> void:
	_n += 1
	if _n == 3:
		var main := get_tree().current_scene
		var view := OS.get_environment("PYSKY_CAPTURE_VIEW")
		var q := OS.get_environment("PYSKY_CAPTURE_QUALITY")
		if q.is_valid_int():
			main.settings.set_quality(int(q))
			main.settings.apply(get_viewport(), main.world, main.player)
		if main.has_method("capture_view"):
			main.capture_view(view)
	var scene := get_tree().current_scene
	if _n >= 8 and _n < _at and scene != null:
		var cv := String(scene.get("_cap_combat"))
		if cv == "combat" and int(scene.get("_cap_hits")) >= 1:
			_at = _n + 1
		elif cv == "hurt" and int(scene.get("_cap_hurt")) >= 1:
			_at = _n + 1
		elif cv == "kill" and bool(scene.get("_cap_dead")):
			if _dead_at < 0:
				_dead_at = _n
			elif _n >= _dead_at + 16:
				_at = _n + 1
	if _n >= _at:
		set_process(false)
		print("MEM static=%.1f MB" % (Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0))
		print("PERF draw_calls=%d objects=%d tris=%d" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		if scene != null and scene.get("space") != null:
			var sp = scene.get("space")
			print("SPACE shield=%s hull=%s raiders=%d" % [str(sp.get("shield")), str(sp.get("hull")), sp.raiders_alive()])
		get_viewport().get_texture().get_image().save_png(_path)
		get_tree().quit()
