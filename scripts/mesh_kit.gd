class_name MeshKit
extends RefCounted
## Small modelling toolkit used to build hard-surface models in code:
## rounded boxes, lofted hulls and extruded plates.


static func _spow(v: float, e: float) -> float:
	return signf(v) * pow(absf(v), e)


static func rounded(size: Vector3, e: float = 0.35, seg: int = 20, rings: int = 14) -> ArrayMesh:
	# superellipsoid: e near 0 is a box, e = 1 is an ellipsoid
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rings + 1:
		var phi := -PI * 0.5 + PI * float(r) / rings
		for s in seg + 1:
			var th := TAU * float(s % seg) / seg
			var cp := _spow(cos(phi), e)
			st.set_uv(Vector2(float(s) / seg, float(r) / rings))
			st.add_vertex(Vector3(cp * _spow(cos(th), e), _spow(sin(phi), e), cp * _spow(sin(th), e)) * size * 0.5)
	_grid_indices(st, rings, seg)
	st.generate_normals()
	return st.commit()


static func loft(sections: Array, seg: int = 24, e: float = 0.55) -> ArrayMesh:
	# sections: [z, half_width, half_height, centre_y] ordered nose to tail
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sections.size():
		var sc: Array = sections[i]
		for s in seg + 1:
			var th := TAU * float(s % seg) / seg
			st.set_uv(Vector2(float(s) / seg, sc[0] * 0.2))
			st.add_vertex(Vector3(_spow(cos(th), e) * sc[1], _spow(sin(th), e) * sc[2] + sc[3], sc[0]))
	_grid_indices(st, sections.size() - 1, seg)
	st.generate_normals()
	return st.commit()


static func tube(sections: Array, seg: int = 18, e: float = 0.8) -> ArrayMesh:
	# upright lofted limb: [y, radius_x, radius_z, z_offset] ordered bottom to top
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = sections.duplicate()
	var lo: Array = rows[0]
	var hi: Array = rows[-1]
	rows.push_front([lo[0], 0.001, 0.001, lo[3]])
	rows.push_back([hi[0], 0.001, 0.001, hi[3]])
	for i in rows.size():
		var sc: Array = rows[i]
		for s in seg + 1:
			var th := -TAU * float(s % seg) / seg
			st.set_uv(Vector2(float(s) / seg, sc[0]))
			st.add_vertex(Vector3(_spow(cos(th), e) * sc[1], sc[0], _spow(sin(th), e) * sc[2] + sc[3]))
	_grid_indices(st, rows.size() - 1, seg)
	st.generate_normals()
	return st.commit()


static func _grid_indices(st: SurfaceTool, rows: int, seg: int) -> void:
	for r in rows:
		for s in seg:
			var a := r * (seg + 1) + s
			var b := a + seg + 1
			for i in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(i)


static func plate(outline: PackedVector2Array, thickness: float) -> ArrayMesh:
	# outline in the XZ plane, extruded along Y, flat shaded
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	var h := thickness * 0.5
	for i in range(0, tris.size(), 3):
		var p := [outline[tris[i]], outline[tris[i + 1]], outline[tris[i + 2]]]
		if (p[1] - p[0]).cross(p[2] - p[0]) < 0.0:
			p = [p[0], p[2], p[1]]
		for side in [1.0, -1.0]:
			var order := [0, 1, 2] if side > 0.0 else [0, 2, 1]
			for k in order:
				st.set_normal(Vector3(0, side, 0))
				st.set_uv(p[k] * 0.3)
				st.add_vertex(Vector3(p[k].x, h * side, p[k].y))
	var n := outline.size()
	var area := 0.0
	for i in n:
		area += outline[i].cross(outline[(i + 1) % n])
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var d := (b - a).normalized()
		var nm := Vector3(d.y, 0, -d.x) * signf(area)
		var quad := [Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), Vector3(b.x, -h, b.y), Vector3(a.x, -h, a.y)]
		var idx := [0, 1, 2, 0, 2, 3] if area > 0.0 else [0, 2, 1, 0, 3, 2]
		for k in idx:
			st.set_normal(nm)
			st.set_uv(Vector2(quad[k].x + quad[k].z, quad[k].y) * 0.3)
			st.add_vertex(quad[k])
	return st.commit()


