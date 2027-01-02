class_name HUD
extends CanvasLayer
## Futuristic exploration HUD: vitals, compass, mission, planet card, hotbar
## and weapon readout, plus the out-of-play panels.

const BG := Color(0.03, 0.05, 0.08, 0.86)
const BORDER := Color(0.24, 0.66, 0.85, 0.55)
const ACCENT := Color(0.38, 0.86, 1.0)
const TEXT := Color(0.86, 0.93, 0.97)
const DIM := Color(0.55, 0.66, 0.75)

var root: Control
var title_label: Label
var sub_label: Label
var portrait: Panel
var vitals_panel: Panel
var bars := {}
var compass: Control
var compass_letters := {}
var _beacon_mark: Control
var _beacon_dist: Label
var _bc_key := ""
var _site_mark: Control
var _site_dist: Label
var _site_key := ""
var compass_dist: Label
var mission_panel: PanelContainer
var mission_title: Label
var mission_line: Label
var mission_dist: Label
var mission_fill: ColorRect
var mission_reward: Label
var banner_label: Label
var _banner_t := 0.0
var planet_card: PanelContainer
var planet_thumb: TextureRect
var planet_name: Label
var planet_class: Label
var planet_temp: Label
var planet_atmo: Label
var planet_hazard: Label
var planet_time: Label
var moon_layer: MoonLayer
var explore_fill: Panel
var explore_label: Label
var hotbar: HBoxContainer
var weapon_panel: Panel
var ship_panel: Panel
var ship_shield_fill: ColorRect
var ship_hull_fill: ColorRect
var death_note: Label
var flight_panel: Panel
var flight_throttle_fill: ColorRect
var flight_shield_value: Label
var flight_gear_value: Label
var ship_target: Label
# One timing language for every animated thing on this screen: short, small,
# no bounce, so the whole interface feels made by one hand.
const ANIM_IN := 0.26
const ANIM_OUT := 0.30
const ANIM_SLIDE := 10.0

var cue_key: Label
var cue_text: Label
var cue_hint: Label
var _cue_hold := -1.0
var weapon_name: Label
var weapon_ammo: Label
var weapon_mode: Label
var prompt_label: Label
var mode_label: Label
var mode_keys: Label
var toast_label: Label
var debug_label: Label
var crosshair: Control
var mine_bar: ColorRect
var mine_bar_bg: ColorRect
var hurt: ColorRect
var hit_marker: Control
var reload_bar: ColorRect
var reload_bg: ColorRect
var reload_label: Label
var death_overlay: ColorRect
var death_foot: Label
var death_label: Label
var _hit_t := 0.0
var _hit_lethal := false
var _damage_ring: Array = []
var inventory_panel: PanelContainer
var inventory_box: VBoxContainer
var craft_panel: PanelContainer
var craft_box: VBoxContainer
var upgrade_panel: PanelContainer
var upgrade_box: VBoxContainer
var map_panel: PanelContainer
var map_box: VBoxContainer
var settings_panel: PanelContainer
var settings_box: VBoxContainer
var help_panel: PanelContainer
var help_box: VBoxContainer

var player: Player
var inventory: Inventory
var world: World
var _toast_time := 0.0
var _hurt_time := 0.0
var _last_hp := 100.0
var _slot_icons: Array[HudArt] = []
var _slot_counts: Array[Label] = []


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hurt = ColorRect.new()
	hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt.color = Color(0.6, 0.05, 0.05, 0.0)
	hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hurt)

	_build_vitals()
	_build_compass()
	_build_mission()
	_build_planet_card()
	_build_hotbar()
	_build_weapon()
	_build_ship_panel()
	_build_flight_panel()
	_build_tutorial()
	_build_center()
	_build_panels()

	toast_label = _label("", 17, Color(0.75, 0.95, 1.0))
	# The toast used to sit at 462, which is inside the teaching band: the opening
	# toast "Earth - first footing" landed straight through the first guide line,
	# so two sentences were printed over each other on the very first screen. It
	# now sits above the guide, clear of the key and the line at 482 and 508.
	toast_label.position = Vector2(0, 430)
	toast_label.size = Vector2(1280, 24)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)

	debug_label = _label("", 13, Color(0.7, 0.9, 0.75, 0.85))
	debug_label.position = Vector2(900, 118)
	debug_label.size = Vector2(360, 120)
	debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	debug_label.visible = false
	root.add_child(debug_label)
	moon_layer = MoonLayer.new()
	moon_layer.name = "Moons"
	root.add_child(moon_layer)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _style(alpha: float = 0.86, radius: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.set_content_margin_all(13)
	sb.bg_color = Color(BG.r, BG.g, BG.b, alpha)
	sb.border_color = Color(BORDER.r, BORDER.g, BORDER.b, 0.5)
	sb.set_border_width_all(1)
	# a brighter top edge so panels read as lit plates, not flat rectangles
	sb.border_width_top = 2
	sb.border_color = Color(BORDER.r, BORDER.g, BORDER.b, 0.5)
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _frame(pos: Vector2, size: Vector2) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _style())
	p.position = pos
	p.size = size
	p.custom_minimum_size = size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	p.add_child(HudArt.make("brackets", ACCENT, size))
	return p


func _build_vitals() -> void:
	var box := _frame(Vector2(20, 16), Vector2(370, 96))
	vitals_panel = box
	portrait = Panel.new()
	var psb := _style(0.9, 8)
	psb.border_color = ACCENT
	psb.set_border_width_all(1)
	portrait.add_theme_stylebox_override("panel", psb)
	portrait.position = Vector2(10, 10)
	portrait.size = Vector2(76, 76)
	box.add_child(portrait)

	portrait.add_child(HudArt.make("portrait", ACCENT, Vector2(72, 72)))
	portrait.get_child(0).position = Vector2(2, 2)
	var rows := [
		["health", "HEALTH", Color(0.88, 0.25, 0.28)],
		["shield", "SHIELD", Color(0.35, 0.85, 1.0)],
		["oxygen", "OXYGEN", Color(0.4, 0.6, 1.0)],
		["fuel", "JETPACK", Color(0.98, 0.82, 0.3)],
	]
	var icons := {"health": "heart", "shield": "shield", "oxygen": "oxygen", "fuel": "fuel"}
	var y := 12
	for r in rows:
		var ic := HudArt.make(icons[r[0]], r[2], Vector2(13, 13))
		ic.position = Vector2(97, y - 2)
		box.add_child(ic)
		var l := _label(String(r[1]), 10, DIM)
		l.position = Vector2(116, y - 2)
		l.size = Vector2(70, 14)
		box.add_child(l)
		var track := Panel.new()
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
		tsb.set_corner_radius_all(4)
		track.add_theme_stylebox_override("panel", tsb)
		track.position = Vector2(168, y)
		track.size = Vector2(188, 10)
		box.add_child(track)
		var fill := Panel.new()
		var fsb := StyleBoxFlat.new()
		fsb.bg_color = r[2]
		fsb.set_corner_radius_all(3)
		fill.add_theme_stylebox_override("panel", fsb)
		fill.position = Vector2(1, 1)
		fill.size = Vector2(186, 8)
		track.add_child(fill)
		# lit top edge so the bar reads as a glass tube, not a flat block
		var shine := Panel.new()
		var ssb := StyleBoxFlat.new()
		ssb.bg_color = Color(1, 1, 1, 0.22)
		ssb.set_corner_radius_all(2)
		shine.add_theme_stylebox_override("panel", ssb)
		shine.position = Vector2(0, 0)
		shine.size = Vector2(186, 3)
		shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_child(shine)
		bars[String(r[0])] = fill
		y += 21


