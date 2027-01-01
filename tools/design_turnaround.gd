extends Node3D
## Design pass, not part of the game: builds the astronaut and the ship with
## the real CC0 materials that are meant for them and photographs them from
## four sides on a plain studio floor, so the look can be judged before any of
## it goes into the world.
##
## PYSKY_DESIGN_SUBJECT  astronaut | ship
## PYSKY_DESIGN_PATH     where the PNG goes

const TEX := "res://textures/"


func _ready() -> void:
	var subject := OS.get_environment("PYSKY_DESIGN_SUBJECT")
	if subject == "":
		subject = "astronaut"
	_studio()
	var shot := OS.get_environment("PYSKY_DESIGN_SHOT")
	if shot == "game":
		if subject == "ship":
			_ship_game()
		else:
			_astronaut_game()
	elif subject == "ship":
		_ship_row()
	else:
		_astronaut_row()
	var t0 := Time.get_ticks_msec()
	for i in 3:
		await get_tree().process_frame
		print("frame %d at %d ms" % [i, Time.get_ticks_msec() - t0])
	var path := OS.get_environment("PYSKY_DESIGN_PATH")
	if path == "":
		path = "/downloads/design.png"
	get_viewport().get_texture().get_image().save_png(path)
	print("design saved ", path)
	get_tree().quit()


## The design pass is rendered on a software rasteriser, so the maps are cut
## down at load time: full 1K maps with four channels cost about a minute a
## frame. The look is the same at the size the sheet is viewed.
func _tex(name: String) -> Texture2D:
	var path := TEX + name
	if not ResourceLoader.exists(path):
		push_warning("missing texture " + path)
		return null
	if _small.has(path):
		return _small[path]
	var src: Texture2D = load(path)
	var img := src.get_image()
	var target := int(OS.get_environment("PYSKY_DESIGN_TEX"))
	if target <= 0:
		target = 512
	if img.get_width() > target:
		img.resize(target, target, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_small[path] = t
	return t


## One material per role, built from the CC0 sets. The maps are triplanar
## because the models are lofted in code and their own UVs are only good
## enough for flat tints.
func _pbr(role: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = role
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1, 1, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = Color(1, 1, 1)
	match role:
		"shell", "hull":
			m.albedo_texture = _tex("white_paint_clean.jpg") if role == "shell" else _tex("white_paint_paneled.jpg")
			m.albedo_color = Color(0.88, 0.88, 0.89) if role == "shell" else Color(0.92, 0.91, 0.89)
			m.normal_texture = _tex("white_paint_normalgl.jpg")
			m.normal_scale = 0.55
			m.roughness = 0.5
			m.metallic = 0.2
		"hull2":
			m.albedo_texture = _tex("metal_mid_color.jpg")
			m.normal_texture = _tex("metal_mid_normalgl.jpg")
			m.normal_scale = 0.7
			m.roughness = 0.46
			m.metallic = 0.72
		"plate", "dark":
			m.albedo_texture = _tex("metal_dark_color.jpg")
			m.albedo_color = Color(1.75, 1.75, 1.8) if role == "plate" else Color(1.0, 1.0, 1.02)
			m.normal_texture = _tex("metal_dark_normalgl.jpg")
			m.normal_scale = 0.8
			m.roughness = 0.42
			m.metallic = 0.85
		"trim", "red":
			m.albedo_texture = _tex("paint_red_color.jpg")
			m.albedo_color = Color(0.92, 0.50, 0.20) if role == "trim" else Color(0.44, 0.14, 0.09)
			m.normal_texture = _tex("paint_red_normalgl.jpg")
			m.normal_scale = 0.5
			m.roughness = 0.5
			m.metallic = 0.25
		"cloth":
			m.albedo_texture = _tex("suit_weave_color.jpg")
			m.albedo_color = Color(0.40, 0.41, 0.45)
			m.normal_texture = _tex("suit_weave_normalgl.jpg")
			m.normal_scale = 1.0
			m.roughness = 0.95
			m.metallic = 0.0
		_:
			# roles with no texture of their own keep the material they came
			# with: the visor is glass, not paint
			return null
	return m


func _studio() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var skymat := ProceduralSkyMaterial.new()
	skymat.sky_top_color = Color(0.26, 0.30, 0.38)
	skymat.sky_horizon_color = Color(0.46, 0.48, 0.52)
	skymat.ground_bottom_color = Color(0.14, 0.15, 0.17)
	skymat.ground_horizon_color = Color(0.15, 0.16, 0.18)
	sky.sky_material = skymat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 1.2
	env.tonemap_exposure = 0.92
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80, 80)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.15, 0.16, 0.18)
	floor_mat.roughness = 0.78
	floor_mat.metallic = 0.0
	floor_mesh.material = floor_mat
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.position = Vector3(0, 0, 0)
	add_child(floor)

	_light(Vector3(-32, -42, -26), Color(1.0, 0.97, 0.92), 2.0, true)
	_light(Vector3(34, -20, -18), Color(0.72, 0.82, 1.0), 0.8, false)
	_light(Vector3(6, -26, 40), Color(0.9, 0.95, 1.0), 1.5, false)


