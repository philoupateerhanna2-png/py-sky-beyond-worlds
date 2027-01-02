class_name PlanetParams
extends RefCounted
## Procedural planet definition. Every visual and terrain property derives from
## the planet seed, so two seeds never share a palette, atmosphere or profile.

const BIOMES := ["verdant", "desert", "frozen", "volcanic", "toxic", "barren", "oceanic"]
const EARTH_SEED := 424242

const SYL_A := ["Py", "Kae", "Vor", "Nyx", "Zel", "Ori", "Tha", "Mir", "Xen", "Aqu", "Sol", "Dra", "Ely", "Kri", "Ono", "Vex"]
const SYL_B := ["ra", "lon", "dis", "mar", "tha", "vex", "nor", "sul", "ki", "dra", "pha", "zil", "mos", "tir"]
const SYL_C := ["", "", "", "-9", "-IV", "-Prime", "-Minor", "-X", " IV", "-C"]

var seed_value: int = 0
var planet_name: String = "Unnamed"
var biome: String = "verdant"
var height_scale: float = 42.0
var roughness: float = 1.0
var sea_level: float = 0.0
var has_water: bool = true
var gravity: float = 16.0

var ground_low: Color = Color(0.24, 0.33, 0.19)
var ground_mid: Color = Color(0.31, 0.44, 0.22)
var ground_high: Color = Color(0.58, 0.55, 0.44)
var rock: Color = Color(0.33, 0.31, 0.29)
var sand: Color = Color(0.72, 0.68, 0.52)
var water_color: Color = Color(0.09, 0.33, 0.52)
var sky_top: Color = Color(0.09, 0.19, 0.45)
var sky_horizon: Color = Color(0.66, 0.79, 0.94)
var sun_color: Color = Color(1.0, 0.95, 0.86)
var fog_color: Color = Color(0.62, 0.75, 0.88)
var fog_density: float = 0.0030
var sun_energy: float = 1.15
var sun_elevation: float = 34.0
var sun_azimuth: float = 45.0
var flora_density: float = 1.0
var fauna_density: float = 1.0
var hazard: String = "none"
var hazard_damage: float = 0.0
var weather: String = "clear"
var temperature_c: int = 18
var atmosphere: String = "Stable"

## Surface radius implied by the surface gravity, for a rocky body of 5,500
## kg/m3: g = (4/3) pi G rho R, so R = 3g / (4 pi G rho) = 650 km per m/s2.
## The gravity is what the game plays with; the radius follows from it.
## Surface pressure, in kPa, for the sky this world has. These are stated
## values, not a simulation: a barometric model needs an atmosphere column the
## game does not carry, so the number is a claim the world is consistent with,
## and the composition beside it is the same claim in another form.
func pressure_kpa() -> float:
	match atmosphere:
		"Breathable":
			return 101.3
		"Dense, humid":
			return 168.0
		"Arid dust":
			return 42.0
		"Thin, frozen":
			return 8.0
		"Sulphur haze":
			return 96.0
		"Toxic spores":
			return 88.0
		"None":
			return 0.0
	return 60.0


func composition() -> String:
	match atmosphere:
		"Breathable":
			return "N2 78 O2 21 Ar 1"
		"Dense, humid":
			return "N2 74 O2 22 H2O 3"
		"Arid dust":
			return "CO2 70 N2 28 Ar 2"
		"Thin, frozen":
			return "CO2 95 N2 4 Ar 1"
		"Sulphur haze":
			return "CO2 60 N2 27 SO2 12"
		"Toxic spores":
			return "N2 60 O2 12 CH4 8 org 20"
		"None":
			return "trace"
	return "N2 78%, O2 21%"


func radius_km() -> float:
	return gravity * 650.0


## The star's class, read off the colour of its light. Indicative only: this is
## a label derived from a tint, not a spectrum.
func star_class() -> String:
	var warm := sun_color.r - sun_color.b
	if warm > 0.22:
		return "M (red dwarf)"
	if warm > 0.08:
		return "K (orange)"
	if warm > -0.02:
		return "G (yellow)"
	if warm > -0.10:
		return "F (white)"
	return "A (blue-white)"


