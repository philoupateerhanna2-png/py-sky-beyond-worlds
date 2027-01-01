class_name CharacterScreen
extends CanvasLayer
## Equipment and satchel: the suit on a turntable, gear slots and the cargo grid.

const CYAN := Color(0.38, 0.86, 1.0)

var inventory: Inventory
var _turntable: Node3D
var _grid: GridContainer
var _cap: Label
var _view: SubViewport


func _ready() -> void:
	layer = 19
	visible = false
	var root := Control.new()
	root.size = Vector2(1280, 720)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.024, 0.042, 0.985)
	bg.size = root.size
	root.add_child(bg)
	var title := _label(root, "EXPEDITION LOADOUT", Vector2(40, 26), 24, Color(0.93, 0.97, 1.0))
	_track(title, 4)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	title.add_theme_constant_override("shadow_offset_y", 2)
	# readable from a couch, not a whisper: it is the only way out of this screen
	_label(root, "I or ESC to close", Vector2(1100, 32), 14, Color(0.78, 0.9, 0.98))
	var rule := ColorRect.new()
	rule.color = Color(CYAN, 0.4)
	rule.position = Vector2(40, 66)
	rule.size = Vector2(1200, 1)
	root.add_child(rule)

	var gear := [["portrait", "HELMET", "Sealed visor, 8 min reserve"], ["shield", "PRESSURE SUIT", "Impact shell, shield 100"],
		["fuel", "JETPACK", "Ring reactor thruster"], ["rifle", "ARC BLASTER", "24 round energy rifle"], ["drill", "MINING BEAM", "Hold E on a deposit"]]
	for i in gear.size():
		var y := 96 + i * 108
		var slot := _box(root, Rect2(40, y, 330, 92))
		var icon := HudArt.make(gear[i][0], CYAN, Vector2(52, 52))
		icon.position = Vector2(20, 20)
		slot.add_child(icon)
		_label(slot, gear[i][1], Vector2(94, 22), 15, Color(0.92, 0.97, 1.0))
		_label(slot, gear[i][2], Vector2(94, 48), 12, Color(0.55, 0.7, 0.8))

	var holder := SubViewportContainer.new()
	holder.position = Vector2(390, 80)
	holder.size = Vector2(420, 600)
	holder.stretch = true
	root.add_child(holder)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.size = Vector2i(420, 600)
	_view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(_view)
	_build_stage()

	_label(root, "CARGO", Vector2(850, 92), 14, CYAN)
	_cap = _label(root, "", Vector2(1100, 94), 12, Color(0.55, 0.7, 0.8))
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.position = Vector2(850, 122)
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	root.add_child(_grid)


func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.45, 0.6)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0, 1.08, -3.7)
	cam.rotation_degrees = Vector3(-1, 180, 0)
	_view.add_child(cam)
	for l in [[Vector3(-30, 145, 0), 1.3, Color(1.0, 0.95, 0.88)], [Vector3(-15, -120, 0), 0.8, Color(0.45, 0.7, 1.0)], [Vector3(-40, 20, 0), 1.0, Color(0.3, 0.8, 1.0)]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		d.light_color = l[2]
		_view.add_child(d)
	_turntable = Node3D.new()
	_view.add_child(_turntable)
	var arms: Array[Node3D] = []
	var legs: Array[Node3D] = []
	AstronautModel.build(_turntable, arms, legs)
	for i in arms.size():
		arms[i].rotation_degrees.z = -7.0 if i == 0 else 7.0
	MeshKit.add(_view, MeshKit.cyl(0.62, 0.68, 0.07, 48), MeshKit.plated(Color(0.2, 0.23, 0.28), 0.4, 0.7, 2.0), Vector3(0, -0.06, 0))
	MeshKit.add(_view, MeshKit.torus(0.6, 0.63), MeshKit.glowing(CYAN, 1.6), Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1, 0.4, 1))


func _track(l: Label, spacing: int) -> void:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.spacing_glyph = spacing
	l.add_theme_font_override("font", f)


func _label(parent: Node, text: String, at: Vector2, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = at
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	parent.add_child(l)
	return l


func _box(parent: Node, r: Rect2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.12, 0.9)
	sb.border_color = Color(CYAN, 0.3)
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	p.position = r.position
	p.size = r.size
	p.custom_minimum_size = r.size
	parent.add_child(p)
	var br := HudArt.make("brackets", CYAN, r.size)
	p.add_child(br)
	return p


func refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var keys: Array = inventory.items.keys() if inventory else []
	for i in 24:
		var cell := Panel.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.08, 0.12, 0.9)
		sb.border_color = Color(CYAN, 0.22)
		sb.set_border_width_all(1)
		cell.add_theme_stylebox_override("panel", sb)
		cell.custom_minimum_size = Vector2(100, 84)
		_grid.add_child(cell)
		if i < keys.size():
			var id := String(keys[i])
			var icon := HudArt.make(id, inventory.color_for(id), Vector2(32, 32))
			icon.position = Vector2(34, 6)
			cell.add_child(icon)
			_label(cell, inventory.label_for(id), Vector2(6, 40), 10, Color(0.75, 0.86, 0.92))
			_label(cell, str(int(inventory.items[id])), Vector2(76, 2), 13, Color.WHITE)
			# what the thing is for, so the grid reads as a plan and not a tally
			var use := _label(cell, inventory.use_text(id).to_lower(), Vector2(6, 52), 8, Color(0.52, 0.64, 0.74))
			use.custom_minimum_size = Vector2(88, 0)
			use.size = Vector2(88, 30)
			use.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if inventory:
		_cap.text = "%d / %d" % [inventory.total(), inventory.capacity]


func _process(delta: float) -> void:
	if visible:
		_turntable.rotation.y += delta * 0.5
