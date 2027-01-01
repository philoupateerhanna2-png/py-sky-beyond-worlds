class_name BiomeFlora
extends RefCounted
## Plant and rock silhouettes that belong to one biome only, built in code.
## Volcanic: crystal spires, lichen rosettes. Oceanic: broad fronds, reed
## stands. Barren: dead snags, stacked rock spires.

const OWN_FLORA := ["volcanic", "oceanic", "barren"]

static var _cache := {}
static var _mats := {}


static func kinds(p: PlanetParams) -> Array:
	# order matters: entry 1 doubles as the harvestable plant
	match p.biome:
		"volcanic":
			return [
				_kind(_spire(), _mat("obsidian", Color(0.09, 0.05, 0.08), 0.12, 0.7, Color(1.0, 0.32, 0.05), 0.12), 16, 0.6, 2.4, 12.0, true),
				_kind(_lichen(), _mat("lichen", Color(0.85, 0.50, 0.08), 0.9, 0.0, Color(1.0, 0.45, 0.02), 0.55), 46, 0.5, 1.5, 4.0, false),
				_kind(_ember(), _mat("ember", Color(1.0, 0.42, 0.08), 0.3, 0.2, Color(1.0, 0.35, 0.03), 2.2), 6, 0.5, 1.2, 9.0, false),
			]
		"oceanic":
			return [
				_kind(_frond(), _mat("frond", Color(0.07, 0.36, 0.27), 0.6, 0.0, Color.BLACK, 0.0), 12, 0.8, 1.9, 13.0, true),
				_kind(_reed_stand(), _mat("reed", Color(0.45, 0.52, 0.20), 0.8, 0.0, Color.BLACK, 0.0), 30, 0.7, 1.4, 6.0, false),
			]
		_:
			return [
				_kind(_snag(), _mat("snag", Color(0.50, 0.46, 0.40), 0.95, 0.0, Color.BLACK, 0.0), 9, 0.7, 1.6, 12.0, true),
				_kind(_pebbles(), null, 34, 0.5, 1.4, 4.0, false),
				_kind(_rock_spire(), null, 5, 0.8, 2.6, 20.0, true),
			]


static func _kind(mesh: Mesh, mat: Material, count: int, lo: float, hi: float, clear: float, tall: bool) -> Dictionary:
	return {"mesh": mesh, "mat": mat, "count": count, "min": lo, "max": hi, "clear": clear, "tall": tall, "wet": 0.5, "tint": Color.WHITE}


static func _mat(key: String, c: Color, rough: float, metal: float, glow: Color, energy: float) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := MeshKit.material(c, rough, metal)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = energy
	_mats[key] = m
	return m


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		st.set_color(Color.WHITE)
		st.set_normal(n)
		st.set_uv(Vector2(v.x + v.z, v.y))
		st.add_vertex(v)


static func _prism(st: SurfaceTool, base: Vector3, tip: Vector3, r0: float, r1: float, sides: int, twist: float = 0.0) -> void:
	var axis := (tip - base).normalized()
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := axis.cross(u)
	for s in sides:
		var a := TAU * s / sides
		var b := TAU * (s + 1) / sides
		var p0 := base + (u * cos(a) + v * sin(a)) * r0
		var p1 := base + (u * cos(b) + v * sin(b)) * r0
		var q0 := tip + (u * cos(a + twist) + v * sin(a + twist)) * r1
		var q1 := tip + (u * cos(b + twist) + v * sin(b + twist)) * r1
		_tri(st, p0, p1, q1)
		_tri(st, p0, q1, q0)


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


static func _crystal_cluster(key: String, count: int, tall: float, seed_no: int) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var st := _begin()
	var rng := _rng(seed_no)
	for i in count:
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		var base := out * rng.randf_range(0.0, 0.45)
		var h := tall * (1.0 if i == 0 else rng.randf_range(0.3, 0.75))
		var lean := out * h * rng.randf_range(0.08, 0.4)
		var shoulder := base + (Vector3(0, h, 0) + lean) * 0.78
		var r := h * 0.085
		_prism(st, base, shoulder, r * 1.2, r, 5)
		_prism(st, shoulder, base + Vector3(0, h, 0) + lean, r, 0.0, 5)
	_cache[key] = st.commit()
	return _cache[key]


static func _spire() -> ArrayMesh:
	return _crystal_cluster("spire", 7, 2.6, 11)


static func _ember() -> ArrayMesh:
	return _crystal_cluster("ember", 5, 0.8, 23)


static func _lichen() -> ArrayMesh:
	if _cache.has("lichen"):
		return _cache["lichen"]
	var st := _begin()
	var rng := _rng(31)
	for i in 11:
		var c := Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.05, 0.14), rng.randf_range(-0.7, 0.7))
		var r := rng.randf_range(0.09, 0.24)
		for s in 9:
			var a := TAU * s / 9.0
			var b := TAU * (s + 1) / 9.0
			var ra := r * rng.randf_range(0.7, 1.25)
			_tri(st, c, c + Vector3(cos(a) * ra, -0.02, sin(a) * ra), c + Vector3(cos(b) * r, -0.02, sin(b) * r))
	_cache["lichen"] = st.commit()
	return _cache["lichen"]


