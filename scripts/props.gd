class_name Props
extends RefCounted
## Shared prop geometry for the per-chunk MultiMesh scatter: boulders, rock
## outcrops and small procedural flora. Built once, reused by every chunk.

static var _mat_rock: StandardMaterial3D
static var _mat_flora: StandardMaterial3D
static var _boulder: ArrayMesh
static var _plant: ArrayMesh
static var _pod: ArrayMesh
static var _grass: ArrayMesh
static var _crystal: ArrayMesh
static var _trunk: ArrayMesh
static var _canopy: ArrayMesh


static func boulder_mesh() -> ArrayMesh:
	if _boulder != null:
		return _boulder
	# chunky faceted rock: low poly sphere, flat shaded, irregular radius
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var rings := 4
	var segs := 7
	var pts: Array = []
	for r in rings + 1:
		for s2 in segs:
			var phi := PI * float(r) / float(rings)
			var theta := TAU * float(s2) / float(segs)
			var rad := 1.0 + rng.randf_range(-0.2, 0.2)
			var v := Vector3(sin(phi) * cos(theta), cos(phi) * 0.78, sin(phi) * sin(theta)) * rad
			pts.append(v)
	for r in rings:
		for s2 in segs:
			var i0: int = r * segs + s2
			var i1: int = r * segs + (s2 + 1) % segs
			var i2: int = (r + 1) * segs + s2
			var i3: int = (r + 1) * segs + (s2 + 1) % segs
			_tri(st, pts[i0], pts[i2], pts[i1], Color(1, 1, 1))
			_tri(st, pts[i1], pts[i2], pts[i3], Color(1, 1, 1))
	_boulder = st.commit()
	return _boulder


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length() < 0.00001:
		return
	n = n.normalized()
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(c)


static func plant_mesh() -> ArrayMesh:
	if _plant != null:
		return _plant
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a tuft of six blades, each two triangles
	var blades := 6
	for i in blades:
		var a := float(i) / float(blades) * TAU
		var lean := 0.35 + 0.25 * float(i % 3)
		var h := 0.75 + 0.35 * float(i % 2)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.11
		var base := dir * 0.05
		var mid := dir * (0.18 + lean * 0.2) + Vector3(0, h * 0.55, 0)
		var tip := dir * (0.1 + lean * 0.35) + Vector3(0, h, 0)
		st.set_color(Color(0.85, 1.0, 0.85))
		st.set_normal(Vector3.UP)
		st.add_vertex(base - side)
		st.add_vertex(base + side)
		st.add_vertex(tip)
		st.set_color(Color(1.0, 1.0, 1.0))
		st.add_vertex(mid - side * 0.8)
		st.add_vertex(mid + side * 0.8)
		st.add_vertex(tip)
	st.generate_normals()
	_plant = st.commit()
	return _plant


static func pod_mesh() -> ArrayMesh:
	if _pod != null:
		return _pod
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.05
	stem.bottom_radius = 0.09
	stem.height = 0.85
	stem.radial_segments = 5
	st.append_from(stem, 0, Transform3D(Basis(), Vector3(0, 0.55, 0)))
	var bulb := SphereMesh.new()
	bulb.radius = 0.17
	bulb.height = 0.34
	bulb.radial_segments = 7
	bulb.rings = 4
	st.append_from(bulb, 0, Transform3D(Basis(), Vector3(0, 0.95, 0)))
	st.generate_normals()
	_pod = st.commit()
	return _pod


static func grass_mesh() -> ArrayMesh:
	if _grass != null:
		return _grass
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8181
	var blades := 5
	for i in blades:
		var a := rng.randf() * TAU
		var lean := rng.randf_range(0.1, 0.5)
		var h := rng.randf_range(0.3, 0.75)
		var w := rng.randf_range(0.015, 0.035)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * w
		var base := dir * rng.randf_range(0.0, 0.08)
		var tip := dir * lean + Vector3(0, h, 0)
		var mid := base.lerp(tip, 0.55) + side * 0.4
		st.set_color(Color(0.45, 0.55, 0.35))
		st.set_normal(Vector3.UP)
		st.add_vertex(base - side)
		st.add_vertex(base + side)
		st.set_color(Color(1.0, 1.0, 0.9))
		st.add_vertex(tip)
		st.set_color(Color(0.55, 0.65, 0.42))
		st.add_vertex(mid - side)
		st.add_vertex(mid + side)
		st.set_color(Color(1.0, 1.0, 0.95))
		st.add_vertex(tip)
	_grass = st.commit()
	return _grass


