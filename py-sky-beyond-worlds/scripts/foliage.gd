class_name Foliage
extends RefCounted
## Procedural vegetation: leaf-card trees and bushes. The leaf texture is
## painted in code, so no art is imported.

static var _leaf_tex: ImageTexture
static var _needle_tex: ImageTexture
static var _cache := {}


static func leaf_texture(needles: bool = false) -> ImageTexture:
	if needles and _needle_tex != null:
		return _needle_tex
	if not needles and _leaf_tex != null:
		return _leaf_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.6, 0.65, 0.5, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 if needles else 33
	var count := 150 if needles else 70
	for i in count:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * 0.42 * n
		var c := Vector2(n * 0.5, n * 0.5) + Vector2(cos(ang), sin(ang)) * rad
		var la := rng.randf() * TAU
		var axis := Vector2(cos(la), sin(la))
		var lw := rng.randf_range(1.2, 2.0) if needles else rng.randf_range(3.5, 6.0)
		var ll := rng.randf_range(9.0, 15.0) if needles else rng.randf_range(7.0, 11.0)
		var v := rng.randf_range(0.6, 1.0)
		var col := Color(v * rng.randf_range(0.8, 1.0), v, v * rng.randf_range(0.6, 0.85), 1.0)
		var reach := int(ll) + 1
		for dy in range(-reach, reach + 1):
			for dx in range(-reach, reach + 1):
				var x := int(c.x) + dx
				var y := int(c.y) + dy
				if x < 0 or y < 0 or x >= n or y >= n:
					continue
				var d := Vector2(dx, dy)
				var u := d.dot(axis) / ll
				var w := d.dot(Vector2(-axis.y, axis.x)) / lw
				if u * u + w * w <= 1.0:
					var rib := 1.12 if absf(w) < 0.18 else 1.0
					img.set_pixel(x, y, Color(col.r * rib, col.g * rib, col.b * rib, 1.0))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	if needles:
		_needle_tex = t
	else:
		_leaf_tex = t
	return t


static func leaf_material(tint: Color, needles: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = leaf_texture(needles)
	m.albedo_color = tint
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.85
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.backlight_enabled = true
	m.backlight = tint * 0.45
	return m


static func _card(st: SurfaceTool, pos: Vector3, out: Vector3, size: float, rng: RandomNumberGenerator, shade: float) -> void:
	var face := (out + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)) * 0.7).normalized()
	var a := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized()
	var b := face.cross(a).normalized()
	var r := rng.randf() * TAU
	var u := (a * cos(r) + b * sin(r)) * size * 0.5
	var v := (b * cos(r) - a * sin(r)) * size * 0.5
	var corners := [pos - u - v, pos + u - v, pos + u + v, pos - u + v]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var nrm := (out + Vector3(0, 0.35, 0)).normalized()
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(shade, shade, shade))
		st.set_normal(nrm)
		st.set_uv(uvs[i])
		st.add_vertex(corners[i])


static func canopy(variant: int) -> ArrayMesh:
	# variant 0..1 broadleaf, 2..3 conifer
	var key := "canopy%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + variant * 31
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if variant < 2:
		var clumps: Array = [Vector3(0, 4.4, 0)]
		for i in 7:
			var a := float(i) / 7.0 * TAU + rng.randf()
			clumps.append(Vector3(cos(a) * rng.randf_range(0.9, 1.8), rng.randf_range(3.3, 5.2), sin(a) * rng.randf_range(0.9, 1.8)))
		clumps.append(Vector3(0.2, 5.5, -0.2))
		for c in clumps:
			for i in 55:
				var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
				var p: Vector3 = c + d * rng.randf_range(0.35, 1.05)
				var out := ((p - Vector3(0, 4.1, 0)).normalized() + d).normalized()
				_card(st, p, out, rng.randf_range(0.5, 0.8), rng, clampf(0.55 + (p.y - 3.0) * 0.18, 0.5, 1.0))
	else:
		var tiers := 11
		for t in tiers:
			var f := float(t) / float(tiers - 1)
			var y := 1.5 + f * 5.6
			var rad := lerpf(1.9, 0.18, f) * rng.randf_range(0.9, 1.1)
			var cards := int(lerpf(34.0, 9.0, f))
			for i in cards:
				var a := float(i) / float(cards) * TAU + rng.randf_range(-0.2, 0.2)
				var k := rng.randf_range(0.3, 1.0)
				var p := Vector3(cos(a) * rad * k, y + rng.randf_range(-0.25, 0.25) - k * 0.3, sin(a) * rad * k)
				_card(st, p, Vector3(cos(a), 0.55, sin(a)).normalized(), rng.randf_range(0.55, 0.9), rng, 0.5 + k * 0.5)
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func trunk(variant: int) -> ArrayMesh:
	var key := "trunk%d" % variant
	if _cache.has(key):
		return _cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var main := CylinderMesh.new()
	main.radial_segments = 8
	main.rings = 2
	main.top_radius = 0.1 if variant < 2 else 0.04
	main.bottom_radius = 0.28 if variant < 2 else 0.22
	main.height = 4.2 if variant < 2 else 6.6
	st.append_from(main, 0, Transform3D(Basis(), Vector3(0, main.height * 0.5 - 0.15, 0)))
	if variant < 2:
		for i in 4:
			var br := CylinderMesh.new()
			br.radial_segments = 5
			br.top_radius = 0.03
			br.bottom_radius = 0.09
			br.height = 1.9
			var a := float(i) / 4.0 * TAU + float(variant)
			var dir := Vector3(cos(a), 1.1, sin(a)).normalized()
			var b := Basis(Quaternion(Vector3.UP, dir))
			st.append_from(br, 0, Transform3D(b, Vector3(0, 2.6 + float(i) * 0.25, 0) + dir * 0.9))
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


static func bush() -> ArrayMesh:
	if _cache.has("bush"):
		return _cache["bush"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5151
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 70:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 1), rng.randf_range(-1, 1)).normalized()
		var p := Vector3(d.x * 0.65, 0.2 + d.y * 0.6, d.z * 0.65) * rng.randf_range(0.55, 1.0)
		_card(st, p, d, rng.randf_range(0.35, 0.55), rng, 0.55 + d.y * 0.45)
	var mesh := st.commit()
	_cache["bush"] = mesh
	return mesh