## Which of the three surface materials this world is richest in. Every world
## carries all three; the chart names the one worth coming here for.
var rich_in: String = "ferrite"

var landing_level := 0.0
var _n_base: FastNoiseLite
var _n_mount: FastNoiseLite
var _n_detail: FastNoiseLite


static func create(s: int) -> PlanetParams:
	var p := PlanetParams.new()
	p.build(s)
	return p


func build(s: int) -> void:
	seed_value = s
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s)
	if s == EARTH_SEED:
		_apply_earth(rng)
		apply_temperature_hazard()
		_setup_noise()
		return
	biome = BIOMES[int(abs(s)) % BIOMES.size()]
	planet_name = _make_name(rng)
	var ores := ["ferrite", "carbon", "sodium"]
	rich_in = String(ores[rng.randi() % ores.size()])
	_apply_biome(rng)
	_apply_jitter(rng)
	_boost_saturation()
	apply_temperature_hazard()
	_setup_noise()
	landing_level = sea_level + maxf(4.0, height_scale * 0.16)


## What the suit actually feels. The temperature on the card is the reason for
## the hazard, not a decoration next to it: below -20 C the cold starts biting,
## above 40 C the heat does, and the further past the line the faster it bites.
## The two anchors are the old hand-set values (a 48 C desert cost 0.7 a second,
## a 71 C volcanic world 1.2, a -54 C frozen world 0.5), so the numbers he has
## been playing against do not move, they are just explained now.
func apply_temperature_hazard() -> void:
	var t: float = float(temperature_c)
	if t >= 40.0:
		hazard = "heat"
		hazard_damage = snappedf(0.53 + 0.0217 * (t - 40.0), 0.01)
	elif t <= -20.0:
		hazard = "cold"
		hazard_damage = snappedf(0.0147 * (-20.0 - t), 0.01)
	else:
		hazard = "none"
		hazard_damage = 0.0


## How the hazard reads on the planet card: the word and what it costs.
func hazard_text() -> String:
	if hazard_damage <= 0.0:
		return "None"
	return "%s - suit damage %.2f/s" % [hazard.capitalize(), hazard_damage]


func _apply_earth(rng: RandomNumberGenerator) -> void:
	# Earth is hand authored, not rolled: the first thing the player sees
	planet_name = "Earth"
	biome = "earth"
	rich_in = "carbon"
	height_scale = 36.0
	roughness = 1.0
	sea_level = 0.0
	has_water = true
	gravity = 9.8
	ground_low = Color(0.20, 0.31, 0.15)
	ground_mid = Color(0.32, 0.46, 0.21)
	ground_high = Color(0.52, 0.50, 0.42)
	rock = Color(0.36, 0.34, 0.32)
	sand = Color(0.76, 0.70, 0.54)
	water_color = Color(0.05, 0.24, 0.42)
	sky_top = Color(0.16, 0.38, 0.72)
	sky_horizon = Color(0.66, 0.80, 0.94)
	sun_color = Color(1.0, 0.96, 0.88)
	fog_color = Color(0.68, 0.79, 0.90)
	fog_density = 0.0026
	sun_energy = 1.25
	sun_elevation = 34.0
	sun_azimuth = -78.0
	flora_density = 1.7
	fauna_density = 1.3
	hazard = "none"
	hazard_damage = 0.0
	weather = "clear"
	temperature_c = 18
	atmosphere = "Breathable"


func _make_name(rng: RandomNumberGenerator) -> String:
	var a: String = SYL_A[rng.randi() % SYL_A.size()]
	var b: String = SYL_B[rng.randi() % SYL_B.size()]
	var c: String = SYL_C[rng.randi() % SYL_C.size()]
	var n := a + b + c
	if rng.randf() < 0.22:
		n += " " + SYL_B[rng.randi() % SYL_B.size()].capitalize()
	return n


