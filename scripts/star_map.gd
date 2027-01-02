class_name StarMap
extends CanvasLayer
## Holographic orbital chart: Earth and the ten charted worlds.

signal jump_requested(index: int)
signal closed

const CYAN := Color(0.25, 0.88, 0.86)
const TEXT := Color(0.88, 0.96, 0.97)
const DIM := Color(0.5, 0.68, 0.7)

var destinations: Array = []
var selected := 1
var current_seed := 0
## Seeds he has walked on, so a card can say so.
var visited: Dictionary = {}
var _planets: Array = []
var _canvas: Control
var _stars: Array = []
var _spots: Array = []
var _t := 0.0
## Systems the chart resolves in detail, in order of distance from Earth.
var chart_range := 11
## Seeds whose outpost cache has been emptied, so the chart can say so.
var _sites_looted := {}


func _ready() -> void:
	layer = 20
	visible = false
	_canvas = Control.new()
	_canvas.size = Vector2(1280, 720)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_input)
	add_child(_canvas)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for i in 420:
		_stars.append([Vector2(rng.randf() * 1280, rng.randf() * 720), rng.randf_range(0.5, 1.5), rng.randf_range(0.15, 0.8)])


func open(p_destinations: Array, p_current_seed: int, p_visited: Dictionary = {}, p_chart_range: int = 11, p_sites_looted: Dictionary = {}) -> void:
	destinations = p_destinations
	_sites_looted = p_sites_looted
	chart_range = clampi(p_chart_range, 1, p_destinations.size())
	current_seed = p_current_seed
	visited = p_visited
	_planets.clear()
	for d in destinations:
		var p := PlanetParams.create(int(d["seed"]))
		_planets.append(p)
		SpaceKit.disc(p, 64)
	selected = 1
	for i in destinations.size():
		if int(destinations[i]["seed"]) == current_seed:
			selected = (i + 1) % destinations.size()
	visible = true


func close() -> void:
	visible = false


func _site_line(i: int) -> String:
	if i >= destinations.size():
		return "Unknown"
	if _sites_looted.has(str(int(destinations[i]["seed"]))):
		return "Cache emptied"
	return "Not found" if visited.has(str(int(destinations[i]["seed"]))) else "Unknown"


func _card_rect(i: int) -> Rect2:
	# tight enough that the whole chart fits with air under the last card
	return Rect2(968, 62 + i * 56, 290, 50)


func _jump_rect() -> Rect2:
	return Rect2(34, 560, 270, 46)


func _on_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var at: Vector2 = event.position
	for i in destinations.size():
		if _card_rect(i).has_point(at) or (i < _spots.size() and at.distance_to(_spots[i]) < 24.0):
			selected = i
			return
	if _jump_rect().has_point(at) and int(destinations[selected]["seed"]) != current_seed:
		jump_requested.emit(selected)
	elif Vector2(640, 612).distance_to(at) < 24.0:
		closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_UP, KEY_LEFT:
			selected = wrapi(selected - 1, 0, destinations.size())
		KEY_DOWN, KEY_RIGHT:
			selected = wrapi(selected + 1, 0, destinations.size())
		KEY_ENTER, KEY_SPACE:
			if int(destinations[selected]["seed"]) != current_seed:
				jump_requested.emit(selected)
		# closing is the game's business, not the chart's: main owns M and Escape
		# so one press cannot be read twice and reopen what it just closed
		_:
			return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


func _text(at: Vector2, s: String, size: int, c: Color, w: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_canvas.draw_string(ThemeDB.fallback_font, at, s, align, w, size, c)


func _orbit_point(ring: int, a: float) -> Vector2:
	var rx := 98.0 + ring * 54.0
	return Vector2(cos(a) * rx, sin(a) * rx * 0.52).rotated(0.22) + Vector2(608, 352)


func _cut_box(r: Rect2, fill: Color, line: Color) -> void:
	var k := 10.0
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - k), Vector2(r.end.x - k, r.end.y), Vector2(r.position.x, r.end.y)])
	_canvas.draw_colored_polygon(pts, fill)
	pts.append(r.position)
	_canvas.draw_polyline(pts, line, 1.0, true)