func _build_compass() -> void:
	compass = Control.new()
	compass.position = Vector2(390, 10)
	compass.size = Vector2(500, 54)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(compass)
	var strip := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.08, 0.55)
	sb.border_color = BORDER
	sb.border_width_bottom = 1
	sb.border_width_top = 1
	strip.add_theme_stylebox_override("panel", sb)
	strip.position = Vector2(0, 6)
	strip.size = Vector2(500, 26)
	compass.add_child(strip)
	for a in [["N", 0.0], ["E", 90.0], ["S", 180.0], ["W", 270.0]]:
		var l := _label(String(a[0]), 14, TEXT)
		l.size = Vector2(24, 20)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = Vector2(238, 9)
		compass.add_child(l)
		compass_letters[float(a[1])] = l
	for k in 41:
		var tick := ColorRect.new()
		tick.color = Color(0.6, 0.8, 0.9, 0.35)
		tick.position = Vector2(10 + k * 12, 26)
		tick.size = Vector2(1, 5 if k % 5 == 0 else 3)
		compass.add_child(tick)
	_beacon_mark = HudArt.make("diamond", Color(0.55, 0.95, 1.0), Vector2(13, 13))
	_beacon_mark.position = Vector2(244, 32)
	_beacon_mark.visible = false
	compass.add_child(_beacon_mark)
	_beacon_dist = _label("", 10, Color(0.55, 0.95, 1.0))
	_beacon_dist.size = Vector2(90, 14)
	_beacon_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_beacon_dist.visible = false
	compass.add_child(_beacon_dist)
	_site_mark = HudArt.make("diamond", Color(0.98, 0.78, 0.35), Vector2(10, 10))
	_site_mark.position = Vector2(246, 46)
	_site_mark.visible = false
	compass.add_child(_site_mark)
	_site_dist = _label("", 10, Color(0.98, 0.82, 0.45))
	_site_dist.size = Vector2(90, 14)
	_site_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_site_dist.visible = false
	compass.add_child(_site_dist)
	var marker := HudArt.make("diamond", ACCENT, Vector2(18, 18))
	marker.position = Vector2(241, -5)
	compass.add_child(marker)
	compass_dist = _label("0 m", 13, TEXT)
	compass_dist.position = Vector2(0, 34)
	compass_dist.size = Vector2(500, 18)
	compass_dist.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass.add_child(compass_dist)


func _build_mission() -> void:
	mission_panel = PanelContainer.new()
	mission_panel.add_theme_stylebox_override("panel", _style())
	mission_panel.position = Vector2(930, 16)
	mission_panel.custom_minimum_size = Vector2(330, 120)
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(mission_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	mission_panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	vb.add_child(head)
	head.add_child(HudArt.make("diamond", Color(0.98, 0.78, 0.25), Vector2(14, 14)))
	var tag := _label("MAIN MISSION", 10, Color(0.98, 0.82, 0.35))
	head.add_child(tag)
	mission_title = _label("Explore the Unknown", 15, TEXT)
	vb.add_child(mission_title)
	var obj := HBoxContainer.new()
	obj.add_theme_constant_override("separation", 6)
	vb.add_child(obj)
	var box := Panel.new()
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color(0, 0, 0, 0)
	bsb.border_color = DIM
	bsb.set_border_width_all(1)
	box.add_theme_stylebox_override("panel", bsb)
	box.custom_minimum_size = Vector2(10, 10)
	obj.add_child(box)
	mission_line = _label("Visit the Signal Beacon", 12, Color(0.8, 0.88, 0.94))
	obj.add_child(mission_line)
	mission_dist = _label("", 11, DIM)
	vb.add_child(mission_dist)
	var track := Panel.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
	msb.set_corner_radius_all(3)
	track.add_theme_stylebox_override("panel", msb)
	track.custom_minimum_size = Vector2(306, 6)
	vb.add_child(track)
	mission_fill = ColorRect.new()
	mission_fill.color = Color(0.98, 0.78, 0.25)
	mission_fill.position = Vector2(1, 1)
	mission_fill.size = Vector2(0, 4)
	track.add_child(mission_fill)
	mission_reward = _label("", 10, Color(0.98, 0.82, 0.35))
	vb.add_child(mission_reward)


func _build_planet_card() -> void:
	planet_card = PanelContainer.new()
	planet_card.add_theme_stylebox_override("panel", _style())
	planet_card.position = Vector2(20, 456)
	planet_card.custom_minimum_size = Vector2(330, 180)
	planet_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(planet_card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	planet_card.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	planet_thumb = TextureRect.new()
	planet_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	planet_thumb.custom_minimum_size = Vector2(56, 56)
	top.add_child(planet_thumb)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	top.add_child(names)
	planet_name = _label("PLANET", 17, TEXT)
	names.add_child(planet_name)
	planet_class = _label("Terrestrial", 11, DIM)
	names.add_child(planet_class)
	planet_temp = _label("Temp: 18 C", 11, Color(0.8, 0.88, 0.94))
	var row_temp := HBoxContainer.new()
	row_temp.add_theme_constant_override("separation", 7)
	row_temp.add_child(HudArt.make("temp", Color(0.45, 0.85, 1.0), Vector2(13, 13)))
	row_temp.add_child(planet_temp)
	vb.add_child(row_temp)
	planet_atmo = _label("Atmosphere: Breathable", 11, Color(0.8, 0.88, 0.94))
	var row_cloud := HBoxContainer.new()
	row_cloud.add_theme_constant_override("separation", 7)
	row_cloud.add_child(HudArt.make("cloud", Color(0.45, 0.85, 1.0), Vector2(13, 13)))
	row_cloud.add_child(planet_atmo)
	vb.add_child(row_cloud)
	planet_time = _label("Local time", 11, Color(0.72, 0.82, 0.92))
	var row_clock := HBoxContainer.new()
	row_clock.add_theme_constant_override("separation", 7)
	row_clock.add_child(HudArt.make("diamond", Color(0.72, 0.86, 1.0), Vector2(11, 11)))
	row_clock.add_child(planet_time)
	vb.add_child(row_clock)
	planet_hazard = _label("Hazard: Low", 11, Color(0.85, 0.75, 0.45))
	var row_warning := HBoxContainer.new()
	row_warning.add_theme_constant_override("separation", 7)
	row_warning.add_child(HudArt.make("warning", Color(0.98, 0.78, 0.25), Vector2(13, 13)))
	row_warning.add_child(planet_hazard)
	vb.add_child(row_warning)
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 8)
	vb.add_child(bar_row)
	var expl := _label("Surveyed", 10, DIM)
	bar_row.add_child(expl)
	var track := Panel.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
	rsb.set_corner_radius_all(3)
	track.add_theme_stylebox_override("panel", rsb)
	track.custom_minimum_size = Vector2(150, 8)
	bar_row.add_child(track)
	var etrack := Panel.new()
	var esb := StyleBoxFlat.new()
	esb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
	esb.set_corner_radius_all(3)
	etrack.add_theme_stylebox_override("panel", esb)
	etrack.custom_minimum_size = Vector2(96, 8)
	bar_row.add_child(etrack)
	explore_fill = Panel.new()
	var efsb := StyleBoxFlat.new()
	efsb.bg_color = ACCENT
	efsb.set_corner_radius_all(3)
	explore_fill.add_theme_stylebox_override("panel", efsb)
	explore_fill.position = Vector2(1, 1)
	explore_fill.size = Vector2(60, 6)
	etrack.add_child(explore_fill)
	explore_label = _label("0%", 10, DIM)
	bar_row.add_child(explore_label)


func _build_hotbar() -> void:
	hotbar = HBoxContainer.new()
	hotbar.position = Vector2(20, 662)
	hotbar.add_theme_constant_override("separation", 6)
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar)
	for i in 6:
		var slot := Panel.new()
		var sb := _style(0.42, 4)
		sb.border_color = Color(0.3, 0.4, 0.48, 0.45)
		slot.add_theme_stylebox_override("panel", sb)
		slot.custom_minimum_size = Vector2(38, 38)
		hotbar.add_child(slot)
		var num := _label(str(i + 1), 9, DIM)
		num.position = Vector2(4, 2)
		slot.add_child(num)
		var kinds := ["rifle", "drill", "ferrite", "carbon", "sodium", "cell"]
		var icon := HudArt.make(kinds[i], Color(0.82, 0.9, 0.96), Vector2(36, 36))
		icon.position = Vector2(9, 10)
		slot.add_child(icon)
		var count := _label("", 10, TEXT)
		count.position = Vector2(30, 38)
		slot.add_child(count)
		_slot_icons.append(icon)
		_slot_counts.append(count)


