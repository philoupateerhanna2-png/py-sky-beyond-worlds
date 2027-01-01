class_name TerrainChunk
extends Node3D
## One streamed terrain tile: layered-noise mesh, trimesh collision, and the
## surface deposits that belong to it.

const CELLS := 20
const SIZE := 32.0
const CELL := SIZE / float(CELLS)

var coord: Vector2i
var planet: PlanetParams
var heights := PackedFloat32Array()
var _body: StaticBody3D


func build(p_planet: PlanetParams, p_coord: Vector2i, mats: Dictionary, mined: Dictionary, props_shadow: bool = false) -> void:
	planet = p_planet
	coord = p_coord
	position = Vector3(float(coord.x) * SIZE, 0.0, float(coord.y) * SIZE)
	var half := SIZE * 0.5
	var n := CELLS + 1
	heights.resize(n * n)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	verts.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	uvs.resize(n * n)

	var base_x := position.x - half
	var base_z := position.z - half

	# heights first (used for normals and collision)
	for iz in n:
		for ix in n:
			var wx := base_x + float(ix) * CELL
			var wz := base_z + float(iz) * CELL
			heights[iz * n + ix] = planet.height_at(wx, wz)

	var idx := 0
	for iz in n:
		for ix in n:
			var h := heights[iz * n + ix]
			var hl := heights[iz * n + max(ix - 1, 0)]
			var hr := heights[iz * n + min(ix + 1, n - 1)]
			var hd := heights[max(iz - 1, 0) * n + ix]
			var hu := heights[min(iz + 1, n - 1) * n + ix]
			var nrm := Vector3(hl - hr, 2.0 * CELL, hd - hu).normalized()
			var wx := base_x + float(ix) * CELL
			var wz := base_z + float(iz) * CELL
			var jitter := _hash01(ix, iz)
			verts[idx] = Vector3(float(ix) * CELL - half, h, float(iz) * CELL - half)
			normals[idx] = nrm
			colors[idx] = planet.color_at(h, nrm.y, jitter)
			uvs[idx] = Vector2(wx, wz) * 0.125
			idx += 1

	var indices := PackedInt32Array()
	indices.resize(CELLS * CELLS * 6)
	var k := 0
	for iz in CELLS:
		for ix in CELLS:
			var i0 := iz * n + ix
			var i1 := i0 + 1
			var i2 := i0 + n
			var i3 := i2 + 1
			indices[k] = i0
			indices[k + 1] = i2
			indices[k + 2] = i1
			indices[k + 3] = i1
			indices[k + 4] = i2
			indices[k + 5] = i3
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mats.get("terrain")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for i in indices.size():
		faces[i] = verts[indices[i]]
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(faces)
	var shape := CollisionShape3D.new()
	shape.shape = tri
	_body.add_child(shape)
	add_child(_body)

	_spawn_deposits(mined)
	if planet.biome == "earth":
		_spawn_earth(mats, props_shadow)
	elif planet.biome in BiomeFlora.OWN_FLORA:
		_spawn_props(props_shadow, mats)
		_spawn_biome_flora(mats, props_shadow)
	else:
		_spawn_props(props_shadow, mats)
		_scatter_cover(mats, props_shadow)


func _hash01(ix: int, iz: int) -> float:
	var v := int(coord.x) * 374761393 + int(coord.y) * 668265263 + ix * 1274126177 + iz * 2654435761
	v = (v ^ (v >> 13)) * 1274126177
	return float(abs(v % 100000)) / 100000.0


