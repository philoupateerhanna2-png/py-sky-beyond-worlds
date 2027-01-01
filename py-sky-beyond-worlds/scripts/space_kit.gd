class_name SpaceKit
extends RefCounted
## Renders planets as seen from orbit, straight from their generator data:
## a globe map for 3D spheres and a lit disc for flat interface art.

static var _globes := {}
static var _discs := {}


static func _surface(p: PlanetParams, noise: FastNoiseLite, cloud: FastNoiseLite, d: Vector3) -> Color:
	var h := noise.get_noise_3dv(d * 100.0)
	var sea := 0.02 if p.has_water else -2.0
	if p.biome == "oceanic":
		sea = 0.22
	var c: Color
	if h < sea:
		c = p.water_color.darkened(clampf((sea - h) * 1.2, 0.0, 0.5))
	elif h < sea + 0.04:
		c = p.sand
	else:
		var t := clampf((h - sea) * 2.4, 0.0, 1.0)
		c = p.ground_low.lerp(p.ground_mid, t)
		if t > 0.6:
			c = c.lerp(p.ground_high, (t - 0.6) * 2.5)
		if p.biome == "earth":
			var dry := clampf(noise.get_noise_3dv(d * 55.0 + Vector3(40, 9, 3)) * 2.2, 0.0, 1.0)
			c = c.lerp(Color(0.62, 0.50, 0.28), dry)
	if (p.biome == "earth" or p.biome == "frozen") and absf(d.y) > 0.84 + h * 0.12:
		c = Color(0.93, 0.95, 0.97)
	if p.biome != "barren":
		var cl := clampf(cloud.get_noise_3dv(Vector3(d.x, d.y * 2.4, d.z) * 100.0) * 2.2 - 0.25, 0.0, 0.85)
		c = c.lerp(Color(0.95, 0.96, 0.98).lerp(p.sky_horizon, 0.3), cl)
	return c


static func _noises(p: PlanetParams) -> Array:
	var a := FastNoiseLite.new()
	a.seed = p.seed_value + 3
	a.frequency = 0.014
	a.fractal_octaves = 5
	var b := FastNoiseLite.new()
	b.seed = p.seed_value + 11
	b.frequency = 0.018
	b.fractal_octaves = 4
	b.domain_warp_enabled = true
	b.domain_warp_amplitude = 24.0
	return [a, b]


static func globe(p: PlanetParams) -> ImageTexture:
	if _globes.has(p.seed_value):
		return _globes[p.seed_value]
	var w := 384
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var n := _noises(p)
	for y in h:
		var lat := PI * (0.5 - (y + 0.5) / h)
		for x in w:
			var lon := TAU * (x + 0.5) / w
			img.set_pixel(x, y, _surface(p, n[0], n[1], Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_globes[p.seed_value] = t
	return t


static func disc(p: PlanetParams, size: int = 96) -> ImageTexture:
	var key := "%d_%d" % [p.seed_value, size]
	if _discs.has(key):
		return _discs[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var n := _noises(p)
	var light := Vector3(-0.6, 0.45, 0.66).normalized()
	var half := size * 0.5
	for y in size:
		for x in size:
			var u := (x + 0.5 - half) / (half - 1.0)
			var v := (half - y - 0.5) / (half - 1.0)
			var r2 := u * u + v * v
			if r2 > 1.0:
				continue
			var d := Vector3(u, v, sqrt(1.0 - r2))
			var c := _surface(p, n[0], n[1], d)
			var lit := clampf(d.dot(light), 0.0, 1.0)
			var out := c * (0.1 + 1.05 * lit)
			out = out.lerp(p.sky_horizon, pow(1.0 - d.z, 2.5) * 0.7 * (0.3 + lit))
			out.a = clampf((1.0 - sqrt(r2)) * half, 0.0, 1.0)
			img.set_pixel(x, y, out)
	var t := ImageTexture.create_from_image(img)
	_discs[key] = t
	return t
