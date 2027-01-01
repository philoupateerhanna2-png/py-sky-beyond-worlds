class_name ObjectivesScreen
extends CanvasLayer
## The objective, on demand. One mission at a time - the same one the HUD names -
## with its progress, its reward and the hint if the player is stuck.

const CYAN := Color(0.38, 0.86, 1.0)

var missions: MissionManager

var _title: Label
var _line: Label
var _reward: Label
var _hint: Label
var _count: Label
var _last: Label
var _board: Label
var _bar: Control
var _frac := 0.0


func _ready() -> void:
	layer = 21
	visible = false
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.008, 0.016, 0.035, 0.86)
	shade.size = Vector2(1280, 720)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var card := PanelContainer.new()
	card.position = Vector2(80, 180)
	card.custom_minimum_size = Vector2(560, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.08, 0.9)
	sb.border_color = Color(CYAN, 0.4)
	sb.border_width_left = 3
	sb.set_border_width(SIDE_TOP, 1)
	sb.set_border_width(SIDE_BOTTOM, 1)
	sb.set_border_width(SIDE_RIGHT, 1)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	card.add_theme_stylebox_override("panel", sb)
	root.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	card.add_child(col)
	col.add_child(_label("OBJECTIVE", 12, Color(CYAN, 0.85), 6))
	_title = _label("", 24, Color(0.95, 0.98, 1.0), 1)
	col.add_child(_title)
	_line = _label("", 15, Color(0.78, 0.88, 0.94), 1)
	col.add_child(_line)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 12)
	_bar.draw.connect(_draw_bar)
	col.add_child(_bar)
	_reward = _label("", 13, Color(0.85, 0.78, 0.5), 1)
	_board = _label("", 14, Color(0.86, 0.93, 0.97), 1)
	_board.visible = false
	col.add_child(_board)
	col.add_child(_reward)
	_hint = _label("", 13, Color(0.55, 0.72, 0.82), 1)
	col.add_child(_hint)
	_count = _label("", 12, Color(0.5, 0.62, 0.72), 2)
	col.add_child(_count)
	# one line for what he has already done: the card should answer "where am
	# I" as well as "what now"
	_last = _label("", 12, Color(0.45, 0.58, 0.68), 1)
	col.add_child(_last)


func open(m: MissionManager) -> void:
	missions = m
	refresh()
	visible = true


func close() -> void:
	visible = false


func refresh() -> void:
	if missions == null:
		return
	_title.text = missions.title()
	_line.text = missions.objective_text()
	# nothing to show is not the same as an empty label
	_reward.text = "REWARD   " + missions.reward_text()
	_reward.visible = missions.reward_text() != ""
	_hint.text = missions.hint()
	_hint.visible = missions.hint() != ""
	_frac = missions.fraction()
	# the count has to say where he is in a chain of seven, not just how many
	# he has cleared: "objective 3 of 7" reads as a place, "2 logged" does not
	var total := MissionManager.CHAIN.size()
	if missions.done():
		_count.text = "all %d objectives cleared" % total
		# the chain is done: the card becomes the standing contract board
		if missions.contracts.is_empty():
			missions.build_contracts()
		var lines: Array[String] = []
		for c in missions.contracts:
			lines.append(missions.contract_line(c))
		_board.text = "\n".join(lines)
		_board.visible = true
		_title.text = "Standing contracts"
		_line.text = "The chain is done. These turn over on their own."
		# three contracts can pay the same item; the card sums it rather than
		# listing "1 Cell, 1 Cell" like two separate things
		var sums := {}
		for c in missions.contracts:
			for k in Dictionary(c["reward"]).keys():
				sums[String(k)] = int(sums.get(String(k), 0)) + int(c["reward"][k])
		var parts: Array[String] = []
		for k in sums.keys():
			var n := int(sums[k])
			var name := String(k).capitalize()
			parts.append("%d %s%s" % [n, name, "s" if (n > 1 and String(k) == "cell") else ""])
		_reward.text = "PAYS   " + ", ".join(parts)
		_reward.visible = true
		_hint.text = "Mine, hunt and walk: the board reads what you have already done"
		_hint.visible = true
	else:
		_board.visible = false
		_count.text = "OBJECTIVE %d OF %d" % [mini(missions.index + 1, total), total]
	if missions.last_title != "":
		_last.text = "LAST REWARD   %s  -  %s" % [missions.last_title, missions.last_reward]
		_last.visible = true
	else:
		_last.visible = false
	_bar.queue_redraw()


func _draw_bar() -> void:
	var w: float = 470.0
	_bar.draw_rect(Rect2(0, 3, w, 3), Color(0.35, 0.5, 0.6, 0.35), true)
	_bar.draw_rect(Rect2(0, 3, w * clampf(_frac, 0.0, 1.0), 3), Color(CYAN, 0.9), true)


func _label(s: String, size: int, c: Color, spacing: int) -> Label:
	var l := Label.new()
	l.text = s
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.spacing_glyph = spacing
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l
