class_name GrassField
extends Node3D
## Dense ground cover that follows the astronaut: small tiles of grass clumps
## (and wild flowers) built around the camera and recycled behind it.

const TILE := 8.0
const SHADER := preload("res://shaders/grass.gdshader")

var planet: PlanetParams
var player: Node3D
var radius := 40.0
var spacing := 0.5
var _tiles := {}
var _mat: ShaderMaterial
var _flower_mat: StandardMaterial3D
var _clump: ArrayMesh
var _flower: ArrayMesh
var _flowers := false


func setup(p_planet: PlanetParams, p_player: Node3D) -> void:
	planet = p_planet
	player = p_player
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var leaf := planet.foliage_color()
	var base := planet.ground_low.lerp(leaf, 0.35).darkened(0.4)
	var tip := leaf.lerp(planet.ground_mid, 0.2).lightened(0.12)
	if planet.biome == "earth":
		base = Color(0.13, 0.22, 0.06)
		tip = Color(0.52, 0.66, 0.24)
		_flowers = true
	_mat.set_shader_parameter("base_color", base)
	_mat.set_shader_parameter("tip_color", tip)
	_mat.set_shader_parameter("fog_color", planet.sky_horizon.lerp(planet.fog_color, 0.6))
	_mat.set_shader_parameter("fog_density", planet.fog_density * 1.15)
	_clump = _make_reeds() if planet.biome == "oceanic" else _make_clump()
	_flower = _make_flower()
	_flower_mat = StandardMaterial3D.new()
	_flower_mat.vertex_color_use_as_albedo = true
	_flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flower_mat.roughness = 0.8
	set_quality(1)


func set_quality(level: int) -> void:
	radius = [24.0, 40.0, 56.0][clampi(level, 0, 2)]
	spacing = [0.75, 0.5, 0.42][clampi(level, 0, 2)]
	for t in _tiles.values():
		t.queue_free()
	_tiles.clear()
	_mat.set_shader_parameter("fade_start", radius * 0.68)
	_mat.set_shader_parameter("fade_end", radius - 2.0)


func _process(_delta: float) -> void:
	if planet == null or player == null or planet.flora_density < 0.3 or planet.biome == "volcanic" or planet.biome == "barren":
		return
	var p := player.global_position
	var pc := Vector2i(int(floor(p.x / TILE)), int(floor(p.z / TILE)))
	var reach := int(ceil(radius / TILE))
	var budget := 4 if _tiles.size() > 20 else 200
	for ring in reach + 1:
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring or budget <= 0:
					continue
				var c := pc + Vector2i(dx, dz)
				if _tiles.has(c) or Vector2(dx, dz).length() * TILE > radius + TILE:
					continue
				_tiles[c] = _build_tile(c)
				budget -= 1
	for c in _tiles.keys():
		if Vector2(c - pc).length() * TILE > radius + TILE * 2.0:
			_tiles[c].queue_free()
			_tiles.erase(c)


func _build_tile(c: Vector2i) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(c.x * TILE, 0, c.y * TILE)
	add_child(node)
	var rng := RandomNumberGenerator.new()
	rng.seed = planet.seed_value * 977 + c.x * 73856093 + c.y * 19349663
	# coarse height grid, interpolated per clump
	var g := 9
	var hs := PackedFloat32Array()
	hs.resize(g * g)
	for iz in g:
		for ix in g:
			hs[iz * g + ix] = planet.height_at(node.position.x + ix, node.position.z + iz)
	var xf: Array = []
	var col: Array = []
	var fx: Array = []
	var fc: Array = []
	var n := int(TILE / spacing * sqrt(clampf(planet.flora_density, 0.12, 1.0)))
	if planet.biome == "oceanic":
		n = int(n * 0.55)
	for iz in n:
		for ix in n:
			var lx := (ix + rng.randf()) * TILE / n
			var lz := (iz + rng.randf()) * TILE / n
			var gx := mini(int(lx), g - 2)
			var gz := mini(int(lz), g - 2)
			var tx := lx - gx
			var tz := lz - gz
			var h00 := hs[gz * g + gx]
			var h10 := hs[gz * g + gx + 1]
			var h01 := hs[(gz + 1) * g + gx]
			var h11 := hs[(gz + 1) * g + gx + 1]
			var h := lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)
			if planet.has_water and h < planet.sea_level + 0.7:
				continue
			if absf(h10 - h00) > 0.75 or absf(h01 - h00) > 0.75:
				continue
			var patch := 0.5 + 0.5 * sin((node.position.x + lx) * 0.19) * sin((node.position.z + lz) * 0.23)
			var s := rng.randf_range(0.65, 1.1) * (0.7 + patch * 0.6)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(lx, h - 0.03, lz)))
			col.append(Color(1, 1, 1).lerp(Color(1.25, 1.05, 0.7), rng.randf() * (1.0 - patch)))
			if _flowers and patch > 0.72 and rng.randf() < 0.07:
				var fs := rng.randf_range(0.7, 1.2)
				fx.append(Transform3D(Basis().scaled(Vector3(fs, fs, fs)), Vector3(lx + 0.1, h, lz)))
				fc.append(Color(0.95, 0.93, 0.85) if rng.randf() < 0.6 else Color(0.95, 0.72, 0.12))
	if not xf.is_empty():
		var mm := Props.make_multimesh(_clump, xf, col)
		mm.material_override = _mat
		mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mm)
	if not fx.is_empty():
		var fm := Props.make_multimesh(_flower, fx, fc)
		fm.material_override = _flower_mat
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(fm)
	return node


func _make_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for i in 11:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * rng.randf_range(0.012, 0.024)
		var base := Vector3(rng.randf_range(-0.28, 0.28), 0, rng.randf_range(-0.28, 0.28))
		var hgt := rng.randf_range(0.18, 0.5)
		var mid := base + dir * 0.05 + Vector3(0, hgt * 0.6, 0)
		var tip := base + dir * rng.randf_range(0.1, 0.24) + Vector3(0, hgt, 0)
		var pts := [base - side, base + side, mid + side * 0.7, base - side, mid + side * 0.7, mid - side * 0.7, mid - side * 0.7, mid + side * 0.7, tip]
		var hs := [0.0, 0.0, 0.6, 0.0, 0.6, 0.6, 0.6, 0.6, 1.0]
		for k in 9:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0, hs[k]))
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[k])
	return st.commit()


## Oceanic ground cover: stands of tall, stiff reeds with dark seed heads.
func _make_reeds() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4545
	for i in 9:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.014
		var base := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
		var hgt := rng.randf_range(0.45, 0.95)
		var tip := base + dir * rng.randf_range(0.02, 0.09) + Vector3(0, hgt, 0)
		var head_a := base.lerp(tip, 0.82)
		var pts := [base - side, base + side, tip]
		var hs := [0.0, 0.0, 1.0]
		if i % 3 == 0:
			pts.append_array([head_a - side * 2.6, head_a + side * 2.6, tip, head_a - side * 2.6, head_a + Vector3(0, -0.07, 0), head_a + side * 2.6])
			hs.append_array([0.05, 0.05, 0.1, 0.05, 0.0, 0.05])
		for k in pts.size():
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0, hs[k]))
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[k])
	return st.commit()


func _make_flower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.36
	for i in 6:
		var a := float(i) / 6.0 * TAU
		var b := a + 0.75
		for v in [Vector3(0, y, 0), Vector3(cos(a) * 0.055, y + 0.012, sin(a) * 0.055), Vector3(cos(b) * 0.055, y + 0.012, sin(b) * 0.055)]:
			st.set_color(Color.WHITE)
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()