func _build_weapon() -> void:
	var p := _frame(Vector2(1046, 640), Vector2(214, 64))
	weapon_panel = p
	weapon_name = _label("ARC BLASTER", 10, Color(TEXT.r, TEXT.g, TEXT.b, 0.8))
	weapon_name.position = Vector2(12, 8)
	p.add_child(weapon_name)
	weapon_ammo = _label("24 / 24", 22, TEXT)
	weapon_ammo.position = Vector2(12, 22)
	p.add_child(weapon_ammo)
	weapon_mode = _label("AUTO", 9, DIM)
	weapon_mode.position = Vector2(168, 44)
	p.add_child(weapon_mode)
	var gun := HudArt.make("rifle", Color(0.82, 0.9, 0.96, 0.85), Vector2(62, 38))
	gun.position = Vector2(134, 8)
	p.add_child(gun)


func _build_tutorial() -> void:
	# The guide card is gone. A moment is one line that shows up when it
	# matters and leaves when he has done the thing. No counter, no box.
	cue_key = _label("", 15, Color(1.0, 0.86, 0.45))
	cue_key.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.9))
	cue_key.add_theme_constant_override("outline_size", 5)
	cue_key.position = Vector2(0, 482)
	cue_key.size = Vector2(1280, 22)
	cue_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue_key.visible = false
	# the key sits on its own plate too: it was the smallest thing on screen and
	# it landed on the suit, so the one word he has to read was the hardest one
	var key_bg := StyleBoxFlat.new()
	key_bg.bg_color = Color(0.02, 0.04, 0.06, 0.55)
	key_bg.content_margin_left = 8.0
	key_bg.content_margin_right = 8.0
	key_bg.content_margin_top = 1.0
	key_bg.content_margin_bottom = 2.0
	key_bg.corner_radius_top_left = 4
	key_bg.corner_radius_top_right = 4
	key_bg.corner_radius_bottom_left = 4
	key_bg.corner_radius_bottom_right = 4
	cue_key.add_theme_stylebox_override("normal", key_bg)
	root.add_child(cue_key)
	cue_text = _label("", 19, Color(1, 0.97, 0.92))
	# a soft dark edge keeps the line readable over grass, sky or hull
	cue_text.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.85))
	cue_text.add_theme_constant_override("outline_size", 5)
	cue_text.position = Vector2(0, 508)
	cue_text.size = Vector2(1280, 28)
	cue_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue_text.visible = false
	var cue_bg := StyleBoxFlat.new()
	cue_bg.bg_color = Color(0.02, 0.04, 0.06, 0.55)
	cue_bg.content_margin_left = 10.0
	cue_bg.content_margin_right = 10.0
	cue_bg.content_margin_top = 2.0
	cue_bg.content_margin_bottom = 3.0
	cue_bg.corner_radius_top_left = 4
	cue_bg.corner_radius_top_right = 4
	cue_bg.corner_radius_bottom_left = 4
	cue_bg.corner_radius_bottom_right = 4
	cue_text.add_theme_stylebox_override("normal", cue_bg)
	root.add_child(cue_text)
	cue_hint = _label("", 11, Color(0.82, 0.88, 0.94, 0.55))
	cue_hint.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.7))
	cue_hint.add_theme_constant_override("outline_size", 4)
	cue_hint.position = Vector2(0, 540)
	cue_hint.size = Vector2(1280, 16)
	cue_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue_hint.visible = false
	root.add_child(cue_hint)


func show_tutorial(_index: int, _title: String, key: String, body: String, _total: int) -> void:
	if cue_text == null:
		return
	cue_key.text = key
	# the plate hugs the key instead of spanning the screen
	var kf := cue_key.get_theme_font("font")
	var kfs := cue_key.get_theme_font_size("font_size")
	var kw := kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x + 18.0
	cue_key.size = Vector2(kw, 22.0)
	cue_key.position.x = (1280.0 - kw) * 0.5
	cue_text.text = body
	# the plate behind the line hugs the words instead of spanning the screen,
	# so it reads as a label and not as a black band across the world
	var f := cue_text.get_theme_font("font")
	var fs := cue_text.get_theme_font_size("font_size")
	var w := f.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 26.0
	cue_text.size = Vector2(w, 30.0)
	cue_text.position.x = (1280.0 - w) * 0.5
	# said once, on the first moment, and never again
	cue_hint.text = "BACKSPACE skips the teaching"
	cue_hint.visible = _index == 0
	cue_hint.modulate.a = 0.0 if _index == 0 else 0.0
	cue_key.visible = key != ""
	cue_text.visible = true
	for l in [cue_key, cue_text]:
		l.modulate.a = 0.0
		l.position.y = l.get_meta("home_y", l.position.y) if l.has_meta("home_y") else l.position.y
		l.set_meta("home_y", l.position.y)
		l.position.y += ANIM_SLIDE
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(cue_key, "modulate:a", 1.0, ANIM_IN)
	tw.tween_property(cue_text, "modulate:a", 1.0, ANIM_IN)
	tw.tween_property(cue_key, "position:y", cue_key.position.y - ANIM_SLIDE, ANIM_IN)
	tw.tween_property(cue_text, "position:y", cue_text.position.y - ANIM_SLIDE, ANIM_IN)
	if cue_hint.visible:
		tw.tween_property(cue_hint, "modulate:a", 1.0, ANIM_IN)


