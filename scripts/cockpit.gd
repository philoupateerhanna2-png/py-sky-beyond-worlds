class_name Cockpit
extends CanvasLayer
## The flight between worlds, seen from the pilot's seat. It renders in its own
## 3D world: modelled cockpit, star field, the destination growing ahead.

signal arrived

const DURATION := 7.0

var _view: SubViewport
var _cam: Camera3D
var _planet: MeshInstance3D
var _moon: MeshInstance3D
var _radar: Node3D
var _label: Label
var _status: Label
var _t := 0.0
var _screens: Array[StandardMaterial3D] = []
var hold := false
var _name := ""


func _ready() -> void:
	layer = 18
	var box := SubViewportContainer.new()
	box.size = Vector2(1280, 720)
	box.stretch = true
	add_child(box)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.size = Vector2i(1280, 720)
	_view.msaa_3d = Viewport.MSAA_2X
	box.add_child(_view)
	_label = Label.new()
	_label.position = Vector2(0, 52)
	_label.size = Vector2(1280, 30)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	add_child(_label)
	_status = Label.new()
	_status.position = Vector2(0, 82)
	_status.size = Vector2(1280, 20)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color(0.5, 0.85, 1.0))
	add_child(_status)
	_build()


func fly(dest: PlanetParams) -> void:
	_name = dest.planet_name
	_label.text = "COURSE SET  /  " + _name.to_upper()
	var m: StandardMaterial3D = _planet.material_override
	m.albedo_texture = SpaceKit.globe(dest)


