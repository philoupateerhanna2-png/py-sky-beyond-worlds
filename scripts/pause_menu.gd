class_name PauseMenu
extends CanvasLayer
## Pause, laid over the frozen frame. The world stops; this is the only thing
## still listening, so ESC here always means "back to it".

signal chosen(action: String)

const CYAN := Color(0.38, 0.86, 1.0)

## What the game wants to say about saving, set before the menu is added.
var note := ""
## Where the run is: the world and the link he is on.
var where := ""
## What a death costs him, kept as a standing fact.
var cost := ""
## What quitting would cost him right now, said before he commits to it.
var quit_note := ""

var _box: VBoxContainer
var _confirm: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.008, 0.016, 0.035, 0.82)
	shade.size = Vector2(1280, 720)
	root.add_child(shade)
	var title := Label.new()
	title.text = "PAUSED"
	title.position = Vector2(80, 150)
	var tf := FontVariation.new()
	tf.base_font = ThemeDB.fallback_font
	tf.spacing_glyph = 12
	tf.variation_embolden = 0.4
	title.add_theme_font_override("font", tf)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	root.add_child(title)
	var rule := ColorRect.new()
	rule.color = Color(CYAN, 0.45)
	rule.position = Vector2(82, 202)
	rule.size = Vector2(320, 1)
	root.add_child(rule)

	# the actions
	_box = VBoxContainer.new()
	_box.position = Vector2(80, 232)
	_box.add_theme_constant_override("separation", 8)
	root.add_child(_box)
	for item in [["resume", "RESUME"], ["settings", "GRAPHICS"], ["help", "CONTROLS"], ["save", "SAVE PROGRESS"], ["title", "TITLE SCREEN"], ["quit", "QUIT TO DESKTOP"]]:
		_button(_box, String(item[1]), String(item[0]))
	(_box.get_child(0) as Button).grab_focus.call_deferred()

	# quitting is one click from the list above, and the run is what is at
	# stake, so it asks. It takes the list's place rather than covering it, so
	# there is only ever one set of things to press.
	_confirm = VBoxContainer.new()
	_confirm.position = Vector2(80, 232)
	_confirm.add_theme_constant_override("separation", 8)
	_confirm.visible = false
	root.add_child(_confirm)
	var question := Label.new()
	question.text = "QUIT TO DESKTOP?"
	question.custom_minimum_size = Vector2(320, 38)
	question.add_theme_font_size_override("font_size", 19)
	question.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	_confirm.add_child(question)
	var warning := Label.new()
	warning.text = quit_note
	warning.custom_minimum_size = Vector2(360, 0)
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.add_theme_font_size_override("font_size", 12)
	warning.add_theme_color_override("font_color", Color(0.62, 0.74, 0.84))
	_confirm.add_child(warning)
	_button(_confirm, "SAVE AND QUIT", "quit_save")
	_button(_confirm, "QUIT WITHOUT SAVING", "quit")
	_button(_confirm, "CANCEL", "back")

	# the run, as facts. Six actions and no state made this a place to leave
	# from; a line saying where he is makes it a place to check.
	if where != "":
		var fact_rule := ColorRect.new()
		fact_rule.color = Color(CYAN, 0.25)
		fact_rule.position = Vector2(82, 528)
		fact_rule.size = Vector2(320, 1)
		root.add_child(fact_rule)
		var where_line := Label.new()
		where_line.text = where
		where_line.position = Vector2(80, 542)
		where_line.add_theme_font_size_override("font_size", 14)
		where_line.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0, 0.95))
		root.add_child(where_line)
	if note != "":
		var save_line := Label.new()
		save_line.text = note
		save_line.position = Vector2(80, 570)
		save_line.add_theme_font_size_override("font_size", 12)
		save_line.add_theme_color_override("font_color", Color(0.55, 0.68, 0.78))
		root.add_child(save_line)
	if cost != "":
		var cost_line := Label.new()
		cost_line.text = cost
		cost_line.position = Vector2(80, 594)
		cost_line.add_theme_font_size_override("font_size", 12)
		cost_line.add_theme_color_override("font_color", Color(0.55, 0.68, 0.78))
		root.add_child(cost_line)
	_hint = Label.new()
	_hint.text = "esc  resume"
	_hint.position = Vector2(80, 660)
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.68, 0.78))
	root.add_child(_hint)


func _button(parent: Control, text: String, action: String) -> void:
	var b := Button.new()
	b.text = "   " + text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(320, 40)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.8, 0.9, 0.95))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		var on: bool = state != "normal"
		sb.bg_color = Color(0.1, 0.34, 0.46, 0.8) if on else Color(0.03, 0.07, 0.11, 0.55)
		sb.border_color = CYAN if on else Color(CYAN, 0.3)
		sb.border_width_left = 4 if on else 2
		sb.set_border_width(SIDE_BOTTOM, 1)
		b.add_theme_stylebox_override(state, sb)
	if action == "back":
		b.pressed.connect(_show_list)
	else:
		b.pressed.connect(func() -> void: chosen.emit(action))
	parent.add_child(b)


## Put the question up: what quitting costs, and the three ways out of it.
func ask_quit() -> void:
	if _box == null or _confirm == null:
		return
	_box.visible = false
	_confirm.visible = true
	# esc does not resume the game from here, it drops the question
	if _hint != null:
		_hint.text = "esc  cancel"
	for c in _confirm.get_children():
		if c is Button:
			(c as Button).grab_focus.call_deferred()
			break


func _show_list() -> void:
	if _box == null or _confirm == null:
		return
	_confirm.visible = false
	_box.visible = true
	if _hint != null:
		_hint.text = "esc  resume"
	if _box.get_child_count() > 0:
		(_box.get_child(_box.get_child_count() - 1) as Button).grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			# esc in the question means "not this", not "back to the game"
			if _confirm != null and _confirm.visible:
				_show_list()
			else:
				chosen.emit("resume")