func _spawn_deposits(mined: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) * 31 + int(coord.x) * 73856093 + int(coord.y) * 19349663
	var count := int(round(rng.randf_range(2.0, 5.0) * planet.flora_density))
	count = clampi(count, 0, 9)
	if planet.biome == "earth":
		count = rng.randi_range(0, 2)
	var half := SIZE * 0.5 - 2.0
	for i in count:
		var id := "%d,%d,%d" % [coord.x, coord.y, i]
		if mined.has(id):
			continue
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var wx := position.x + lx
		var wz := position.z + lz
		var h := planet.height_at(wx, wz)
		if Vector2(wx, wz).length() < 14.0:
			continue
		if planet.has_water and h < planet.sea_level + 0.8:
			continue
		var roll := rng.randf()
		# every world carries all three; the one it is rich in comes up more
		# often, so the chart's "rich in" is a fact he can feel on the ground
		var ferrite_share := 0.42
		var carbon_share := 0.32
		match planet.rich_in:
			"ferrite":
				ferrite_share += 0.18
				carbon_share -= 0.09
			"carbon":
				carbon_share += 0.18
				ferrite_share -= 0.09
			"sodium":
				ferrite_share -= 0.09
				carbon_share -= 0.09
		var kind := "ferrite"
		if roll < ferrite_share:
			kind = "ferrite"
		elif roll < ferrite_share + carbon_share:
			kind = "carbon"
		else:
			kind = "sodium"
		var res := WorldResource.new()
		res.name = "Deposit_" + id
		res.setup(kind, id, planet, rng)
		res.position = Vector3(lx, h, lz)
		add_child(res)


func _spawn_props(props_shadow: bool = false, mats: Dictionary = {}) -> void:
	var rock_mat: Material = mats.get("rock")
	var flora_mat: Material = mats.get("flora")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) * 17 + int(coord.x) * 92837111 + int(coord.y) * 689287499
	var half := SIZE * 0.5
	var ground_h := planet.sea_level + 0.6

	# boulders and outcrops
	var bx: Array = []
	var bc: Array = []
	var bcount := 13
	for i in bcount:
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var h := planet.height_at(position.x + lx, position.z + lz)
		if planet.has_water and h < ground_h:
			continue
		var big := rng.randf() < 0.16
		if Vector2(position.x + lx, position.z + lz).length() < 14.0:
			continue
		var s := rng.randf_range(1.3, 2.3) if big else rng.randf_range(0.28, 0.95)
		var basis := Basis(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)).normalized(), rng.randf() * TAU)
		basis = basis.scaled(Vector3(s, s * rng.randf_range(0.6, 1.0), s * rng.randf_range(0.85, 1.25)))
		var t := Transform3D(basis, Vector3(lx, h + s * 0.22, lz))
		bx.append(t)
		var c := planet.rock.lerp(planet.sand, rng.randf_range(0.0, 0.18)).darkened(rng.randf_range(0.05, 0.35))
		bc.append(c)
	if not bx.is_empty():
		var mmi := Props.make_multimesh(Props.boulder_mesh(), bx, bc)
		mmi.material_override = rock_mat if rock_mat != null else Props.prop_material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if props_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)

	if planet.biome in BiomeFlora.OWN_FLORA:
		return

	# low shrubs in this world's leaf colour
	var shrubs: Array = []
	for i in clampi(int(round(9.0 * planet.flora_density)), 0, 18):
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var h := planet.height_at(position.x + lx, position.z + lz)
		if planet.has_water and h < ground_h:
			continue
		if Vector2(position.x + lx, position.z + lz).length() < 9.0:
			continue
		var s := rng.randf_range(0.5, 1.2)
		shrubs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), Vector3(lx, h, lz)))
	_add_mm(Foliage.bush(), shrubs, mats.get("leaves"), Color.WHITE, false, rng)

	# spore pods / alien bulbs
	var px: Array = []
	var pc: Array = []
	var pcount := clampi(int(round(3.0 * planet.flora_density)), 0, 6)
	var pod_col := Color.from_hsv(fposmod(planet.sky_top.h + 0.42, 1.0), 0.6, 0.95)
	for i in pcount:
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var h := planet.height_at(position.x + lx, position.z + lz)
		if planet.has_water and h < ground_h:
			continue
		var s := rng.randf_range(0.4, 0.8)
		px.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(lx, h, lz)))
		pc.append(pod_col.lerp(planet.ground_mid, rng.randf_range(0.0, 0.5)))
	if not px.is_empty():
		var pmi := Props.make_multimesh(Props.pod_mesh(), px, pc)
		pmi.material_override = flora_mat if flora_mat != null else Props.flora_material()
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pmi)