## Clear the cue only if it is still the one that was asked about: a moment
## that has moved on must not be wiped by an older one's timer.
func hide_cue_if(text: String) -> void:
	if cue_text != null and cue_text.text == text:
		hide_tutorial()


## One line in the world, held for a moment and then gone. The same voice the
## teaching uses, for the moments the game changes what it is asking of him.
func say_once(text: String, key: String = "", hold := 5.0) -> void:
	if cue_text == null or text == "":
		return
	show_tutorial(-1, "", key, text, 0)
	cue_hint.visible = false
	_cue_hold = hold


func hide_tutorial() -> void:
	if cue_text == null:
		return
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(cue_text, "modulate:a", 0.0, ANIM_OUT)
	tw.tween_property(cue_key, "modulate:a", 0.0, ANIM_OUT)
	tw.tween_property(cue_hint, "modulate:a", 0.0, ANIM_OUT)
	tw.tween_property(cue_text, "position:y", cue_text.position.y + ANIM_SLIDE * 0.6, ANIM_OUT)
	tw.tween_property(cue_key, "position:y", cue_key.position.y + ANIM_SLIDE * 0.6, ANIM_OUT)
	tw.chain().tween_callback(func() -> void:
		cue_text.visible = false
		cue_key.visible = false)


func _build_ship_panel() -> void:
	ship_panel = Panel.new()
	ship_panel.add_theme_stylebox_override("panel", _style(0.9, 6))
	ship_panel.position = Vector2(980, 566)
	ship_panel.size = Vector2(280, 138)
	ship_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ship_panel.visible = false
	root.add_child(ship_panel)
	ship_panel.add_child(HudArt.make("brackets", ACCENT, Vector2(280, 138)))
	var vb := VBoxContainer.new()
	vb.position = Vector2(12, 10)
	vb.size = Vector2(256, 118)
	vb.add_theme_constant_override("separation", 5)
	ship_panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(HudArt.make("shield", ACCENT, Vector2(14, 14)))
	head.add_child(_label("EXPLORER", 13, TEXT))
	var rows := [["SHIP SHIELD", Color(0.35, 0.85, 1.0)], ["HULL", Color(0.9, 0.55, 0.3)]]
	var fills: Array[ColorRect] = []
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vb.add_child(row)
		row.add_child(_label(String(r[0]), 10, DIM))
		var track := Panel.new()
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
		tsb.set_corner_radius_all(3)
		track.add_theme_stylebox_override("panel", tsb)
		track.custom_minimum_size = Vector2(150, 9)
		row.add_child(track)
		var fill := ColorRect.new()
		fill.color = r[1]
		fill.position = Vector2(1, 1)
		fill.size = Vector2(148, 7)
		track.add_child(fill)
		fills.append(fill)
	ship_shield_fill = fills[0]
	ship_hull_fill = fills[1]
	ship_target = _label("", 11, Color(0.8, 0.9, 0.96))
	vb.add_child(ship_target)


## In the air the seat answers three questions: how open the throttle is,
## whether the legs are down, and whether the shield is up. The key legend that
## used to sit under the mode word lives on the Controls screen, where it
## already was.
func _build_flight_panel() -> void:
	flight_panel = Panel.new()
	flight_panel.add_theme_stylebox_override("panel", _style(0.9, 6))
	flight_panel.position = Vector2(22, 500)
	flight_panel.size = Vector2(300, 100)
	flight_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight_panel.visible = false
	root.add_child(flight_panel)
	flight_panel.add_child(HudArt.make("brackets", ACCENT, Vector2(300, 100)))
	var vb := VBoxContainer.new()
	vb.position = Vector2(12, 10)
	vb.size = Vector2(276, 80)
	vb.add_theme_constant_override("separation", 8)
	flight_panel.add_child(vb)
	flight_throttle_fill = _flight_bar(vb, "THROTTLE", Color(0.5, 0.92, 0.7))
	flight_gear_value = _flight_row(vb, "GEAR")
	flight_shield_value = _flight_row(vb, "SHIELDS")


## One labelled bar in the flight panel; the fill is what moves.
func _flight_bar(parent: Control, name: String, color: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var l := _label(name, 10, DIM)
	l.custom_minimum_size = Vector2(66, 0)
	row.add_child(l)
	var track := Panel.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.1, 0.14, 0.18, 0.9)
	tsb.set_corner_radius_all(3)
	track.add_theme_stylebox_override("panel", tsb)
	track.custom_minimum_size = Vector2(150, 9)
	row.add_child(track)
	var fill := ColorRect.new()
	fill.color = color
	fill.position = Vector2(1, 1)
	fill.size = Vector2(148, 7)
	track.add_child(fill)
	return fill


## One labelled word in the flight panel: a state, not a key.
func _flight_row(parent: Control, name: String) -> Label:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var l := _label(name, 10, DIM)
	l.custom_minimum_size = Vector2(66, 0)
	row.add_child(l)
	var v := _label("", 11, TEXT)
	row.add_child(v)
	return v


## Called every frame while he is in the seat.
func set_flight_state(on: bool, throttle: float = 0.0, gear_down: bool = true, shields_up: bool = true) -> void:
	if flight_panel == null:
		return
	flight_panel.visible = on
	if not on:
		return
	flight_throttle_fill.size.x = 148.0 * clampf(throttle, 0.0, 1.0)
	flight_gear_value.text = "DOWN" if gear_down else "UP"
	flight_gear_value.add_theme_color_override("font_color", DIM if gear_down else ACCENT)
	flight_shield_value.text = "UP" if shields_up else "DOWN"
	flight_shield_value.add_theme_color_override("font_color", ACCENT if shields_up else Color(0.95, 0.6, 0.45))


func set_space_mode(on: bool) -> void:
	ship_panel.visible = on
	if flight_panel != null and on:
		flight_panel.visible = false
	weapon_panel.visible = not on
	planet_card.visible = not on
	hotbar.visible = not on
	vitals_panel.visible = not on
	compass.visible = not on
	mission_panel.visible = not on
	crosshair.visible = not on


## Flying in the air: the cockpit has its own instruments. The suit vitals, the
## planet card, the satchel strip, the rifle and the crosshair are all things he
## cannot act on from the seat, and they bury the altitude reading he does need.
## Space hides more than this, because there the target bracket replaces the
## compass; in the air the compass is the instrument.
func set_cockpit_mode(on: bool) -> void:
	vitals_panel.visible = not on
	planet_card.visible = not on
	hotbar.visible = not on
	weapon_panel.visible = not on
	crosshair.visible = not on
	mission_panel.visible = not on
	compass.visible = true
	ship_panel.visible = false
	if flight_panel != null and not on:
		flight_panel.visible = false


## Touch layout: the stick needs the bottom-left corner, and the planet card is
## the one panel there that only reports. It steps aside on a phone.
func set_touch_layout(on: bool) -> void:
	if planet_card != null:
		planet_card.visible = not on


func set_ship_status(shield: float, shield_max: float, hull: float, hull_max: float, target_m: float) -> void:
	if ship_shield_fill == null:
		return
	ship_shield_fill.size.x = 148.0 * clampf(shield / maxf(shield_max, 0.01), 0.0, 1.0)
	ship_hull_fill.size.x = 148.0 * clampf(hull / maxf(hull_max, 0.01), 0.0, 1.0)
	var tk := "DESTINATION  %.1f km" % (target_m / 1000.0)
	if tk != ship_target.text:
		ship_target.text = tk