func _draw_map() -> void:
	var c := _canvas
	c.draw_rect(Rect2(0, 0, 1280, 720), Color(0.008, 0.022, 0.028))
	for i in 9:
		c.draw_circle(Vector2(1110, 260), 420.0 - i * 40.0, Color(0.10, 0.05, 0.04, 0.05))
		c.draw_circle(Vector2(250, 160), 330.0 - i * 34.0, Color(0.02, 0.09, 0.11, 0.05))
	for s in _stars:
		c.draw_circle(s[0], s[1], Color(0.7, 0.9, 0.95, s[2] * (0.8 + 0.2 * sin(_t * 1.3 + s[0].x))))
	_text(Vector2(0, 62), "Choose your Destination", 28, TEXT, 1216, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(34, 40), "PY SKY  /  ORBITAL CHART", 12, DIM)

	# projector console and its beam
	c.draw_polygon(PackedVector2Array([Vector2(578, 660), Vector2(638, 660), Vector2(900, 420), Vector2(330, 420)]),
		PackedColorArray([Color(CYAN, 0.28), Color(CYAN, 0.28), Color(CYAN, 0.0), Color(CYAN, 0.0)]))
	c.draw_colored_polygon(PackedVector2Array([Vector2(500, 720), Vector2(526, 668), Vector2(690, 668), Vector2(716, 720)]), Color(0.03, 0.09, 0.1))
	c.draw_polyline(PackedVector2Array([Vector2(500, 720), Vector2(526, 668), Vector2(690, 668), Vector2(716, 720)]), Color(CYAN, 0.6), 1.5, true)
	c.draw_set_transform(Vector2(608, 668), 0.0, Vector2(1.0, 0.18))
	c.draw_arc(Vector2.ZERO, 66, 0, TAU, 48, CYAN, 3.0, true)
	c.draw_arc(Vector2.ZERO, 40, 0, TAU, 40, Color(CYAN, 0.5), 2.0, true)
	c.draw_set_transform(Vector2.ZERO)
	_text(Vector2(500, 704), "STAR MAP", 13, TEXT, 216, HORIZONTAL_ALIGNMENT_CENTER)
	c.draw_arc(Vector2(640, 612), 17, 0, TAU, 32, CYAN, 1.5, true)
	c.draw_line(Vector2(634, 606), Vector2(646, 618), CYAN, 1.5, true)
	c.draw_line(Vector2(646, 606), Vector2(634, 618), CYAN, 1.5, true)
	# the button says what it does: an unlabelled cross leaves him guessing
	_text(Vector2(580, 648), "CLOSE  ESC", 11, Color(DIM, 0.9), 120, HORIZONTAL_ALIGNMENT_CENTER)

	for ring in 5:
		var pts := PackedVector2Array()
		for k in 97:
			pts.append(_orbit_point(ring, TAU * k / 96.0))
		c.draw_polyline(pts, Color(CYAN, 0.42 - ring * 0.04), 1.2, true)

	# the home star, then each world on its orbit
	for i in 4:
		c.draw_circle(Vector2(608, 352), 46.0 - i * 7.0, Color(0.4, 0.95, 0.9, 0.07))
	c.draw_circle(Vector2(608, 352), 20.0, Color(0.75, 1.0, 0.96))
	_spots.clear()
	for i in destinations.size():
		var ring := 0 if i == 0 else (i - 1) / 2 if i < 9 else 4
		var slots := [2.5, 0.3, 3.6, 5.3, 1.4, 4.45, 0.95, 2.95, 5.85, 4.0, 1.95]
		var at := _orbit_point(ring, slots[i % slots.size()] + sin(_t * 0.15 + i) * 0.03)
		_spots.append(at)
		var r := 17.0 if i == selected else 13.0
		c.draw_texture_rect(SpaceKit.disc(_planets[i], 64), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false)
		if i == selected:
			for k in 12:
				c.draw_arc(at, r + 8.0, _t * 0.8 + k * TAU / 12.0, _t * 0.8 + k * TAU / 12.0 + 0.3, 6, Color.WHITE, 2.0, true)
		if int(destinations[i]["seed"]) == current_seed:
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -r - 16), at + Vector2(6, -r - 16), at + Vector2(0, -r - 6)]), Color(1.0, 0.8, 0.3))
		_text(at + Vector2(-60, r + 14), String(destinations[i]["name"]), 11, TEXT if i == selected else DIM, 120, HORIZONTAL_ALIGNMENT_CENTER)

	# destination cards
	for i in destinations.size():
		var rc := _card_rect(i)
		var sel := i == selected
		_cut_box(rc, Color(0.10, 0.34, 0.36, 0.85) if sel else Color(0.04, 0.17, 0.19, 0.8), Color.WHITE if sel else Color(CYAN, 0.3))
		c.draw_texture_rect(SpaceKit.disc(_planets[i], 64), Rect2(rc.position + Vector2(7, 6), Vector2(40, 40)), false)
		_text(rc.position + Vector2(56, 22), String(destinations[i]["name"]).to_upper(), 13, TEXT)
		var here := int(destinations[i]["seed"]) == current_seed
		var walked: bool = visited.has(str(int(destinations[i]["seed"])))
		var sub := "You are here" if here else ("Uncharted system" if i >= chart_range else String(destinations[i]["biome"]).capitalize() + " world")
		_text(rc.position + Vector2(56, 41), sub, 11, Color(1.0, 0.82, 0.35) if here else DIM)
		if walked and not here:
			# a mark for a world he has stood on, quiet: one small diamond
			c.draw_colored_polygon(PackedVector2Array([rc.position + Vector2(272, 22), rc.position + Vector2(278, 28), rc.position + Vector2(272, 34), rc.position + Vector2(266, 28)]), Color(CYAN, 0.85))

	# dossier for the selected world
	var p: PlanetParams = _planets[selected]
	_cut_box(Rect2(34, 160, 270, 400), Color(0.02, 0.10, 0.12, 0.85), Color(CYAN, 0.4))
	c.draw_texture_rect(SpaceKit.disc(p, 128), Rect2(105, 172, 128, 128), false)
	_text(Vector2(50, 332), p.planet_name.to_upper(), 21, TEXT)
	_text(Vector2(50, 351), "%s world" % p.biome.capitalize(), 12, CYAN)
	var walked_here: bool = visited.has(str(int(destinations[selected]["seed"]))) or int(destinations[selected]["seed"]) == current_seed
	var charted: bool = selected < chart_range
	# what he will actually find most of, not only what the seed called it: the
	# biome tilts the mix, so a volcanic world's chart has to say metal even when
	# the seed rolled carbon
	var moons: int = int(abs(p.seed_value)) % 3
	if p.biome == "earth":
		moons = 1
	var moon_text := "None" if moons == 0 else ("1" if moons == 1 else "2")
	var rows := [["RICH IN", String(p.richest_ore()).capitalize()], ["MOONS", moon_text], ["PREDATORS", "Present" if p.threat() > 0.0 else "None"],
		["TEMPERATURE", "%d C" % p.temperature_c], ["ATMOSPHERE", p.atmosphere], ["PRESSURE", "%.1f kPa" % p.pressure_kpa()], ["MIX", p.composition()], ["GRAVITY", "%.1f m/s2" % p.gravity], ["RADIUS", "%d km" % int(p.radius_km())], ["STAR", p.star_class()],
		["WEATHER", p.weather.capitalize()], ["HAZARD", p.hazard.capitalize()], ["WATER", "Present" if p.has_water else "None"],
		["FLORA", "Dense" if p.flora_density > 1.0 else ("Sparse" if p.flora_density > 0.2 else "Trace")],
		["WALKED", "Yes" if walked_here else "Not yet"],
		["SITE", _site_line(selected)]]
	if not charted:
		# beyond the chart's reach: he can still fly there, but the surface
		# readout is what a beacon buys him
		rows = [["STATUS", "Uncharted"], ["RADIUS", "unknown"], ["GRAVITY", "unknown"], ["HAZARD", "unknown"]]
	var y := 374.0
	for r in rows:
		var hot: bool = String(r[0]) == "RICH IN" or (String(r[0]) == "PREDATORS" and String(r[1]) == "Present")
		_text(Vector2(50, y), r[0], 10, Color(1.0, 0.84, 0.45) if hot else DIM)
		_text(Vector2(150, y), r[1], 12, Color(1.0, 0.88, 0.6) if hot else TEXT)
		c.draw_line(Vector2(50, y + 6), Vector2(288, y + 6), Color(CYAN, 0.15), 1.0)
		y += 15.0
	if not charted:
		_text(Vector2(50, y + 6), "Reach a signal beacon to extend the chart", 10, Color(1.0, 0.84, 0.45), 240)
	_text(Vector2(34, 144), "CHART RANGE  %d OF %d SYSTEMS" % [chart_range, destinations.size()], 10, CYAN, 270)
	var here_now := int(destinations[selected]["seed"]) == current_seed
	_cut_box(_jump_rect(), Color(0.05, 0.15, 0.16) if here_now else Color(0.10, 0.45, 0.46), Color(CYAN, 0.9))
	_text(Vector2(34, 589), "CURRENT LOCATION" if here_now else "ENGAGE JUMP  [ENTER]", 15, TEXT, 270, HORIZONTAL_ALIGNMENT_CENTER)