func _build() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/space.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.28, 0.42)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_bloom = 0.15
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var root := Node3D.new()
	_view.add_child(root)
	_cam = Camera3D.new()
	_cam.fov = 72.0
	_cam.position = Vector3(0, 0, 0)
	root.add_child(_cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24, -52, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.93, 0.84)
	root.add_child(sun)

	var pm := SphereMesh.new()
	pm.radius = 30.0
	pm.height = 60.0
	pm.radial_segments = 96
	pm.rings = 48
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.9
	mat.rim_enabled = true
	mat.rim = 0.7
	mat.rim_tint = 0.4
	_planet = MeshKit.add(root, pm, mat, Vector3(22, 6, -190), Vector3(18, 0, 12))
	var mm := SphereMesh.new()
	mm.radius = 7.0
	mm.height = 14.0
	var moon_mat := StandardMaterial3D.new()
	moon_mat.albedo_texture = load("res://textures/rocky_terrain_diff.jpg")
	moon_mat.roughness = 1.0
	_moon = MeshKit.add(root, mm, moon_mat, Vector3(-62, 20, -210))

	# the plate set tiles densely at small tex_scale, which turns into speckle on
	# a strut 9 cm across: a wide scale and light grime keep the panel lines and
	# lose the noise
	var frame := MeshKit.plated(Color(0.115, 0.125, 0.145), 0.42, 0.75, 0.55, 0.3)
	var panel := MeshKit.plated(Color(0.185, 0.195, 0.225), 0.5, 0.6, 0.5, 0.32)
	var trim := MeshKit.plated(Color(0.62, 0.46, 0.22), 0.38, 0.7, 0.5, 0.22)
	var cyan := MeshKit.glowing(Color(0.15, 0.7, 0.95), 1.3)
	var amber := MeshKit.glowing(Color(1.0, 0.55, 0.12), 1.4)
	_screens = [cyan, amber]
	var red := MeshKit.glowing(Color(0.95, 0.12, 0.08), 1.5)

	# canopy struts, as segments between points on a plane 1.6 m ahead
	# the outer ends run past the edge of the frame so no strut stops in mid-air
	var struts := [[-2.95, 1.86, -0.72, 0.62], [2.95, 1.86, 0.72, 0.62], [-0.72, 0.62, 0.72, 0.62],
		[-0.72, 0.62, -0.95, -0.28], [0.72, 0.62, 0.95, -0.28], [-0.95, -0.28, -2.95, 0.02],
		[0.95, -0.28, 2.95, 0.02], [-0.95, -0.28, -0.72, -0.62], [0.95, -0.28, 0.72, -0.62],
		[-0.95, -0.28, 0.95, -0.28]]
	for s in struts:
		var a := Vector2(s[0], s[1])
		var b := Vector2(s[2], s[3])
		var mid := (a + b) * 0.5
		var ang := rad_to_deg((b - a).angle())
		MeshKit.add(root, MeshKit.rounded(Vector3(a.distance_to(b) + 0.06, 0.085, 0.09), 0.3), frame, Vector3(mid.x, mid.y, -1.6), Vector3(0, 0, ang))
		MeshKit.add(root, MeshKit.rounded(Vector3(a.distance_to(b) * 0.7, 0.012, 0.012), 0.5), trim, Vector3(mid.x, mid.y, -1.55), Vector3(0, 0, ang))
	for side in [-1.0, 1.0]:
		for k in 3:
			MeshKit.add(root, MeshKit.rounded(Vector3(0.17, 0.016, 0.02), 0.4), red, Vector3(1.36 * side + 0.035 * k * side, 0.36 - k * 0.06, -1.55), Vector3(0, 0, 22 * side))

	# dashboard: coaming, angled instrument pods and their screens
	MeshKit.add(root, MeshKit.rounded(Vector3(3.6, 0.42, 0.5), 0.22), frame, Vector3(0, -0.99, -1.45), Vector3(-14, 0, 0))
	MeshKit.add(root, MeshKit.rounded(Vector3(3.3, 0.03, 0.05), 0.4), trim, Vector3(0, -0.77, -1.26))
	for side in [-1.0, 1.0]:
		var pod := Node3D.new()
		pod.position = Vector3(0.72 * side, -0.68, -1.38)
		pod.rotation_degrees = Vector3(-12, -18 * side, 0)
		root.add_child(pod)
		MeshKit.add(pod, MeshKit.rounded(Vector3(0.62, 0.36, 0.09), 0.18), panel, Vector3.ZERO)
		MeshKit.add(pod, MeshKit.rounded(Vector3(0.52, 0.27, 0.02), 0.1), MeshKit.material(Color(0.01, 0.04, 0.06), 0.1, 0.4), Vector3(0, 0, 0.045))
		for k in 5:
			var w := 0.1 + 0.06 * ((k * 7 + int(side + 2)) % 5)
			MeshKit.add(pod, MeshKit.rounded(Vector3(w, 0.018, 0.008), 0.2), cyan if k != 3 else amber, Vector3(-0.21 + w * 0.5, 0.09 - k * 0.043, 0.06))
		MeshKit.add(pod, MeshKit.torus(0.045, 0.056), cyan, Vector3(0.15, -0.02, 0.06), Vector3(90, 0, 0), Vector3(1, 0.2, 1))
		for k in 6:
			MeshKit.add(root, MeshKit.rounded(Vector3(0.05, 0.03, 0.05), 0.3), [amber, cyan, red][k % 3], Vector3((0.18 + k * 0.075) * side, -0.775, -1.2))
		# control stick
		MeshKit.add(root, MeshKit.cyl(0.025, 0.035, 0.3, 12), frame, Vector3(0.36 * side, -0.82, -1.02), Vector3(-18, 0, 10 * side))
		MeshKit.add(root, MeshKit.rounded(Vector3(0.075, 0.13, 0.075), 0.6), panel, Vector3(0.385 * side, -0.68, -1.06))

	# holographic radar in the centre
	MeshKit.add(root, MeshKit.cyl(0.25, 0.28, 0.06, 32), panel, Vector3(0, -0.74, -1.34), Vector3(14, 0, 0))
	_radar = Node3D.new()
	_radar.position = Vector3(0, -0.62, -1.34)
	_radar.rotation_degrees.x = 22
	root.add_child(_radar)
	for r in [0.07, 0.14, 0.21]:
		MeshKit.add(_radar, MeshKit.torus(r - 0.004, r + 0.002), amber, Vector3.ZERO)
	MeshKit.add(_radar, MeshKit.rounded(Vector3(0.2, 0.004, 0.006), 0.3), amber, Vector3(0.1, 0, 0))
	for k in 4:
		var at := Vector3(cos(k * 2.3) * 0.13, 0.04, sin(k * 2.3) * 0.11)
		MeshKit.add(_radar, MeshKit.rounded(Vector3(0.018, 0.018, 0.018), 1.0), cyan if k > 0 else red, at)


func _process(delta: float) -> void:
	if not hold:
		_t += delta
	var k := clampf(_t / DURATION, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	_planet.position = Vector3(22, 6, -190).lerp(Vector3(8, -8, -52), pow(e, 1.6))
	_planet.rotation.y += delta * 0.04
	_radar.rotation.y -= delta * 1.4
	_cam.position = Vector3(sin(_t * 1.1) * 0.006, sin(_t * 1.7) * 0.005, 0)
	# instrument bars breathe so the panels read as live screens
	for m in _screens:
		m.emission_energy_multiplier = 1.25 + 0.22 * sin(_t * 3.1 + float(_screens.find(m)))
	_status.text = "distance %d km   -   entry in %.0f s   -   SPACE to skip" % [int(lerpf(84000.0, 300.0, e)), maxf(0.0, DURATION - _t)]
	if _t >= DURATION:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	set_process(false)
	arrived.emit()
	queue_free()