## What the ground gives up on this world, as shares that sum to one. The seed
## picks which ore the world is rich in; the biome tilts the rest, so a frozen
## world is not a volcanic one with a different colour - what he can mine on a
## world is part of what the world is. No ore ever drops below 6 percent, so
## every world still gives him all three.
func ore_weights() -> Dictionary:
	var w := {"ferrite": 0.42, "carbon": 0.32, "sodium": 0.26}
	match rich_in:
		"ferrite":
			w["ferrite"] += 0.18
			w["carbon"] -= 0.09
		"carbon":
			w["carbon"] += 0.18
			w["ferrite"] -= 0.09
		"sodium":
			w["ferrite"] -= 0.09
			w["carbon"] -= 0.09
	# the biome is the bigger pull, so what a world is shows in what he mines:
	# frozen ground gives crystal, volcanic ground gives metal, ocean ground gives
	# organics, and the seed's rich ore decides what comes second
	match biome:
		"volcanic":
			w["ferrite"] += 0.20
			w["carbon"] -= 0.12
		"frozen":
			w["sodium"] += 0.20
			w["carbon"] -= 0.12
		"oceanic":
			w["carbon"] += 0.20
			w["sodium"] -= 0.12
		"verdant", "earth":
			w["carbon"] += 0.16
			w["sodium"] -= 0.10
		"desert", "barren":
			w["sodium"] += 0.16
			w["carbon"] -= 0.10
		"toxic":
			w["sodium"] += 0.14
			w["ferrite"] -= 0.08
	for k in w.keys():
		w[k] = maxf(0.06, float(w[k]))
	var total: float = float(w["ferrite"]) + float(w["carbon"]) + float(w["sodium"])
	for k in w.keys():
		w[k] = float(w[k]) / total
	return w


## The ore this world gives most of, for the chart to say out loud.
func richest_ore() -> String:
	var w := ore_weights()
	var best := "ferrite"
	for k in w.keys():
		if float(w[k]) > float(w[best]):
			best = String(k)
	return best


