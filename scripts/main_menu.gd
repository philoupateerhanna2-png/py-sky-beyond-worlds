class_name MainMenu
extends CanvasLayer
## Title screen, laid over the live home world.

signal chosen(action: String)

const CYAN := Color(0.38, 0.86, 1.0)

## The row the menu opens on. Continue is the safe default whenever there is a
## run to come back to: enter must not land on the one that starts over.
var start_on_continue := false

## The quiet line at the foot of the screen: where the save is, or nothing.
var footer := ""

var _buttons: VBoxContainer


func _ready() -> void:
	layer = 22
	var root := Control.new()
	root.size = Vector2(1280, 720)
	add_child(root)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.34, 0.66])
	grad.colors = PackedColorArray([Color(0.008, 0.016, 0.035, 0.96), Color(0.008, 0.016, 0.035, 0.72), Color(0.008, 0.016, 0.035, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.size = Vector2(1280, 720)
	root.add_child(shade)
	var art := Control.new()
	art.draw.connect(func() -> void:
		art.draw_arc(Vector2(112, 130), 34, 0, TAU, 48, CYAN, 2.0, true)
		art.draw_set_transform(Vector2(112, 130), -0.4, Vector2(1.0, 0.32))
		art.draw_arc(Vector2.ZERO, 56, 0, TAU, 64, Color(CYAN, 0.8), 3.0, true)
		art.draw_set_transform(Vector2.ZERO)
		art.draw_circle(Vector2(112, 130), 14, Color(0.85, 0.96, 1.0))
		art.draw_line(Vector2(80, 318), Vector2(400, 318), Color(CYAN, 0.5), 1.0))
	root.add_child(art)
	_text(root, "PY SKY", Vector2(78, 176), 76, Color(0.95, 0.98, 1.0), 14)
	_text(root, "BEYOND WORLDS", Vector2(83, 272), 21, CYAN, 9)
	_buttons = VBoxContainer.new()
	_buttons.position = Vector2(80, 316)
	_buttons.add_theme_constant_override("separation", 8)
	root.add_child(_buttons)
	for item in [["new", "NEW EXPEDITION"], ["continue", "CONTINUE"], ["map", "STAR MAP"], ["settings", "GRAPHICS"], ["help", "CONTROLS"], ["replay", "REPLAY TEACHING"], ["quit", "QUIT"]]:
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
			sb.bg_color = Color(0.1, 0.34, 0.46, 0.8) if on else Color(0.03, 0.07, 0.11, 0.62)
			sb.border_color = CYAN if on else Color(CYAN, 0.35)
			sb.border_width_left = 4 if on else 2
			sb.set_border_width(SIDE_BOTTOM, 1)
			b.add_theme_stylebox_override(state, sb)
		var action: String = item[0]
		b.pressed.connect(func() -> void: chosen.emit(action))
		_buttons.add_child(b)
	if not start_on_continue:
		# nothing to continue yet: say so instead of offering a dead choice
		var cont := _buttons.get_child(1) as Button
		cont.disabled = true
		cont.add_theme_color_override("font_disabled_color", Color(0.42, 0.5, 0.58, 0.9))
	(_buttons.get_child(1 if start_on_continue else 0) as Button).grab_focus.call_deferred()
	if footer != "":
		_text(root, footer, Vector2(80, 676), 12, Color(0.55, 0.68, 0.78), 2)


func _text(parent: Control, s: String, at: Vector2, size: int, c: Color, spacing: int) -> void:
	var l := Label.new()
	l.text = s
	l.position = at
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.spacing_glyph = spacing
	f.variation_embolden = 0.6 if size > 40 else 0.0
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