func _scatter_cover(mats: Dictionary, props_shadow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) * 53 + int(coord.x) * 435671 + int(coord.y) * 918273
	var half := SIZE * 0.5
	var ground_h := planet.sea_level + 0.7

	# glowing crystal formations
	var cx: Array = []
	var cc: Array = []
	var ccount := 2 if planet.flora_density > 0.3 else 1
	for i in ccount:
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var h := planet.height_at(position.x + lx, position.z + lz)
		if planet.has_water and h < ground_h:
			continue
		var s := rng.randf_range(0.6, 1.4)
		cx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(lx, h, lz)))
		cc.append(Color(1, 1, 1))
	if not cx.is_empty():
		var cmm := Props.make_multimesh(Props.crystal_mesh(), cx, cc)
		cmm.name = "CrystalFormation"
		cmm.add_to_group("crystals")
		cmm.material_override = mats.get("crystal")
		cmm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cmm)

	# alien woodland on the wetter biomes, in this world's leaf colour
	if planet.flora_density > 0.8:
		var trees: Array = [[], []]
		var trunks: Array = []
		for i in int(round(6.0 * planet.flora_density)):
			var lx := rng.randf_range(-half, half)
			var lz := rng.randf_range(-half, half)
			var wx := position.x + lx
			var wz := position.z + lz
			var s := rng.randf_range(0.7, 1.45)
			var yaw := rng.randf() * TAU
			var h := planet.height_at(wx, wz)
			if planet.has_water and h < ground_h:
				continue
			if planet.slope_at(wx, wz) < 0.9 or Vector2(wx, wz).length() < 17.0:
				continue
			if wz < 0.0 and wz > -80.0 and absf(wx) < 9.0 + absf(wz) * 0.15:
				continue
			var t := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(lx, h - 0.1, lz))
			trees[i % 2].append(t)
		var bark: Material = mats.get("trunk")
		for v in 2:
			_add_mm(Foliage.trunk(v), trees[v], bark, Color.WHITE, true, rng)
			_add_mm(Foliage.canopy(v), trees[v], mats.get("leaves"), Color.WHITE, true, rng)


func surface_height_local(lx: float, lz: float) -> float:
	return planet.height_at(position.x + lx, position.z + lz)


static var _bark: StandardMaterial3D
static var _leaves: Array = []