func _build_center() -> void:
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	var dot := ColorRect.new()
	dot.color = Color(1, 1, 1, 0.85)
	dot.size = Vector2(3, 3)
	dot.position = Vector2(-1.5, -1.5)
	crosshair.add_child(dot)
	for d in [Vector2(-10, -1), Vector2(7, -1), Vector2(-1, -10), Vector2(-1, 7)]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.45)
		tick.size = Vector2(4, 2) if d.y == -1 else Vector2(2, 4)
		tick.position = d
		crosshair.add_child(tick)

	mine_bar_bg = ColorRect.new()
	mine_bar_bg.color = Color(0.05, 0.08, 0.12, 0.75)
	mine_bar_bg.size = Vector2(150, 5)
	mine_bar_bg.position = Vector2(-75, 22)
	mine_bar_bg.visible = false
	crosshair.add_child(mine_bar_bg)
	mine_bar = ColorRect.new()
	mine_bar.color = ACCENT
	mine_bar.size = Vector2(0, 5)
	mine_bar_bg.add_child(mine_bar)

	# hit marker: four diagonal ticks that flash on a confirmed hit
	hit_marker = Control.new()
	hit_marker.set_anchors_preset(Control.PRESET_CENTER)
	hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hit_marker.modulate.a = 0.0
	root.add_child(hit_marker)
	for d in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.95)
		tick.size = Vector2(11, 2.5)
		tick.pivot_offset = Vector2(5.5, 1.25)
		tick.rotation = d.angle()
		tick.position = d * 13.0 - Vector2(5.5, 1.25) + (Vector2(-1, -1) if false else Vector2.ZERO)
		hit_marker.add_child(tick)
		tick.set_meta("dir", d)

	reload_bg = ColorRect.new()
	reload_bg.color = Color(0.05, 0.08, 0.12, 0.8)
	reload_bg.size = Vector2(90, 4)
	reload_bg.position = Vector2(-45, 40)
	reload_bg.visible = false
	crosshair.add_child(reload_bg)
	reload_bar = ColorRect.new()
	reload_bar.color = Color(1.0, 0.78, 0.35)
	reload_bar.size = Vector2(0, 4)
	reload_bg.add_child(reload_bar)
	reload_label = _label("RELOADING", 11, Color(1.0, 0.82, 0.5))
	reload_label.position = Vector2(-45, 48)
	reload_label.size = Vector2(90, 16)
	reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reload_label.visible = false
	crosshair.add_child(reload_label)

	death_overlay = ColorRect.new()
	death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_overlay.color = Color(0.08, 0.0, 0.0, 0.0)
	death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(death_overlay)
	death_label = _label("", 34, Color(1.0, 0.82, 0.8))
	death_label.position = Vector2(0, 330)
	death_label.size = Vector2(1280, 60)
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_note = _label("", 15, Color(0.88, 0.9, 0.92, 0.9))
	death_note.position = Vector2(0, 384)
	death_note.size = Vector2(1280, 24)
	death_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# same place and weight as the pause screen's "esc resume", so the game has
	# one corner where it says how to leave a screen
	death_foot = _label("", 12, Color(0.78, 0.86, 0.94))
	death_foot.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.06, 0.8))
	death_foot.add_theme_constant_override("outline_size", 3)
	death_foot.position = Vector2(80, 660)
	death_foot.size = Vector2(400, 20)
	death_foot.visible = false
	death_overlay.add_child(death_note)
	death_overlay.add_child(death_label)
	death_overlay.add_child(death_foot)

	banner_label = _label("", 26, Color(1.0, 0.86, 0.4))
	banner_label.position = Vector2(0, 250)
	banner_label.size = Vector2(1280, 40)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_label.modulate.a = 0.0
	root.add_child(banner_label)

	prompt_label = _label("", 15, Color(1, 0.95, 0.8))
	prompt_label.position = Vector2(0, 676)
	prompt_label.size = Vector2(1280, 22)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(prompt_label)
	# which control context he is in, and the keys that matter in it
	# small and quiet in a corner, but readable: it is the one line that says
	# where he is, and at 0.6 alpha it was a grey smudge
	mode_label = _label("", 12, Color(0.78, 0.96, 1.0, 0.85))
	mode_label.position = Vector2(22, 132)
	mode_label.size = Vector2(220, 16)
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	mode_label.visible = false
	root.add_child(mode_label)
	mode_keys = _label("", 12, Color(0.88, 0.93, 0.97, 0.82))
	mode_keys.position = Vector2(0, 676)
	mode_keys.size = Vector2(1280, 18)
	mode_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_keys.visible = false
	root.add_child(mode_keys)


func _panel(title: String, w: int, h: int, pos: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(0.93, 8))
	# height comes from the content: a fixed height left the fabricator with
	# half its box empty
	p.custom_minimum_size = Vector2(w, h if h > 0 else 0)
	p.position = pos
	p.visible = false
	root.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 7)
	p.add_child(vb)
	var head := _label(title, 15, ACCENT)
	var hf := FontVariation.new()
	hf.base_font = ThemeDB.fallback_font
	hf.spacing_glyph = 3
	head.add_theme_font_override("font", hf)
	vb.add_child(head)
	var rule := ColorRect.new()
	rule.color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 4)
	vb.add_child(body)
	p.set_meta("body", body)
	return p