static func material(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


const PAINTED_METAL := preload("res://shaders/painted_metal.gdshader")


static func plated(c: Color, rough: float, metal: float, scale: float = 0.45, grime: float = 0.55) -> Material:
	# painted metal with panel lines, wear and roughness break-up from the CC0
	# plate set; the tint keeps the paint colour, only luminance is borrowed
	var m := ShaderMaterial.new()
	m.shader = PAINTED_METAL
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("rough_base", rough)
	m.set_shader_parameter("metal_base", metal)
	m.set_shader_parameter("tex_scale", scale)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("plate_diff", load("res://textures/metal_plate_diff.jpg"))
	m.set_shader_parameter("plate_nor", load("res://textures/metal_plate_nor_gl.jpg"))
	m.set_shader_parameter("plate_rough", load("res://textures/metal_plate_rough.jpg"))
	return m


## A material built from the real CC0 surface sets, triplanar because the models
## are lofted in code. uv is how many times the map repeats per metre.
static func textured(role: String, uv: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = role
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(uv, uv, uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = Color(1, 1, 1)
	var dir := "res://textures/"
	match role:
		"shell":
			m.albedo_texture = load(dir + "white_paint_clean.jpg")
			m.albedo_color = Color(0.88, 0.88, 0.89)
			m.normal_texture = load(dir + "white_paint_normalgl.jpg")
			m.normal_scale = 0.5
			m.roughness = 0.5
			m.metallic = 0.2
		"hull":
			m.albedo_texture = load(dir + "white_paint_paneled.jpg")
			m.albedo_color = Color(0.92, 0.91, 0.89)
			m.normal_texture = load(dir + "white_paint_normalgl.jpg")
			m.normal_scale = 0.55
			m.roughness = 0.46
			m.metallic = 0.32
		"hull2":
			m.albedo_texture = load(dir + "metal_mid_color.jpg")
			m.normal_texture = load(dir + "metal_mid_normalgl.jpg")
			m.normal_scale = 0.7
			m.roughness = 0.46
			m.metallic = 0.72
		"plate":
			m.albedo_texture = load(dir + "metal_dark_color.jpg")
			m.albedo_color = Color(1.75, 1.75, 1.8)
			m.roughness = 0.42
			m.metallic = 0.85
		"dark":
			m.albedo_texture = load(dir + "metal_dark_color.jpg")
			m.roughness = 0.42
			m.metallic = 0.85
		"trim":
			m.albedo_texture = load(dir + "paint_red_color.jpg")
			m.albedo_color = Color(0.92, 0.50, 0.20)
			m.normal_texture = load(dir + "paint_red_normalgl.jpg")
			m.normal_scale = 0.5
			m.roughness = 0.5
			m.metallic = 0.25
		"red":
			m.albedo_texture = load(dir + "paint_red_color.jpg")
			m.albedo_color = Color(0.44, 0.14, 0.09)
			m.normal_texture = load(dir + "paint_red_normalgl.jpg")
			m.normal_scale = 0.5
			m.roughness = 0.5
			m.metallic = 0.25
		"cloth":
			m.albedo_texture = load(dir + "suit_weave_color.jpg")
			m.albedo_color = Color(0.40, 0.41, 0.45)
			m.uv1_world_triplanar = false
			m.uv1_scale = Vector3(8, 3, 8)
			m.roughness = 0.95
			m.metallic = 0.0
		_:
			return material(Color(0.5, 0.5, 0.5), 0.6, 0.2)
	return m


static func glowing(c: Color, energy: float) -> StandardMaterial3D:
	var m := material(c, 0.3, 0.0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func add(parent: Node, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


static func cyl(top: float, bottom: float, h: float, seg: int = 18) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	return m


static func torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 28
	t.ring_segments = 10
	return t