func _apply_biome(rng: RandomNumberGenerator) -> void:
	match biome:
		"verdant":
			ground_low = Color(0.18, 0.29, 0.14)
			ground_mid = Color(0.29, 0.46, 0.20)
			ground_high = Color(0.55, 0.53, 0.42)
			rock = Color(0.32, 0.31, 0.28)
			sand = Color(0.70, 0.67, 0.50)
			water_color = Color(0.07, 0.30, 0.50)
			sky_top = Color(0.10, 0.22, 0.52)
			sky_horizon = Color(0.66, 0.81, 0.96)
			fog_color = Color(0.64, 0.78, 0.92)
			height_scale = 40.0
			flora_density = 1.35
			fauna_density = 1.2
			weather = "clear"
			hazard = "none"
			temperature_c = 14
			atmosphere = "Dense, humid"
			temperature_c = 18
			atmosphere = "Breathable"
		"desert":
			ground_low = Color(0.55, 0.36, 0.19)
			ground_mid = Color(0.70, 0.50, 0.26)
			ground_high = Color(0.78, 0.62, 0.38)
			rock = Color(0.50, 0.31, 0.20)
			sand = Color(0.85, 0.70, 0.45)
			water_color = Color(0.24, 0.44, 0.42)
			sky_top = Color(0.30, 0.32, 0.58)
			sky_horizon = Color(0.95, 0.72, 0.48)
			fog_color = Color(0.92, 0.72, 0.50)
			height_scale = 34.0
			has_water = false
			flora_density = 0.35
			fauna_density = 0.8
			weather = "dust"
			hazard = "heat"
			hazard_damage = 0.7
			temperature_c = 48
			atmosphere = "Arid dust"
		"frozen":
			ground_low = Color(0.55, 0.66, 0.76)
			ground_mid = Color(0.74, 0.83, 0.91)
			ground_high = Color(0.94, 0.97, 1.0)
			rock = Color(0.40, 0.46, 0.55)
			sand = Color(0.80, 0.87, 0.94)
			water_color = Color(0.30, 0.58, 0.72)
			sky_top = Color(0.20, 0.34, 0.55)
			sky_horizon = Color(0.80, 0.89, 0.97)
			fog_color = Color(0.80, 0.88, 0.96)
			height_scale = 48.0
			flora_density = 0.25
			fauna_density = 0.7
			weather = "snow"
			hazard = "cold"
			hazard_damage = 0.5
			temperature_c = -54
			atmosphere = "Thin, frozen"
		"volcanic":
			ground_low = Color(0.16, 0.13, 0.14)
			ground_mid = Color(0.27, 0.20, 0.19)
			ground_high = Color(0.38, 0.30, 0.27)
			rock = Color(0.20, 0.17, 0.17)
			sand = Color(0.34, 0.26, 0.22)
			water_color = Color(0.62, 0.18, 0.06)
			sky_top = Color(0.20, 0.06, 0.07)
			sky_horizon = Color(0.72, 0.26, 0.12)
			fog_color = Color(0.55, 0.20, 0.12)
			sun_color = Color(1.0, 0.72, 0.52)
			height_scale = 52.0
			flora_density = 0.2
			fauna_density = 0.9
			weather = "ash"
			hazard = "heat"
			hazard_damage = 1.2
			temperature_c = 71
			atmosphere = "Sulphur haze"
		"toxic":
			ground_low = Color(0.16, 0.28, 0.14)
			ground_mid = Color(0.34, 0.52, 0.18)
			ground_high = Color(0.62, 0.72, 0.30)
			rock = Color(0.28, 0.32, 0.24)
			sand = Color(0.55, 0.62, 0.32)
			water_color = Color(0.34, 0.62, 0.14)
			sky_top = Color(0.22, 0.30, 0.10)
			sky_horizon = Color(0.72, 0.82, 0.34)
			fog_color = Color(0.60, 0.74, 0.30)
			height_scale = 38.0
			flora_density = 1.6
			fauna_density = 1.3
			weather = "spores"
			hazard = "toxic"
			hazard_damage = 0.8
			temperature_c = 32
			atmosphere = "Toxic spores"
		"barren":
			ground_low = Color(0.30, 0.29, 0.28)
			ground_mid = Color(0.42, 0.40, 0.38)
			ground_high = Color(0.58, 0.56, 0.53)
			rock = Color(0.26, 0.25, 0.25)
			sand = Color(0.50, 0.48, 0.44)
			water_color = Color(0.18, 0.22, 0.26)
			sky_top = Color(0.05, 0.05, 0.09)
			sky_horizon = Color(0.28, 0.28, 0.34)
			fog_color = Color(0.30, 0.30, 0.36)
			height_scale = 44.0
			has_water = false
			flora_density = 0.08
			fauna_density = 0.35
			weather = "clear"
			hazard = "radiation"
			hazard_damage = 0.4
			temperature_c = -12
			atmosphere = "None"
		"oceanic":
			ground_low = Color(0.14, 0.26, 0.24)
			ground_mid = Color(0.24, 0.40, 0.30)
			ground_high = Color(0.55, 0.58, 0.46)
			rock = Color(0.28, 0.32, 0.32)
			sand = Color(0.78, 0.75, 0.60)
			water_color = Color(0.05, 0.36, 0.55)
			sky_top = Color(0.10, 0.28, 0.55)
			sky_horizon = Color(0.62, 0.85, 0.92)
			fog_color = Color(0.60, 0.82, 0.90)
			height_scale = 30.0
			sea_level = 4.0
			flora_density = 1.1
			fauna_density = 1.1
			weather = "rain"
			hazard = "none"
			temperature_c = 14
			atmosphere = "Dense, humid"


func _apply_jitter(rng: RandomNumberGenerator) -> void:
	# Hue drift keeps two planets of the same biome visibly different.
	var hue_shift := rng.randf_range(-0.06, 0.06)
	ground_low = _hue(ground_low, hue_shift)
	ground_mid = _hue(ground_mid, hue_shift)
	ground_high = _hue(ground_high, hue_shift)
	rock = _hue(rock, hue_shift * 0.4)
	sky_top = _hue(sky_top, hue_shift * 1.6)
	sky_horizon = _hue(sky_horizon, hue_shift * 1.6)
	fog_color = _hue(fog_color, hue_shift * 1.4)
	water_color = _hue(water_color, hue_shift * 1.2)
	height_scale *= rng.randf_range(0.82, 1.22)
	roughness = rng.randf_range(0.85, 1.35)
	fog_density *= rng.randf_range(0.7, 1.5)
	sun_elevation = rng.randf_range(17.0, 36.0)
	sun_azimuth = -90.0 + rng.randf_range(-38.0, 38.0)
	sun_color = sun_color.lerp(Color(1.0, 0.86, 0.72), rng.randf_range(0.0, 0.5))
	sea_level += rng.randf_range(-1.5, 1.5)
	gravity = rng.randf_range(8.0, 15.5)