func _light(rot: Vector3, colour: Color, energy: float, shadow: bool) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = colour
	l.light_energy = energy
	l.shadow_enabled = shadow
	add_child(l)


func _label(text: String, at: Vector3, size: float) -> void:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 64
	lb.pixel_size = size
	lb.modulate = Color(0.82, 0.88, 0.95)
	lb.outline_size = 0
	lb.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lb.position = at
	add_child(lb)


func _astronaut_row() -> void:
	var views := [["FRONT", 180.0], ["RIGHT", 90.0], ["BACK", 0.0], ["LEFT", 270.0]]
	var xs := [-1.95, -0.65, 0.65, 1.95]
	for i in views.size():
		var rig := Node3D.new()
		rig.position = Vector3(xs[i], 0, 0)
		rig.rotation_degrees = Vector3(0, float(views[i][1]), 0)
		add_child(rig)
		var torso := Node3D.new()
		rig.add_child(torso)
		var arms: Array[Node3D] = []
		var legs: Array[Node3D] = []
		AstronautModel.build(torso, arms, legs)
		# a slight relaxed stance so the silhouette is not a T
		for a in arms:
			a.rotation_degrees = Vector3(0, 0, 4 if a.position.x > 0 else -4)
		_reskin(rig, 2.6)
		_label(String(views[i][0]), Vector3(xs[i], 2.32, 0), 0.0022)

	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.18, 5.9)
	add_child(cam)
	cam.look_at(Vector3(0, 1.02, 0))
	cam.current = true


## The astronaut as he is actually seen: over the shoulder, a few metres back.
func _astronaut_game() -> void:
	var rig := Node3D.new()
	rig.position = Vector3(0, 0, 0)
	rig.rotation_degrees = Vector3(0, 215, 0)
	add_child(rig)
	var torso := Node3D.new()
	rig.add_child(torso)
	var arms: Array[Node3D] = []
	var legs: Array[Node3D] = []
	AstronautModel.build(torso, arms, legs)
	_reskin(rig, 2.6)
	var cam := Camera3D.new()
	cam.fov = 68
	cam.position = Vector3(1.5, 2.05, 4.1)
	add_child(cam)
	cam.look_at(Vector3(0, 1.15, 0))
	# lit from where the player stands: the studio key is behind him in this
	# framing, and a design shot in silhouette judges nothing
	var key := DirectionalLight3D.new()
	key.light_energy = 1.5
	key.shadow_enabled = true
	cam.add_child(key)
	cam.current = true


## The ship as he sees it walking up to it, and from the cockpit side.
func _ship_game() -> void:
	var rig := Node3D.new()
	rig.rotation_degrees = Vector3(0, 200, 0)
	add_child(rig)
	Ship.build_model(rig)
	_reskin(rig, 0.35)
	var cam := Camera3D.new()
	cam.fov = 66
	cam.position = Vector3(6.2, 2.1, 6.4)
	add_child(cam)
	cam.look_at(Vector3(0, 2.1, 0.4))
	var key := DirectionalLight3D.new()
	key.light_energy = 1.6
	key.shadow_enabled = true
	cam.add_child(key)
	cam.current = true


func _ship_row() -> void:
	var views := [["FRONT 3/4", 215.0], ["SIDE", 270.0], ["REAR 3/4", 35.0]]
	var xs := [-11.6, 0.0, 11.6]
	for i in views.size():
		var rig := Node3D.new()
		rig.position = Vector3(xs[i], 0, 0)
		rig.rotation_degrees = Vector3(0, float(views[i][1]), 0)
		add_child(rig)
		Ship.build_model(rig)
		_reskin(rig, 0.35)
		_label(String(views[i][0]), Vector3(xs[i], 5.6, 0), 0.006)

	var cam := Camera3D.new()
	cam.fov = 34
	cam.position = Vector3(0, 10.5, 31.0)
	add_child(cam)
	cam.look_at(Vector3(0, 2.2, 0))
	cam.current = true


var _cache := {}
var _small := {}


func _reskin(node: Node, uv_scale: float) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var m = mi.material_override
			if m != null and m.resource_name != "":
				var key := "%s@%.2f" % [String(m.resource_name), uv_scale]
				if not _cache.has(key):
					var mat := _pbr(String(m.resource_name))
					if mat != null:
						mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
					_cache[key] = mat
				if _cache[key] != null:
					mi.material_override = _cache[key]
		_reskin(c, uv_scale)