func _spawn_earth(mats: Dictionary, props_shadow: bool = false) -> void:
	# woodland, shrubs and weathered rock for the home world
	if _bark == null:
		_bark = StandardMaterial3D.new()
		_bark.albedo_texture = load("res://textures/rocky_terrain_diff.jpg")
		_bark.albedo_color = Color(0.45, 0.34, 0.24)
		_bark.uv1_triplanar = true
		_bark.uv1_scale = Vector3(1.6, 0.4, 1.6)
		_bark.roughness = 0.95
		_leaves = [
			Foliage.leaf_material(Color(0.42, 0.62, 0.22)),
			Foliage.leaf_material(Color(0.52, 0.66, 0.24)),
			Foliage.leaf_material(Color(0.26, 0.45, 0.27), true),
			Foliage.leaf_material(Color(0.32, 0.50, 0.28), true),
		]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) * 61 + int(coord.x) * 92837111 + int(coord.y) * 689287499
	var half := SIZE * 0.5
	var trees: Array = [[], [], [], []]
	var bushes: Array = []
	var rocks: Array = []
	for i in 70:
		var lx := rng.randf_range(-half, half)
		var lz := rng.randf_range(-half, half)
		var wx := position.x + lx
		var wz := position.z + lz
		var roll := rng.randf()
		var s := rng.randf_range(0.8, 1.35)
		var yaw := rng.randf() * TAU
		var h := planet.height_at(wx, wz)
		if h < 0.9 or Vector2(wx, wz).length() < 19.0:
			continue
		# keep the first view open: meadow and lake straight ahead
		if wz < 0.0 and wz > -110.0 and absf(wx) < 13.0 + absf(wz) * 0.18:
			continue
		if planet.slope_at(wx, wz) < 0.86:
			continue
		var g := planet.grove(wx, wz)
		if (g > 0.08 and roll < 0.42) or roll < 0.035:
			var pine := h > 14.0 or planet.grove(wz, wx) > 0.18
			var v := (2 if pine else 0) + (i % 2)
			trees[v].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), Vector3(lx, h - 0.1, lz)))
		elif roll > 0.88:
			bushes.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * 0.85, s)), Vector3(lx, h, lz)))
		elif roll > 0.83:
			var rs := rng.randf_range(0.2, 0.75)
			rocks.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(rs, rs * 0.7, rs * 1.2)), Vector3(lx, h + rs * 0.12, lz)))
	# broken rock on the slopes and crests: the meadow stays clear, but any
	# ground that climbs gets outcrops and boulder fields so a close hill is
	# stone and scree instead of a smooth green sheet
	for i in 120:
		var ox0 := rng.randf_range(-half, half)
		var oz0 := rng.randf_range(-half, half)
		var wx := position.x + ox0
		var wz := position.z + oz0
		var oh := planet.height_at(wx, wz)
		if oh < 5.0 or Vector2(wx, wz).length() < 16.0:
			continue
		if wz < 0.0 and wz > -60.0 and absf(wx) < 8.0 + absf(wz) * 0.12:
			continue
		var sl := planet.slope_at(wx, wz)
		var want := clampf((1.0 - sl) * 2.4, 0.0, 1.0) * 0.62 + clampf((oh - 10.0) / 34.0, 0.0, 1.0) * 0.38
		if rng.randf() > want:
			continue
		for k in rng.randi_range(1, 4):
			var dx := rng.randf_range(-2.0, 2.0)
			var dz := rng.randf_range(-2.0, 2.0)
			var bh := planet.height_at(wx + dx, wz + dz)
			var rs := rng.randf_range(0.5, 2.7)
			var yaw2 := rng.randf() * TAU
			var tilt := Basis(Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0)).normalized(), rng.randf_range(0.0, 0.3))
			var b := Basis(Vector3.UP, yaw2) * tilt
			b = b.scaled(Vector3(rs * rng.randf_range(0.8, 1.5), rs * rng.randf_range(0.45, 0.95), rs * rng.randf_range(0.8, 1.5)))
			rocks.append(Transform3D(b, Vector3(ox0 + dx, bh + rs * 0.16, oz0 + dz)))
	for v in 4:
		_add_mm(Foliage.trunk(v), trees[v], _bark, Color.WHITE, props_shadow, rng)
		_add_mm(Foliage.canopy(v), trees[v], _leaves[v], Color.WHITE, props_shadow, rng)
	_add_mm(Foliage.bush(), bushes, _leaves[0], Color.WHITE, props_shadow, rng)
	_add_mm(Props.boulder_mesh(), rocks, mats.get("rock"), Color(0.8, 0.78, 0.74), props_shadow, rng)


func _add_mm(mesh: Mesh, xf: Array, mat: Material, col: Color, shadows: bool, rng: RandomNumberGenerator) -> void:
	if xf.is_empty():
		return
	var colors: Array = []
	for i in xf.size():
		colors.append(col.darkened(rng.randf_range(0.0, 0.14)))
	var mm := Props.make_multimesh(mesh, xf, colors)
	mm.material_override = mat
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mm)


func _spawn_biome_flora(mats: Dictionary, props_shadow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) * 71 + int(coord.x) * 92837111 + int(coord.y) * 689287499
	var half := SIZE * 0.5
	for kind in BiomeFlora.kinds(planet):
		var xf: Array = []
		for i in int(kind["count"]):
			var lx := rng.randf_range(-half, half)
			var lz := rng.randf_range(-half, half)
			var wx := position.x + lx
			var wz := position.z + lz
			var s := rng.randf_range(kind["min"], kind["max"])
			var yaw := rng.randf() * TAU
			var h := planet.height_at(wx, wz)
			if planet.has_water and h < planet.sea_level + float(kind["wet"]):
				continue
			var r := Vector2(wx, wz).length()
			if r < float(kind["clear"]):
				continue
			# keep the tall pieces out of the landing view
			if kind["tall"] and wz < 0.0 and wz > -60.0 and absf(wx) < 7.0 + absf(wz) * 0.12:
				continue
			xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.85, 1.25), s)), Vector3(lx, h - 0.05, lz)))
		var mat: Material = mats.get("rock") if kind["mat"] == null else kind["mat"]
		_add_mm(kind["mesh"], xf, mat, kind["tint"], kind["tall"] and props_shadow, rng)
