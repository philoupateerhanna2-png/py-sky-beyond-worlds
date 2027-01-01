class_name PauseMenu
extends CanvasLayer
## Pause, laid over the frozen frame. The world stops; this is the only thing
## still listening, so ESC here always means "back to it".

signal chosen(action: String)

const CYAN := Color(0.38, 0.86, 1.0)

## What the game wants to say about saving, set before the menu is added.
var note := ""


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
	var box := VBoxContainer.new()
	box.position = Vector2(80, 232)
	box.add_theme_constant_override("separation", 8)
	root.add_child(box)
	for item in [["resume", "RESUME"], ["settings", "GRAPHICS"], ["help", "CONTROLS"], ["save", "SAVE PROGRESS"], ["title", "TITLE SCREEN"], ["quit", "QUIT TO DESKTOP"]]:
		var b := Button.new()
		b.text = "   " + String(item[1])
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
		var action: String = item[0]
		b.pressed.connect(func() -> void: chosen.emit(action))
		box.add_child(b)
	(box.get_child(0) as Button).grab_focus.call_deferred()
	if note != "":
		var save_line := Label.new()
		save_line.text = note
		save_line.position = Vector2(80, 630)
		save_line.add_theme_font_size_override("font_size", 12)
		save_line.add_theme_color_override("font_color", Color(0.55, 0.68, 0.78))
		root.add_child(save_line)
	var hint := Label.new()
	hint.text = "esc  resume"
	hint.position = Vector2(80, 660)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.55, 0.68, 0.78))
	root.add_child(hint)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			chosen.emit("resume")