func _boost_saturation() -> void:
	# realistic: muted natural materials, the photo textures carry the colour
	ground_low = _sat(ground_low, 0.62, 1.0)
	ground_mid = _sat(ground_mid, 0.58, 1.02)
	ground_high = _sat(ground_high, 0.55, 1.0)
	rock = _sat(rock, 0.5, 0.98)
	sand = _sat(sand, 0.6, 1.02)
	water_color = _sat(water_color, 0.75, 0.95)
	sky_top = _sat(sky_top, 0.8, 1.0)
	sky_horizon = _sat(sky_horizon, 0.7, 1.02)
	fog_color = _sat(fog_color, 0.65, 1.02)
	sun_color = _sat(sun_color, 0.85, 1.02)


func _sat(c: Color, s_mul: float, v_mul: float) -> Color:
	return Color.from_hsv(c.h, clamp(c.s * s_mul, 0.0, 0.95), clamp(c.v * v_mul, 0.0, 1.0), c.a)


func _hue(c: Color, shift: float) -> Color:
	var h: float = fposmod(c.h + shift, 1.0)
	return Color.from_hsv(h, c.s, c.v, c.a)


func _setup_noise() -> void:
	_n_base = FastNoiseLite.new()
	_n_base.seed = seed_value
	_n_base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_n_base.frequency = 0.0035 / max(0.4, roughness)
	_n_base.fractal_type = FastNoiseLite.FRACTAL_FBM
	_n_base.fractal_octaves = 4
	_n_base.fractal_gain = 0.5

	_n_mount = FastNoiseLite.new()
	_n_mount.seed = seed_value + 7919
	_n_mount.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_n_mount.frequency = 0.0032
	_n_mount.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_n_mount.fractal_octaves = 4
	_n_mount.fractal_gain = 0.55

	_n_detail = FastNoiseLite.new()
	_n_detail.seed = seed_value + 104729
	_n_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_n_detail.frequency = 0.055
	_n_detail.fractal_type = FastNoiseLite.FRACTAL_FBM
	_n_detail.fractal_octaves = 2


func height_at(x: float, z: float) -> float:
	if biome == "earth":
		return _earth_height(x, z)
	# every world has a clear landing shelf that opens onto a view northwards
	var r := sqrt(x * x + z * z)
	var wild := _wild_height(x, z)
	if r > 140.0:
		return wild
	var h := lerpf(landing_level + _n_detail.get_noise_2d(x, z) * 0.7, wild, smoothstep(22.0, 62.0, r))
	if z < 0.0:
		var wedge := 1.0 - smoothstep(0.45, 1.0, absf(x) / maxf(1.0, -z + 14.0))
		var ceiling := landing_level + maxf(0.0, r - 45.0) * 0.16
		h = lerpf(h, minf(h, ceiling), wedge * (1.0 - smoothstep(100.0, 140.0, r)))
		if biome == "oceanic":
			# the landing shelf is a headland above open water
			h = lerpf(h, sea_level - 4.0, wedge * smoothstep(30.0, 48.0, -z) * (1.0 - smoothstep(120.0, 140.0, r)))
	return h


## Broken rock for the high ground: ridged noise cut into spurs and gullies so a
## mountain reads as fractured stone instead of a smooth swell. `alt` is how far
## up the mountain the sample sits, 0 at the foot and 1 near the summit.
func _crag(x: float, z: float, alt: float) -> float:
	if alt <= 0.001:
		return 0.0
	var spur := 1.0 - absf(_n_mount.get_noise_2d(x * 9.0 + 1200.0, z * 9.0 - 830.0))
	var gully := 1.0 - absf(_n_detail.get_noise_2d(x * 0.5 - 640.0, z * 0.5 + 510.0))
	var fine := 1.0 - absf(_n_detail.get_noise_2d(x * 1.9 + 220.0, z * 1.9 + 90.0))
	var out := pow(clampf(spur, 0.0, 1.0), 3.0) - 0.36
	var cut := pow(clampf(gully, 0.0, 1.0), 2.0) - 0.44
	var grit := pow(clampf(fine, 0.0, 1.0), 2.6) - 0.4
	return (out * 0.78 + cut * 0.5 + grit * 0.34) * alt