func _build_panels() -> void:
	inventory_panel = _panel("SATCHEL", 300, 340, Vector2(940, 150))
	inventory_box = inventory_panel.get_meta("body")
	craft_panel = _panel("FABRICATOR", 380, 0, Vector2(60, 150))
	craft_box = craft_panel.get_meta("body")
	upgrade_panel = _panel("SUIT UPGRADES", 420, 0, Vector2(60, 150))
	upgrade_box = upgrade_panel.get_meta("body")
	map_panel = _panel("ORBITAL CHART", 420, 260, Vector2(430, 150))
	map_box = map_panel.get_meta("body")
	settings_panel = _panel("GRAPHICS", 340, 0, Vector2(470, 170))
	settings_box = settings_panel.get_meta("body")
	# wide enough for two columns: the whole map has to be readable on one
	# screen, not a list that runs off the bottom of it
	help_panel = _panel("CONTROLS", 720, 0, Vector2(60, 120))
	help_box = help_panel.get_meta("body")
	# The key map lives here now, split by the context he is actually in.
	var controls := [
		["ON FOOT", ""],
		["WASD", "move"], ["SHIFT", "run"], ["SPACE", "jump, hold to jetpack"],
		["MOUSE / ARROWS", "look"], ["LEFT CLICK", "arc blaster"],
		["HOLD E", "gather a deposit"], ["I", "satchel"], ["C", "fabricator"],
		["U", "suit upgrades"],
		["SHIP - GROUND", ""],
		["W / S", "throttle and taxi"], ["A / D", "nose wheel"],
		["SPACE", "brake"], ["SHIFT", "takeoff thrust"],
		["G", "gear"], ["L", "lights"], ["T", "engine mode"],
		["X", "shields"], ["V", "arm weapons"], ["F", "out of the ship"],
		["SHIP - ATMOSPHERE", ""],
		["W / S", "throttle"], ["MOUSE", "pitch and yaw"], ["A / D", "roll"],
		["Q / E", "rudder"], ["SPACE / CTRL", "climb, descend"], ["SHIFT", "boost"],
		["HOLD ALT", "look around"],
		["SHIP - SPACE", ""],
		["Q / E", "strafe"], ["SPACE / CTRL", "thrust up, down"],
		["SHIFT", "afterburner"], ["Z", "inertial dampers"],
		["TAB", "target"], ["LEFT CLICK", "fire"],
		["ANYWHERE", ""],
		["M", "orbital chart"], ["P", "graphics"], ["H", "this screen"],
		["BACKSPACE", "end the teaching"], ["F5 / F9", "save, load"], ["ESC", "menu"],
		["WHAT THE SUIT DOES", ""],
		["OXYGEN", "about 8 minutes, refilled beside the ship"],
		["IN VACUUM", "sound reaches him through the hull"],
		["ORBIT VIEW", "not to scale, the globe is drawn to fit"],
	]
	# two columns, contexts in reading order, nothing below the fold
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	help_box.add_child(cols)
	var col_a := VBoxContainer.new()
	col_a.add_theme_constant_override("separation", 2)
	col_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col_b := VBoxContainer.new()
	col_b.add_theme_constant_override("separation", 2)
	col_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(col_a)
	cols.add_child(col_b)
	var section := 0
	var target: VBoxContainer = col_a
	for pair in controls:
		var key := String(pair[0])
		var act := String(pair[1])
		if act == "":
			# the context names the place; the rows under it are the keys there
			section += 1
			if section == 3:
				target = col_b
			if section > 1:
				var air := Control.new()
				air.custom_minimum_size = Vector2(0, 12)
				target.add_child(air)
			var head := _label(key, 12, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.95))
			var hf := FontVariation.new()
			hf.base_font = ThemeDB.fallback_font
			hf.spacing_glyph = 2
			head.add_theme_font_override("font", hf)
			target.add_child(head)
			continue
		target.add_child(_key_row(key, act))
	var close_hint := _label("H or ESC to close", 11, Color(0.5, 0.62, 0.72))
	close_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help_box.add_child(close_hint)


## One line of the key map: the key, then what it does. No number in front of
## it - a number there reads as a list position, not a key he can press.
func _key_row(key: String, act: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var k := _label(key, 13, Color(0.94, 0.98, 1.0))
	k.custom_minimum_size = Vector2(116, 0)
	hb.add_child(k)
	var a := _label(act, 13, Color(0.62, 0.72, 0.8))
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(a)
	return hb


## One list row: number chip, name, hint line and a right-hand status string.
## Rows stripe and highlight so a list of recipes reads as a list.
func _row(parent: VBoxContainer, n: int, title: String, hint: String, right: String, good: bool) -> PanelContainer:
	var row := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	var stripe: bool = n % 2 == 0
	sb.bg_color = Color(0.11, 0.17, 0.22, 0.55) if stripe else Color(0.07, 0.12, 0.16, 0.55)
	sb.set_corner_radius_all(4)
	sb.border_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.35 if good else 0.12)
	sb.border_width_left = 3 if good else 1
	sb.set_content_margin_all(6)
	sb.content_margin_left = 9
	row.add_theme_stylebox_override("panel", sb)
	parent.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 9)
	row.add_child(hb)
	var chip := _label(str(n), 13, ACCENT if good else Color(0.45, 0.55, 0.62))
	chip.custom_minimum_size = Vector2(14, 0)
	hb.add_child(chip)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(col)
	col.add_child(_label(title, 14, Color(0.94, 0.98, 1.0) if good else Color(0.72, 0.78, 0.84)))
	col.add_child(_label(hint, 11, Color(0.55, 0.68, 0.78)))
	if right != "":
		var r := _label(right, 12, Color(0.98, 0.84, 0.4) if good else Color(0.58, 0.62, 0.6))
		r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(r)
	return row


func _add_line(parent: VBoxContainer, text: String, color: Color) -> Label:
	var l := _label(text, 13, color)
	parent.add_child(l)
	return l


func bind(player_ref: Player, inv: Inventory, world_ref: World) -> void:
	player = player_ref
	inventory = inv
	world = world_ref
	if inventory:
		inventory.changed.connect(refresh_inventory)
	refresh_inventory()
	if player:
		player.health_changed.connect(set_health)
		player.fuel_changed.connect(set_fuel)
		player.shield_changed.connect(set_shield)
		player.oxygen_changed.connect(set_oxygen)
		set_health(player.health, Player.MAX_HEALTH)
		set_fuel(player.fuel, Player.MAX_FUEL)
		set_shield(player.shield, player.max_shield)
		set_oxygen(player.oxygen, player.max_oxygen)


func set_planet(p: PlanetParams) -> void:
	planet_name.text = p.planet_name
	planet_class.text = "%s world" % p.biome.capitalize()
	planet_temp.text = "Temp: %d C" % p.temperature_c
	planet_atmo.text = "Atmosphere: %s" % p.atmosphere
	planet_hazard.text = "Hazard: %s" % p.hazard_text()
	planet_thumb.texture = SpaceKit.disc(p, 96)


func set_health(hp: float, max_hp: float) -> void:
	_set_bar("health", hp / max_hp)
	if hp < _last_hp - 0.5:
		_hurt_time = 0.4
	_last_hp = hp


func set_fuel(f: float, max_f: float) -> void:
	_set_bar("fuel", f / max_f)


func set_shield(v: float, max_v: float) -> void:
	_set_bar("shield", v / max_v)


func set_oxygen(v: float, max_v: float) -> void:
	_set_bar("oxygen", v / max_v)


func _set_bar(key: String, frac: float) -> void:
	if not bars.has(key):
		return
	var fill: Control = bars[key]
	fill.size.x = 186.0 * clamp(frac, 0.0, 1.0)


func set_ammo(v: int, max_v: int) -> void:
	weapon_ammo.text = "%d / %d" % [v, max_v]
	weapon_ammo.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if v <= 4 else TEXT)


func bind_blaster(b: ArcBlaster) -> void:
	b.ammo_changed.connect(set_ammo)
	b.hit_marker.connect(on_hit_marker)
	b.reload_state.connect(set_reloading)
	set_ammo(b.ammo, b.mag)


func on_hit_marker(lethal: bool) -> void:
	_hit_t = 0.32 if lethal else 0.22
	_hit_lethal = lethal


func set_reloading(on: bool) -> void:
	reload_bg.visible = on
	reload_label.visible = on
	weapon_mode.text = "RELOAD" if on else "AUTO"


func on_player_damaged(amount: float, from_pos: Vector3) -> void:
	if amount > 0.0 and player != null:
		_hurt_time = 0.45
		var lbl := _label("\u25b2", 26, Color(1.0, 0.25, 0.2))
		lbl.size = Vector2(28, 28)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.pivot_offset = Vector2(14, 14)
		root.add_child(lbl)
		_damage_ring.append({"t": 1.0, "from": from_pos, "label": lbl})


