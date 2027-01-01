extends Node3D
## Offline product render of the ship for the opening video: transparent
## background, one PNG per angle, nothing else in frame.
##
## Run with:  xvfb-run -a godot --path . tools/ship_render.tscn

const W := 2560
const H := 1440
const OUT_DIR := "/downloads/"

var _vp: SubViewport
var _cam: Camera3D

# direction the camera looks FROM, in the ship's own frame (-Z is the nose)
const ANGLES := [
	{"name": "ship_threequarter_front", "dir": Vector3(0.72, 0.30, -0.80), "fov": 30.0},
	{"name": "ship_side", "dir": Vector3(1.0, 0.10, 0.0), "fov": 26.0},
	{"name": "ship_threequarter_rear", "dir": Vector3(0.70, 0.34, 0.78), "fov": 30.0},
	{"name": "ship_front", "dir": Vector3(0.0, 0.12, -1.0), "fov": 26.0},
]


func _ready() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	# a sky feeds the metallic glass and the hull's specular, but the viewport
	# still clears to alpha zero so the PNG keeps its transparency
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.30, 0.42)
	sky_mat.sky_horizon_color = Color(0.30, 0.36, 0.44)
	sky_mat.ground_bottom_color = Color(0.05, 0.06, 0.08)
	sky_mat.ground_horizon_color = Color(0.12, 0.14, 0.18)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)

	var ship := Node3D.new()
	ship.name = "Ship"
	_vp.add_child(ship)
	Ship.build_model(ship)

	# a three point rig, cool from behind so the hull edge reads against black
	_add_light(_vp, Vector3(-26, -52, 0), 0.6, Color(1.0, 0.97, 0.92))
	_add_light(_vp, Vector3(-8, 66, 0), 0.45, Color(0.72, 0.82, 1.0))
	_add_light(_vp, Vector3(14, 170, 0), 1.0, Color(0.55, 0.82, 1.0))
	_add_light(_vp, Vector3(-58, 24, 0), 0.5, Color(0.85, 0.9, 1.0))

	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 400.0
	_cam.current = true
	_vp.add_child(_cam)

	await get_tree().process_frame
	await get_tree().process_frame

	# frame every angle against the real hull: bounding sphere plus a margin
	var box := _model_aabb(ship)
	var centre := box.get_center()
	print("SHIP_BOX pos=%s size=%s" % [str(box.position), str(box.size)])
	var radius := box.size.length() * 0.5
	var aspect := float(W) / float(H)
	for a in ANGLES:
		var fov := float(a["fov"])
		var dir: Vector3 = (a["dir"] as Vector3).normalized()
		_cam.fov = fov
		# project the hull's corners and solve the exact distance that fills
		# the frame to a chosen margin, so no angle is guessed
		var tan_y := tan(deg_to_rad(fov * 0.5))
		var tan_x := tan_y * aspect
		var dist := 20.0
		# perspective makes near corners project wider than a flat estimate, so
		# fit, re-project and fit again until nothing touches the edge
		for pass_i in 8:
			_cam.global_position = centre + dir * dist
			_cam.look_at(centre, Vector3.UP)
			var inv := _cam.global_transform.affine_inverse()
			var need := 0.0
			for i in 8:
				var corner := box.get_endpoint(i)
				var p := inv * corner
				var z := -p.z
				if z > 0.05:
					need = maxf(need, maxf(absf(p.x) / (tan_x * z), absf(p.y) / (tan_y * z)))
			if absf(need - 0.86) < 0.01 or need <= 0.001:
				break
			dist *= need / 0.86
		_cam.global_position = centre + dir * dist
		_cam.look_at(centre, Vector3.UP)
		for i in 4:
			await get_tree().process_frame
		var img := _vp.get_texture().get_image()
		var path := OUT_DIR + String(a["name"]) + ".png"
		var err := img.save_png(path)
		var corner := img.get_pixel(4, 4)
		print("SHOT %s size=%dx%d alpha=%s corner=%s err=%d" % [
			path, img.get_width(), img.get_height(), str(img.detect_alpha()), str(corner), err])

	print("RENDER_DONE")
	get_tree().quit()


func _model_aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			var b: AABB = mi.transform * mi.mesh.get_aabb()
			out = b if first else out.merge(b)
			first = false
		for c in n.get_children():
			stack.append(c)
	return out


func _add_light(parent: Node, rot_deg: Vector3, energy: float, col: Color) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot_deg
	l.light_energy = energy
	l.light_color = col
	l.shadow_enabled = false
	parent.add_child(l)