func _wild_height(x: float, z: float) -> float:
	var h := _n_base.get_noise_2d(x, z) * height_scale
	var m := _n_mount.get_noise_2d(x, z)
	h += pow(clamp(m, 0.0, 1.0), 1.7) * height_scale * 1.55
	h += _n_detail.get_noise_2d(x, z) * 3.6
	# mid frequency ridges and dips give the surface readable relief
	h += _n_mount.get_noise_2d(x * 4.5 + 311.0, z * 4.5 - 97.0) * 2.4
	# high ground gets sharp spurs, gullies and a hint of bedding steps
	var rise := clampf((h - 3.0) / maxf(1.0, height_scale * 0.5), 0.0, 1.0)
	var rib := 1.0 - absf(_n_detail.get_noise_2d(x * 1.7 + 40.0, z * 1.7 - 70.0))
	h += rise * (pow(clampf(rib, 0.0, 1.0), 1.8) - 0.45) * 3.2
	var rib2 := 1.0 - absf(_n_detail.get_noise_2d(x * 4.3 - 210.0, z * 4.3 + 330.0))
	h += rise * (pow(clampf(rib2, 0.0, 1.0), 2.2) - 0.42) * 1.3
	var alt := clampf((h - height_scale * 0.4) / maxf(1.0, height_scale * 0.85), 0.0, 1.0)
	h += _crag(x, z, alt) * height_scale * 0.3
	var bench := h / 7.0
	h = lerpf(h, roundf(bench) * 7.0, alt * 0.14)
	return h


func _earth_height(x: float, z: float) -> float:
	# Hand authored: a flat meadow at the landing site falling gently to a
	# lake, rolling woodland around it, and mountains on the horizon.
	var r := sqrt(x * x + z * z)
	var detail := _n_detail.get_noise_2d(x, z)
	var h := _n_base.get_noise_2d(x * 2.2, z * 2.2) * 9.0 + 6.0 + detail * 0.45
	h += _n_mount.get_noise_2d(x * 4.5 + 311.0, z * 4.5 - 97.0) * 0.9
	h = lerpf(h, 5.6 + detail * 0.3, 1.0 - smoothstep(8.0, 38.0, r))
	h -= smoothstep(14.0, 55.0, -z) * (1.0 - smoothstep(70.0, 130.0, r)) * 2.6
	var lake := 1.0 - smoothstep(14.0, 34.0, Vector2(x + 12.0, (z + 66.0) * 1.5).length())
	h = lerpf(h, -3.0, lake)
	var ridge := pow(clampf(_n_mount.get_noise_2d(x * 1.25, z * 1.25), 0.0, 1.0), 1.35)
	# gullies and rock ribs on the slopes: small amplitude and only where the
	# ground is already climbing, so the meadow and the landing shelf stay flat
	# a broad mask decides where the high country is: big massifs in some
	# directions and low foothills in others, so the range is not one even field
	var massif := pow(clampf(_n_base.get_noise_2d(x * 0.55 + 300.0, z * 0.55 - 150.0) * 1.35 + 0.42, 0.0, 1.0), 1.5)
	var rise := smoothstep(10.0, 34.0, h) * (0.35 + massif * 0.65)
	var rib := 1.0 - absf(_n_detail.get_noise_2d(x * 1.7 + 40.0, z * 1.7 - 70.0))
	h += rise * (pow(clampf(rib, 0.0, 1.0), 1.8) - 0.45) * 3.2
	# a finer rib at a few metres keeps close slopes from looking like cloth
	var rib2 := 1.0 - absf(_n_detail.get_noise_2d(x * 4.3 - 210.0, z * 4.3 + 330.0))
	h += rise * (pow(clampf(rib2, 0.0, 1.0), 2.2) - 0.42) * 1.3
	var far := smoothstep(95.0, 300.0, r)
	h += far * massif * (ridge * 62.0 + maxf(_n_base.get_noise_2d(x, z), 0.0) * 30.0 + 4.0)
	# sharp crests and gullies on the high ground
	var crest := 1.0 - absf(_n_mount.get_noise_2d(x * 3.1 - 500.0, z * 3.1 + 200.0))
	h += far * massif * (crest * crest - 0.5) * 14.0 * clampf(ridge * 2.0 + 0.25, 0.0, 1.0)
	# mid scale rock structure across the whole range: without it the big masses
	# are smooth swells with a jagged cap on top
	var mid := 1.0 - absf(_n_mount.get_noise_2d(x * 6.0 + 700.0, z * 6.0 - 260.0))
	h += smoothstep(55.0, 150.0, r) * massif * (pow(clampf(mid, 0.0, 1.0), 2.2) - 0.42) * 9.0
	# and fractured stone above the tree line, so the range is not a smooth cone
	var alt := clampf(ridge * 1.4, 0.0, 1.0)
	h += far * massif * _crag(x, z, alt) * 15.0
	# stepped bedding: horizontal shelves and short cliff walls, the shape the
	# reference range is built from, instead of one continuous smooth slope
	var step := 7.0
	h = lerpf(h, roundf(h / step) * step, far * alt * 0.34)
	return h