static func _frond() -> ArrayMesh:
	# a short fibrous stem crowned with long arching blades
	if _cache.has("frond"):
		return _cache["frond"]
	var st := _begin()
	var rng := _rng(47)
	_prism(st, Vector3.ZERO, Vector3(0.1, 1.1, 0), 0.11, 0.07, 6)
	var crown := Vector3(0.1, 1.1, 0)
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var length := rng.randf_range(1.3, 2.0)
		var rise := rng.randf_range(0.5, 1.3)
		var prev := crown
		var pw := 0.04
		for k in range(1, 7):
			var t := k / 6.0
			var p := crown + out * length * t + Vector3(0, rise * t * (2.2 - 2.4 * t), 0)
			var w := 0.27 * sin(PI * minf(t * 0.92 + 0.04, 1.0))
			_tri(st, prev - side * pw, prev + Vector3(0, 0.05, 0), p + Vector3(0, 0.05, 0))
			_tri(st, prev - side * pw, p + Vector3(0, 0.05, 0), p - side * w)
			_tri(st, prev + Vector3(0, 0.05, 0), prev + side * pw, p + side * w)
			_tri(st, prev + Vector3(0, 0.05, 0), p + side * w, p + Vector3(0, 0.05, 0))
			prev = p
			pw = w
	_cache["frond"] = st.commit()
	return _cache["frond"]


static func _reed_stand() -> ArrayMesh:
	if _cache.has("reeds"):
		return _cache["reeds"]
	var st := _begin()
	var rng := _rng(53)
	for i in 16:
		var base := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var tip := base + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(1.0, 1.9), rng.randf_range(-0.2, 0.2))
		_prism(st, base, tip, 0.018, 0.006, 3)
		if i % 2 == 0:
			_prism(st, base.lerp(tip, 0.8), base.lerp(tip, 0.99), 0.045, 0.03, 5)
	_cache["reeds"] = st.commit()
	return _cache["reeds"]


static func _branch(st: SurfaceTool, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float, r: float, depth: int) -> void:
	var to := from + dir * length
	_prism(st, from, to, r, r * 0.6, 5)
	if depth <= 0:
		_prism(st, to, to + dir * length * 0.35, r * 0.6, 0.0, 4)
		return
	for i in 2:
		var turn := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.9), rng.randf_range(-1, 1)).normalized()
		_branch(st, rng, from.lerp(to, 1.0 if i == 0 else 0.65), (dir * 0.55 + turn).normalized(), length * rng.randf_range(0.55, 0.75), r * 0.55, depth - 1)


static func _snag() -> ArrayMesh:
	# bleached, leafless dead trunk
	if _cache.has("snag"):
		return _cache["snag"]
	var st := _begin()
	_branch(st, _rng(61), Vector3.ZERO, Vector3(0.12, 1.0, 0.05).normalized(), 1.7, 0.17, 3)
	_cache["snag"] = st.commit()
	return _cache["snag"]


static func _pebbles() -> ArrayMesh:
	if _cache.has("pebbles"):
		return _cache["pebbles"]
	var st := _begin()
	var rng := _rng(71)
	for i in 8:
		var c := Vector3(rng.randf_range(-0.9, 0.9), 0.0, rng.randf_range(-0.9, 0.9))
		var r := rng.randf_range(0.06, 0.2)
		_prism(st, c, c + Vector3(r * 0.2, r, 0), r * 1.3, r * 0.5, 5, 0.4)
		_prism(st, c + Vector3(r * 0.2, r, 0), c + Vector3(r * 0.2, r * 1.2, 0), r * 0.5, 0.0, 5)
	_cache["pebbles"] = st.commit()
	return _cache["pebbles"]


static func _rock_spire() -> ArrayMesh:
	# wind-cut hoodoo: irregular stacked drums, narrow waist, heavy cap
	if _cache.has("hoodoo"):
		return _cache["hoodoo"]
	var st := _begin()
	var rng := _rng(83)
	var at := Vector3.ZERO
	var radii := [1.0, 0.72, 0.78, 0.5, 0.56, 0.3, 0.55, 0.18]
	for i in radii.size() - 1:
		var next := at + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.45, 0.85), rng.randf_range(-0.12, 0.12))
		_prism(st, at, next, radii[i], radii[i + 1], 7, rng.randf_range(-0.3, 0.3))
		at = next
	_prism(st, at, at + Vector3(0, 0.3, 0), 0.18, 0.0, 7)
	_cache["hoodoo"] = st.commit()
	return _cache["hoodoo"]