func on_player_died() -> void:
	death_label.text = "SUIT INTEGRITY LOST"
	# what a death costs, said once, while he is looking at the screen
	death_note.text = "You keep your satchel, your builds and your place in the chain. You wake beside the ship with the shield at 35%."
	if death_foot != null:
		death_foot.text = "any key  wake up"
		death_foot.visible = true
		# one pulse when the overlay appears, then it rests
		death_foot.modulate.a = 0.25
		var ft := create_tween()
		ft.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		ft.tween_property(death_foot, "modulate:a", 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	death_overlay.color = Color(0.08, 0.0, 0.0, 0.62)
	# the readouts behind a dead suit say nothing useful and contradict the
	# note: a full shield bar on a lost suit is a lie on screen
	for c in [vitals_panel, mission_panel, planet_card, hotbar, weapon_panel, compass]:
		if c != null:
			c.modulate.a = 0.18


func on_player_respawned(penalty: String) -> void:
	death_label.text = ""
	if death_note != null:
		death_note.text = ""
	if death_foot != null:
		death_foot.visible = false
	death_overlay.color = Color(0.08, 0.0, 0.0, 0.0)
	for c in [vitals_panel, mission_panel, planet_card, hotbar, weapon_panel, compass]:
		if c != null:
			c.modulate.a = 1.0
	toast(penalty)


var _c_head := -9999.0
var _c_dist := -9999


func set_compass(heading_deg: float, distance_m: float) -> void:
	var di := int(distance_m)
	if absf(heading_deg - _c_head) < 0.35 and di == _c_dist:
		return
	_c_head = heading_deg
	_c_dist = di
	for a in compass_letters.keys():
		var l: Label = compass_letters[a]
		var delta: float = wrapf(float(a) - heading_deg, -180.0, 180.0)
		if absf(delta) > 110.0:
			l.visible = false
		else:
			l.visible = true
			l.position.x = 238.0 + delta * 2.1
	compass_dist.text = "%d m" % int(distance_m)


var _m_key := ""


## One waypoint for the nearest pylon. Six markers on one strip is noise, so
## the compass carries the nearest and the chart carries the rest.
func set_beacon_waypoint(delta_deg: float, distance_m: float) -> void:
	if _beacon_mark == null:
		return
	var key := "%d|%d" % [int(delta_deg), int(distance_m)]
	if key == _bc_key:
		return
	_bc_key = key
	var x := clampf(238.0 + delta_deg * 2.1, 10.0, 490.0)
	_beacon_mark.visible = true
	_beacon_mark.position = Vector2(x - 6.0, 32.0)
	_beacon_dist.visible = true
	_beacon_dist.text = "%d m" % int(distance_m)
	_beacon_dist.position = Vector2(x - 45.0, 44.0)


## The outpost, shown only when he is close enough for it to matter, and amber
## so it never reads as the beacon.
func set_site_waypoint(delta_deg: float, distance_m: float, looted: bool) -> void:
	if _site_mark == null:
		return
	var key := "%d|%d|%s" % [int(delta_deg), int(distance_m), str(looted)]
	if key == _site_key:
		return
	_site_key = key
	var x := clampf(238.0 + delta_deg * 2.1, 10.0, 470.0)
	_site_mark.visible = true
	_site_mark.position = Vector2(x - 5.0, 46.0)
	_site_dist.visible = true
	_site_dist.text = ("SITE " if not looted else "site emptied ") + "%d m" % int(distance_m)
	_site_dist.position = Vector2(x + 8.0, 42.0)


func clear_site_waypoint() -> void:
	if _site_mark == null or _site_key == "":
		return
	_site_key = ""
	_site_mark.visible = false
	_site_dist.visible = false


func clear_beacon_waypoint() -> void:
	if _beacon_mark == null or _bc_key == "":
		return
	_bc_key = ""
	_beacon_mark.visible = false
	_beacon_dist.visible = false


func set_mission(title: String, line: String, distance_m: float, frac: float = -1.0, reward: String = "") -> void:
	var key := "%s|%s|%d|%d|%s" % [title, line, int(distance_m), int(round(frac * 100.0)), reward]
	if key == _m_key:
		return
	_m_key = key
	mission_title.text = title
	mission_line.text = line
	# a link that has nothing to walk to yet says so rather than showing a range
	mission_dist.text = "%d m" % int(distance_m) if distance_m >= 0.0 else ""
	if frac >= 0.0:
		mission_fill.size.x = 304.0 * clampf(frac, 0.0, 1.0)
	mission_reward.text = ("REWARD  " + reward) if reward != "" else ""


func banner(text: String) -> void:
	banner_label.text = text
	banner_label.modulate.a = 1.0
	_banner_t = 2.8


## A percentage of an unstated total is a number that cannot be checked, and it
## reads 100% long before the world is worked out. The panel says how many
## deposits he has taken against a stated target instead.
func set_exploration(frac: float) -> void:
	var f := clampf(frac, 0.0, 1.0)
	explore_fill.size.x = maxf(1.0, 94.0 * f)
	if explore_label != null:
		explore_label.text = "%d of %d" % [int(round(f * 30.0)), 30]


func toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	_toast_time = 3.2


func set_prompt(text: String) -> void:
	# nothing permanent at the bottom of the screen: a moment speaks through
	# the cue line, and the keys live in the help screen
	if prompt_label != null and prompt_label.text != "":
		prompt_label.visible = false
		prompt_label.text = ""


## The mode strip: the context in words plus its own key legend, so the keys
## on screen always match where he actually is.
func set_ship_mode(mode: String, legend: String) -> void:
	if mode_label == null:
		return
	mode_label.visible = mode != ""
	mode_label.text = mode.to_upper() if mode != "" else ""
	if mode_keys != null:
		mode_keys.visible = false


func set_debug(text: String) -> void:
	debug_label.text = text


func set_debug_visible(on: bool) -> void:
	debug_label.visible = on


func set_status(_text: String) -> void:
	pass


func set_mine(progress: float) -> void:
	mine_bar_bg.visible = progress > 0.01
	mine_bar.size.x = 150.0 * clamp(progress, 0.0, 1.0)


func refresh_inventory() -> void:
	for c in inventory_box.get_children():
		c.queue_free()
	if inventory == null:
		return
	if inventory.items.is_empty():
		_add_line(inventory_box, "Empty", Color(0.6, 0.65, 0.7))
	else:
		var n := 0
		for k in inventory.items.keys():
			var id := String(k)
			n += 1
			_row(inventory_box, n, inventory.label_for(id), inventory.use_text(id), "x%d" % int(inventory.items[id]), true)
	var cap := _label("%d / %d slots used" % [inventory.total(), inventory.capacity], 11, DIM)
	inventory_box.add_child(cap)
	_refresh_hotbar()


func _refresh_hotbar() -> void:
	if inventory == null:
		return
	var ids := ["", "", "ferrite", "carbon", "sodium", "cell"]
	for i in _slot_icons.size():
		var id: String = ids[i]
		if id == "":
			continue
		var have := inventory.count(id)
		_slot_icons[i].set_tint(inventory.color_for(id) if have > 0 else Color(0.34, 0.42, 0.5))
		_slot_counts[i].text = str(have) if have > 0 else ""


func refresh_crafting(crafting: Crafting, inv: Inventory) -> void:
	for c in craft_box.get_children():
		c.queue_free()
	for i in crafting.RECIPES.size():
		var r: Dictionary = crafting.RECIPES[i]
		var ok := crafting.can_craft(i, inv)
		var status := crafting.cost_text(i) if ok else crafting.missing_text(i, inv)
		var row := _row(craft_box, i + 1, String(r["name"]), String(r["hint"]), status, ok)
		# what he can build now sits forward, what he cannot sits back: the
		# screen answers "what can I make" without reading every cost
		row.modulate.a = 1.0 if ok else 0.68
	_add_line(craft_box, "1-%d to build   C to close" % crafting.RECIPES.size(), Color(0.55, 0.68, 0.8))


func refresh_upgrades(upgrades: Upgrades, inv: Inventory) -> void:
	for c in upgrade_box.get_children():
		c.queue_free()
	for i in upgrades.TRACKS.size():
		var t: Dictionary = upgrades.TRACKS[i]
		var id := String(t["id"])
		var lvl := upgrades.level(id)
		var maxl := upgrades.max_level(id)
		var afford := upgrades.can_buy(id, inv)
		var pips := ""
		for k in maxl:
			pips += "\u25c6" if k < lvl else "\u25c7"
		var cost := upgrades.cost_text(id)
		var urow := _row(upgrade_box, i + 1, String(t["name"]), upgrades.effect_text(id), pips + "   " + ("MAX LEVEL" if cost == "MAX" else "Cost: " + cost), afford)
		urow.modulate.a = 1.0 if afford else 0.68
	_add_line(upgrade_box, "1-3 to buy   U to close", Color(0.55, 0.68, 0.8))


func set_orbital(options: Array) -> void:
	for c in map_box.get_children():
		c.queue_free()
	_add_line(map_box, "Select a destination:", Color(0.8, 0.88, 0.95))
	for i in options.size():
		var o: Dictionary = options[i]
		_add_line(map_box, "%d  %s   [%s]" % [i + 1, String(o.get("name", "?")), String(o.get("biome", "?"))], Color(0.85, 0.92, 1.0))
	_add_line(map_box, "M or ESC to close", Color(0.6, 0.7, 0.8))


func refresh_settings(settings: GameSettings) -> void:
	for c in settings_box.get_children():
		c.queue_free()
	_add_line(settings_box, "Quality preset:", Color(0.8, 0.88, 0.95))
	for i in 3:
		var on: bool = i == settings.quality
		_row(settings_box, i + 1, String(GameSettings.LEVELS[i]), "quality preset", "ACTIVE" if on else "", on)
	_row(settings_box, 4, "Resolution", "render scale", "%d%%" % int(settings.resolution_scale * 100.0), false)
	_row(settings_box, 5, "Particles", "effect density", "%d%%" % int(settings.particle_scale * 100.0), false)
	_add_line(settings_box, "Audio:", Color(0.8, 0.88, 0.95))
	_row(settings_box, 6, "Music", "level", "%d%%" % int(settings.music_volume * 100.0), false)
	_row(settings_box, 7, "Effects", "level", "%d%%" % int(settings.sfx_volume * 100.0), false)
	_row(settings_box, 8, "Ambience", "level", "%d%%" % int(settings.ambience_volume * 100.0), false)
	# the screen says how to change what it is showing, like the other screens do
	_add_line(settings_box, "1-3 preset   4 resolution   5 particles   6-8 audio   P to close", Color(0.55, 0.68, 0.8))


func show_panel(name: String, on: bool) -> void:
	var panel: Control = null
	match name:
		"inv": panel = inventory_panel
		"craft": panel = craft_panel
		"upgrades": panel = upgrade_panel
		"map": panel = map_panel
		"settings": panel = settings_panel
		"help": panel = help_panel
	if panel == null:
		return
	_panel_toggle(panel, on)


## Screens fade and settle instead of snapping on, so opening one reads as a
## move the game makes rather than a layer being switched on.
func _panel_toggle(panel: Control, on: bool) -> void:
	panel.visible = on
	if not on:
		return
	if not panel.has_meta("base_y"):
		panel.set_meta("base_y", panel.position.y)
	var base: float = panel.get_meta("base_y")
	panel.modulate = Color(1, 1, 1, 0)
	panel.position.y = base + 10.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "position:y", base, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func is_open(name: String) -> bool:
	match name:
		"inv": return inventory_panel.visible
		"craft": return craft_panel.visible
		"upgrades": return upgrade_panel.visible
		"map": return map_panel.visible
		"settings": return settings_panel.visible
		"help": return help_panel.visible
	return false


func any_panel_open() -> bool:
	return inventory_panel.visible or craft_panel.visible or map_panel.visible or settings_panel.visible or help_panel.visible or upgrade_panel.visible


func hide_all() -> void:
	for n in ["inv", "craft", "map", "settings", "help", "upgrades"]:
		show_panel(n, false)


func _process(delta: float) -> void:
	if _cue_hold > 0.0:
		_cue_hold -= delta
		if _cue_hold <= 0.0:
			_cue_hold = -1.0
			hide_tutorial()
	if _banner_t > 0.0:
		_banner_t -= delta
		banner_label.modulate.a = clampf(_banner_t / 0.7, 0.0, 1.0)
	if _toast_time > 0.0:
		_toast_time -= delta
		toast_label.modulate.a = clamp(_toast_time / 0.8, 0.0, 1.0)
	if _hurt_time > 0.0:
		_hurt_time -= delta
		hurt.color = Color(0.6, 0.05, 0.05, clamp(_hurt_time, 0.0, 0.4) * 0.55)
	else:
		hurt.color = Color(0.6, 0.05, 0.05, 0.0)
	if _hit_t > 0.0:
		_hit_t -= delta
		hit_marker.modulate.a = clampf(_hit_t / 0.15, 0.0, 1.0)
		var col := Color(1.0, 0.32, 0.22) if _hit_lethal else Color(1, 1, 1)
		for c in hit_marker.get_children():
			c.color = col
		hit_marker.scale = Vector2.ONE * (1.35 if _hit_lethal else 1.0)
	else:
		hit_marker.modulate.a = 0.0
	if reload_bg.visible and player != null and player.blaster != null:
		var pr := player.blaster.reload_progress()
		reload_bar.size.x = 90.0 * pr
	# damage direction arcs
	var i := _damage_ring.size() - 1
	while i >= 0:
		var r: Dictionary = _damage_ring[i]
		r["t"] -= delta * 1.4
		if r["t"] <= 0.0:
			_damage_ring.remove_at(i)
		i -= 1
	for a in _damage_ring:
		var t: float = a["t"]
		var lbl: Label = a["label"]
		lbl.modulate.a = clampf(t, 0.0, 1.0)
		var rel: Vector3 = a["from"] - player.global_position
		var local := player.camera.global_transform.basis.inverse() * rel
		var ang := atan2(local.x, -local.z)
		var rad := Vector2(sin(ang), -cos(ang)) * 78.0
		lbl.position = Vector2(640, 360) + rad - Vector2(14, 14)
		lbl.rotation = ang
		if t <= 0.0:
			lbl.queue_free()