## Woodland density field: positive inside groves.
func grove(x: float, z: float) -> float:
	return _n_base.get_noise_2d(x * 5.0 + 900.0, z * 5.0 - 300.0)


func slope_at(x: float, z: float) -> float:
	var e := 1.2
	var hl := height_at(x - e, z)
	var hr := height_at(x + e, z)
	var hd := height_at(x, z - e)
	var hu := height_at(x, z + e)
	var n := Vector3(hl - hr, 2.0 * e, hd - hu).normalized()
	return n.y


func color_at(h: float, slope_y: float, jitter: float) -> Color:
	var c: Color
	var above := h - sea_level
	if has_water and above < 2.2:
		c = sand
	elif slope_y < 0.74:
		c = rock
	elif h > height_scale * 0.95 and (biome == "frozen" or biome == "earth"):
		c = ground_high.lerp(Color(0.93, 0.96, 1.0), 0.55)
	else:
		var t := clamp(above / max(1.0, height_scale * 0.55), 0.0, 1.0)
		c = ground_low.lerp(ground_mid, t)
		if t > 0.75:
			c = c.lerp(ground_high, (t - 0.75) * 2.4)
	var v := 1.0 + (jitter - 0.5) * 0.16
	return Color(clamp(c.r * v, 0.0, 1.0), clamp(c.g * v, 0.0, 1.0), clamp(c.b * v, 0.0, 1.0))


## Leaf and grass colour of this world's plant life.
func foliage_color() -> Color:
	if biome == "earth":
		return Color(0.42, 0.62, 0.22)
	if biome == "frozen":
		return Color(0.55, 0.72, 0.78)
	var hues := [0.985, 0.04, 0.80, 0.46, 0.11, 0.30, 0.91]
	var h: float = hues[absi(seed_value / 7) % hues.size()]
	return Color.from_hsv(h, 0.68, 0.62)


## How dangerous the local wildlife is: 0 on a peaceful world, up to 1 where
## the environment itself is hostile. Drives hostile spawns and their stats.
func threat() -> float:
	if biome == "earth":
		return 0.0
	var t := hazard_damage / 1.2
	match hazard:
		"toxic":
			t = maxf(t, 0.55)
		"radiation":
			t = maxf(t, 0.45)
		"cold":
			t = maxf(t, 0.35)
		"heat":
			t = maxf(t, 0.6)
	if biome == "verdant":
		t = minf(t, 0.2)
	return clampf(t, 0.0, 1.0)


func describe() -> String:
	return "%s  -  %s  -  gravity %.1f  -  %s" % [planet_name, biome, gravity, hazard]


func to_dict() -> Dictionary:
	return {"seed": seed_value, "name": planet_name, "biome": biome}


static func from_dict(d: Dictionary) -> PlanetParams:
	return PlanetParams.create(int(d.get("seed", 0)))