static func crystal_mesh() -> ArrayMesh:
	if (_crystal as ArrayMesh) != null:
		return _crystal
	# A crystal cluster, not a blade: six-sided shafts, each with a shoulder
	# and a faceted point, leaning out of a shared base.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3131
	for i in 6:
		var ang := float(i) / 6.0 * TAU + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(ang), 0, sin(ang))
		var tall := i == 0
		var h := (1.15 if tall else rng.randf_range(0.34, 0.8))
		var r := h * rng.randf_range(0.10, 0.16)
		var base := out * rng.randf_range(0.04, 0.26)
		var lean := out * h * rng.randf_range(0.06, 0.3)
		var shoulder := base + Vector3(0, h * 0.72, 0) + lean * 0.72
		var tip := base + Vector3(0, h, 0) + lean
		_crystal_prism(st, base, shoulder, r, r * 0.82, 6)
		_crystal_prism(st, shoulder, tip, r * 0.82, 0.0, 6)
		# a small chip of the same material at the foot of the big shaft
		if tall:
			for k in 3:
				var a2 := ang + rng.randf_range(-0.9, 0.9)
				var d2 := Vector3(cos(a2), 0, sin(a2))
				var b2 := d2 * rng.randf_range(0.16, 0.34)
				var h2 := rng.randf_range(0.18, 0.32)
				_crystal_prism(st, b2, b2 + d2 * 0.05 + Vector3(0, h2, 0), h2 * 0.34, 0.0, 6)
	_crystal = st.commit()
	return _crystal


## One faceted crystal shaft: a straight prism ring of triangles between two
## radii. Normals are generated per-face by the surface tool, so each facet
## catches the light separately instead of reading as one flat plate.
static func _crystal_prism(st: SurfaceTool, base: Vector3, tip: Vector3, r0: float, r1: float, sides: int) -> void:
	var axis := (tip - base).normalized()
	if axis.length() < 0.5:
		axis = Vector3.UP
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var p0 := base + (u * cos(a0) + v * sin(a0)) * r0
		var p1 := base + (u * cos(a1) + v * sin(a1)) * r0
		var q0 := tip + (u * cos(a0) + v * sin(a0)) * r1
		var q1 := tip + (u * cos(a1) + v * sin(a1)) * r1
		_tri(st, p0, p1, q1, Color.WHITE)
		_tri(st, p0, q1, q0, Color.WHITE)


static func trunk_mesh() -> ArrayMesh:
	if _trunk != null:
		return _trunk
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.11
	trunk.bottom_radius = 0.24
	trunk.height = 3.4
	trunk.radial_segments = 7
	st.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 1.7, 0)))
	for i in 2:
		var branch := CylinderMesh.new()
		branch.top_radius = 0.05
		branch.bottom_radius = 0.1
		branch.height = 1.2
		branch.radial_segments = 5
		var ang := 1.2 + float(i) * 2.4
		var b := Basis(Vector3(cos(ang), 0, sin(ang)).normalized(), 0.9)
		st.append_from(branch, 0, Transform3D(b, Vector3(cos(ang) * 0.35, 2.5, sin(ang) * 0.35)))
	_trunk = st.commit()
	return _trunk


static func canopy_mesh() -> ArrayMesh:
	if _canopy != null:
		return _canopy
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6262
	for i in 3:
		var blob := SphereMesh.new()
		blob.radius = rng.randf_range(0.9, 1.5)
		blob.height = blob.radius * 1.5
		blob.radial_segments = 8
		blob.rings = 5
		var ang := float(i) / 3.0 * TAU
		var r := 0.0 if i == 0 else rng.randf_range(0.5, 0.9)
		st.append_from(blob, 0, Transform3D(Basis(), Vector3(cos(ang) * r, 3.5 + rng.randf_range(-0.2, 0.5), sin(ang) * r)))
	_canopy = st.commit()
	return _canopy


static func prop_material() -> StandardMaterial3D:
	if _mat_rock != null:
		return _mat_rock
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	# rock surface break-up: normals and roughness only, so each planet keeps
	# its own stone colour from the vertex tint
	m.normal_enabled = true
	m.normal_texture = load("res://textures/rocky_terrain_nor_gl.jpg")
	m.normal_scale = 1.1
	m.roughness_texture = load("res://textures/rocky_terrain_rough.jpg")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.9, 0.9, 0.9)
	_mat_rock = m
	return m


static func flora_material() -> StandardMaterial3D:
	if _mat_flora != null:
		return _mat_flora
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_flora = m
	return m


static func make_multimesh(mesh: Mesh, xforms: Array, colors: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi
