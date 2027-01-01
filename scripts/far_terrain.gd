class_name FarTerrain
extends Node3D
## Low-detail landscape out to the horizon, so ridges layer into the haze
## beyond the streamed chunks. Fragments near the camera are discarded.

const EXTENT := 1280.0
const CELLS := 256

var planet: PlanetParams
var player: Node3D
var material: ShaderMaterial
var _mesh: MeshInstance3D
var _trees: MultiMeshInstance3D
var _centre := Vector2(1e9, 1e9)


func setup(p_planet: PlanetParams, p_player: Node3D, base_mat: ShaderMaterial, cut: float) -> void:
	planet = p_planet
	player = p_player
	material = base_mat.duplicate()
	material.set_shader_parameter("cut_radius", cut)
	material.set_shader_parameter("fog_density", planet.fog_density * 0.5)
	# ranges fade into each other rather than all washing out at once
	material.set_shader_parameter("fog_max", 0.66)
	material.set_shader_parameter("fog_falloff", 1.15)
	material.set_shader_parameter("rock_slope", 0.16)
	_mesh = MeshInstance3D.new()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)


func set_cut(cut: float) -> void:
	material.set_shader_parameter("cut_radius", cut)


func _process(_delta: float) -> void:
	if planet == null or player == null:
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	if p.distance_to(_centre) < 96.0:
		return
	_centre = p.snapped(Vector2(64, 64))
	_build()


func _build() -> void:
	var n := CELLS + 1
	var cell := EXTENT / CELLS
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var hs := PackedFloat32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	hs.resize(n * n)
	var x0 := _centre.x - EXTENT * 0.5
	var z0 := _centre.y - EXTENT * 0.5
	for iz in n:
		for ix in n:
			hs[iz * n + ix] = planet.height_at(x0 + ix * cell, z0 + iz * cell)
	for iz in n:
		for ix in n:
			var i := iz * n + ix
			var h := hs[i]
			var nrm := Vector3(hs[iz * n + maxi(ix - 1, 0)] - hs[iz * n + mini(ix + 1, n - 1)], 2.0 * cell, hs[maxi(iz - 1, 0) * n + ix] - hs[mini(iz + 1, n - 1) * n + ix]).normalized()
			verts[i] = Vector3(x0 + ix * cell, h - 0.4, z0 + iz * cell)
			norms[i] = nrm
			cols[i] = planet.color_at(h, nrm.y, 0.5)
	var idx := PackedInt32Array()
	for iz in CELLS:
		for ix in CELLS:
			var a := iz * n + ix
			idx.append_array([a, a + n, a + 1, a + 1, a + n, a + n + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.mesh = mesh
	_mesh.material_override = material
	if planet.biome == "earth":
		_build_forests()


## A fir in three tiers plus a trunk, with its own lit and shaded sides baked
## into vertex colour so a forest at this distance has form instead of cards.
static func tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiers := [[2.5, 5.2, 0.5], [1.85, 4.2, 3.1], [1.15, 3.1, 5.5]]
	for t in tiers:
		var r: float = t[0]
		var hh: float = t[1]
		var y0: float = t[2]
		var seg := 7
		for i in seg:
			var a0 := TAU * float(i) / float(seg)
			var a1 := TAU * float(i + 1) / float(seg)
			var p0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y0, sin(a1) * r)
			var tip := Vector3(0.0, y0 + hh, 0.0)
			var n := (p1 - p0).cross(tip - p0).normalized()
			var lit := clampf(0.45 + n.x * 0.42 + n.z * 0.2, 0.0, 1.0)
			var shade := Color(0.45, 0.55, 0.45).lerp(Color(1.25, 1.2, 1.05), lit)
			var lower := shade * Color(0.72, 0.78, 0.72, 1.0)
			for v in [[p0, lower], [p1, lower], [tip, shade]]:
				st.set_color(v[1])
				st.set_normal(n)
				st.add_vertex(v[0])
	for i in 5:
		var a0 := TAU * float(i) / 5.0
		var a1 := TAU * float(i + 1) / 5.0
		var b0 := Vector3(cos(a0) * 0.28, 0.0, sin(a0) * 0.28)
		var b1 := Vector3(cos(a1) * 0.28, 0.0, sin(a1) * 0.28)
		var t0 := Vector3(cos(a0) * 0.22, 1.2, sin(a0) * 0.22)
		var t1 := Vector3(cos(a1) * 0.22, 1.2, sin(a1) * 0.22)
		var n := (b1 - b0).cross(t0 - b0).normalized()
		for v in [[b0, Color(0.5, 0.42, 0.34)], [b1, Color(0.5, 0.42, 0.34)], [t0, Color(0.62, 0.53, 0.42)], [b1, Color(0.5, 0.42, 0.34)], [t1, Color(0.62, 0.53, 0.42)], [t0, Color(0.62, 0.53, 0.42)]]:
			st.set_color(v[1])
			st.set_normal(n)
			st.add_vertex(v[0])
	return st.commit()


func _build_forests() -> void:
	if _trees != null:
		_trees.queue_free()
	var cone := tree_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = planet.seed_value + 5
	var xf: Array = []
	var col: Array = []
	for i in 9000:
		var x := _centre.x + rng.randf_range(-420, 420)
		var z := _centre.y + rng.randf_range(-420, 420)
		var d := Vector2(x, z).distance_to(_centre)
		if d < 105.0 or planet.grove(x, z) < 0.12:
			continue
		var h := planet.height_at(x, z)
		if h < 1.5 or h > 40.0:
			continue
		var s := rng.randf_range(0.55, 1.25)
		var spin := rng.randf() * TAU
		xf.append(Transform3D(Basis(Vector3.UP, spin).scaled(Vector3(s, s, s)), Vector3(x, h - 0.3, z)))
		col.append(Color(0.34, 0.52, 0.26).lerp(Color(0.52, 0.62, 0.32), rng.randf()).lerp(planet.fog_color, clampf((d - 80.0) / 650.0, 0.0, 0.72)))
	_trees = Props.make_multimesh(cone, xf, col)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	_trees.material_override = m
	_trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trees)
