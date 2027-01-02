class_name World
extends Node3D
## Owns the planet: sky, sun, atmosphere, streamed terrain chunks, weather and
## the spawn point. Rebuilding with a new seed gives a new world.

const SKY_SHADER := preload("res://shaders/sky.gdshader")
const TERRAIN_SHADER := preload("res://shaders/terrain.gdshader")
const WATER_SHADER := preload("res://shaders/water.gdshader")

var planet: PlanetParams
var chunks := {}
var mined := {}
var view_radius := 4
var chunks_per_frame := 2
var quality := 1
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var world_env: WorldEnvironment
var water: MeshInstance3D
var weather: CPUParticles3D
var player: Node3D
var terrain_mat: ShaderMaterial
var sky_mat: ShaderMaterial
var deposits_root: Node3D
var grass: GrassField
var far_terrain: FarTerrain
var prop_rock_mat: StandardMaterial3D
var prop_flora_mat: StandardMaterial3D
var grass_mat: StandardMaterial3D
var crystal_mat: StandardMaterial3D
var trunk_mat: StandardMaterial3D
var canopy_mat: StandardMaterial3D
var _tex_cache := {}

var _queue: Array = []
var _last_coord := Vector2i(999999, 999999)
var _seed := 0


func setup(p_seed: int, p_quality: int) -> void:
	_seed = p_seed
	quality = p_quality
	planet = PlanetParams.create(p_seed)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = TERRAIN_SHADER
	terrain_mat.set_shader_parameter("sea_level", planet.sea_level)
	terrain_mat.set_shader_parameter("fog_color", planet.sky_horizon.lerp(planet.fog_color, 0.6))
	terrain_mat.set_shader_parameter("fog_density", planet.fog_density * 1.15)
	terrain_mat.set_shader_parameter("fog_falloff", 1.35)
	terrain_mat.set_shader_parameter("rock_color", planet.rock.darkened(0.1))
	terrain_mat.set_shader_parameter("sand_color", planet.sand)
	terrain_mat.set_shader_parameter("patch_amount", 0.55)
	_build_materials()
	_build_environment()
	day_t = START_HOUR / 24.0 * DAY_SECONDS
	_build_sun()
	_build_moons()
	_build_water()
	_build_weather()
	far_terrain = FarTerrain.new()
	far_terrain.name = "FarTerrain"
	add_child(far_terrain)
	far_terrain.setup(planet, null, terrain_mat, 90.0)
	grass = GrassField.new()
	grass.name = "Grass"
	add_child(grass)
	grass.setup(planet, null)
	apply_quality(p_quality)


func _tex(prefix: String, kind: String) -> Texture2D:
	var key := prefix + "_" + kind
	if _tex_cache.has(key):
		return _tex_cache[key]
	var path := "res://textures/%s_%s.jpg" % [prefix, kind]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	_tex_cache[key] = t
	return t


func _surface_set() -> Dictionary:
	# soil / rock / accent texture choice per biome
	match planet.biome:
		"desert":
			return {"soil": "coast_sand_01", "rock": "rocky_terrain", "accent": "gravel", "accent_height": planet.height_scale * 1.15}
		"frozen":
			return {"soil": "snow_01", "rock": "rocky_terrain", "accent": "snow_01", "accent_height": planet.height_scale * 1.3}
		"volcanic":
			return {"soil": "dry_ground_01", "rock": "rocky_terrain", "accent": "gravel", "accent_height": planet.height_scale * 1.2}
		"toxic":
			return {"soil": "sparse_grass", "rock": "rocky_terrain", "accent": "dry_ground_01", "accent_height": planet.height_scale * 1.25}
		"barren":
			return {"soil": "gravel", "rock": "rocky_terrain", "accent": "coast_sand_01", "accent_height": planet.height_scale * 1.1}
		"oceanic":
			return {"soil": "sparse_grass", "rock": "rocky_terrain", "accent": "coast_sand_01", "accent_height": planet.height_scale * 1.4}
		_:
			return {"soil": "sparse_grass", "rock": "rocky_terrain", "accent": "dry_ground_01", "accent_height": planet.height_scale * 1.25}


func _build_materials() -> void:
	var set := _surface_set()
	if planet.biome == "earth":
		set = {"soil": "sparse_grass", "rock": "rocky_terrain", "accent": "snow_01", "accent_height": 82.0}
	var soil: String = set["soil"]
	var rock: String = set["rock"]
	var accent: String = set["accent"]
	terrain_mat.set_shader_parameter("soil_albedo", _tex(soil, "diff"))
	terrain_mat.set_shader_parameter("soil_normal", _tex(soil, "nor_gl"))
	terrain_mat.set_shader_parameter("soil_rough", _tex(soil, "rough"))
	terrain_mat.set_shader_parameter("rock_albedo", _tex(rock, "diff"))
	terrain_mat.set_shader_parameter("rock_normal", _tex(rock, "nor_gl"))
	terrain_mat.set_shader_parameter("rock_rough", _tex(rock, "rough"))
	terrain_mat.set_shader_parameter("accent_albedo", _tex(accent, "diff"))
	terrain_mat.set_shader_parameter("accent_rough", _tex(accent, "rough"))
	terrain_mat.set_shader_parameter("tex_scale", 0.16)
	terrain_mat.set_shader_parameter("tint", planet.ground_mid.lerp(Color(1, 1, 1), 0.45))
	terrain_mat.set_shader_parameter("accent_tint", planet.sand.lerp(Color(1, 1, 1), 0.5))
	terrain_mat.set_shader_parameter("accent_height", float(set["accent_height"]))
	terrain_mat.set_shader_parameter("accent_amount", 0.85 if planet.biome != "verdant" else 0.35)
	terrain_mat.set_shader_parameter("rock_slope", 0.34)
	# stone takes over above the meadow: near the tree line on Earth, higher on
	# the harsher worlds where the whole surface is already bare
	var rock_line := 44.0 if planet.biome == "earth" else planet.height_scale * 0.82
	terrain_mat.set_shader_parameter("rock_height", rock_line)
	terrain_mat.set_shader_parameter("rock_height_soft", 13.0)
	terrain_mat.set_shader_parameter("colour_strength", 0.35)
	terrain_mat.set_shader_parameter("macro_low", planet.ground_low.lerp(Color(0.55, 0.6, 0.5), 0.45))
	terrain_mat.set_shader_parameter("macro_high", planet.ground_high.lerp(Color(1.0, 1.0, 0.92), 0.35))
	if planet.biome == "earth":
		terrain_mat.set_shader_parameter("macro_low", Color(0.46, 0.62, 0.3))
		terrain_mat.set_shader_parameter("macro_high", Color(1.0, 1.0, 0.82))
		terrain_mat.set_shader_parameter("tint", Color(0.66, 0.92, 0.42))
		terrain_mat.set_shader_parameter("colour_strength", 0.85)
		terrain_mat.set_shader_parameter("accent_tint", Color(1, 1, 1))
		terrain_mat.set_shader_parameter("accent_amount", 1.0)

	prop_rock_mat = StandardMaterial3D.new()
	prop_rock_mat.albedo_texture = _tex(rock, "diff")
	prop_rock_mat.normal_enabled = true
	prop_rock_mat.normal_texture = _tex(rock, "nor_gl")
	prop_rock_mat.normal_scale = 1.2
	prop_rock_mat.roughness_texture = _tex(rock, "rough")
	prop_rock_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	prop_rock_mat.uv1_triplanar = true
	prop_rock_mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
	prop_rock_mat.vertex_color_use_as_albedo = true
	prop_rock_mat.roughness = 0.9

	prop_flora_mat = StandardMaterial3D.new()
	prop_flora_mat.albedo_texture = _tex("sparse_grass", "diff")
	prop_flora_mat.roughness_texture = _tex("sparse_grass", "rough")
	prop_flora_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	prop_flora_mat.uv1_triplanar = true
	prop_flora_mat.uv1_scale = Vector3(1.2, 1.2, 1.2)
	prop_flora_mat.vertex_color_use_as_albedo = true
	prop_flora_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	prop_flora_mat.roughness = 0.85

	grass_mat = StandardMaterial3D.new()
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.albedo_color = planet.ground_mid.lightened(0.15)
	grass_mat.roughness = 0.9
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX

	crystal_mat = StandardMaterial3D.new()
	var crystal_col := Color.from_hsv(fposmod(planet.sky_top.h + 0.45, 1.0), 0.55, 0.95)
	crystal_mat.albedo_color = crystal_col
	crystal_mat.emission_enabled = true
	crystal_mat.emission = crystal_col
	crystal_mat.emission_energy_multiplier = 0.55
	crystal_mat.roughness = 0.14
	crystal_mat.metallic = 0.3
	crystal_mat.clearcoat_enabled = true
	crystal_mat.clearcoat = 0.8

	trunk_mat = StandardMaterial3D.new()
	trunk_mat.albedo_texture = _tex("rocky_terrain", "diff")
	trunk_mat.uv1_triplanar = true
	trunk_mat.uv1_scale = Vector3(1.6, 0.35, 1.6)
	trunk_mat.albedo_color = planet.ground_low.darkened(0.15)
	trunk_mat.roughness = 0.92

	canopy_mat = StandardMaterial3D.new()
	canopy_mat.albedo_texture = _tex("sparse_grass", "diff")
	canopy_mat.normal_enabled = true
	canopy_mat.normal_texture = _tex("sparse_grass", "nor_gl")
	canopy_mat.uv1_triplanar = true
	canopy_mat.uv1_scale = Vector3(0.7, 0.7, 0.7)
	canopy_mat.albedo_color = planet.ground_mid.lerp(Color(0.16, 0.3, 0.13), 0.62)
	canopy_mat.normal_scale = 1.35
	canopy_mat.roughness = 0.92
	canopy_mat.metallic_specular = 0.28


func _build_environment() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("sky_top", planet.sky_top)
	sky_mat.set_shader_parameter("sky_horizon", planet.sky_horizon)
	sky_mat.set_shader_parameter("ground_haze", planet.fog_color.darkened(0.35))
	sky_mat.set_shader_parameter("sun_tint", planet.sun_color)
	sky_mat.set_shader_parameter("cloud_amount", 0.35 if planet.weather == "clear" else 0.6)
	sky_mat.set_shader_parameter("star_brightness", 0.0 if planet.biome == "verdant" else 0.55)
	sky_mat.set_shader_parameter("mountain_color", planet.fog_color.lerp(planet.sky_top, 0.35).darkened(0.1))
	sky_mat.set_shader_parameter("mountain_height", 0.085)
	var g_az := deg_to_rad(planet.sun_azimuth + 52.0)
	var g_el := deg_to_rad(24.0 + float(planet.seed_value % 11))
	sky_mat.set_shader_parameter("giant_dir", Vector3(cos(g_el) * cos(g_az), sin(g_el), cos(g_el) * sin(g_az)).normalized())
	sky_mat.set_shader_parameter("giant_size", 0.19 + float(planet.seed_value % 9) * 0.009)
	sky_mat.set_shader_parameter("giant_color", planet.ground_high.lerp(Color(0.86, 0.80, 0.72), 0.7))
	sky_mat.set_shader_parameter("giant_color2", planet.ground_mid.lerp(Color(0.42, 0.38, 0.44), 0.6))
	sky_mat.set_shader_parameter("giant_ring_tilt", 0.26 + float(planet.seed_value % 5) * 0.02)
	sky_mat.set_shader_parameter("haze_strength", 0.65)
	if planet.biome == "earth":
		sky_mat.set_shader_parameter("giant_visible", 0.0)
		sky_mat.set_shader_parameter("cloud_amount", 0.85)
		sky_mat.set_shader_parameter("star_brightness", 0.0)
		sky_mat.set_shader_parameter("mountain_height", 0.03)
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.2
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	if planet.biome == "barren":
		# airless: a dark sky gives no bounce light, so supply it directly
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.46, 0.48, 0.58)
		env.ambient_light_energy = 1.5
	env.fog_enabled = true
	env.fog_light_color = planet.fog_color
	env.fog_light_energy = 0.9
	env.fog_density = planet.fog_density * 0.22
	env.fog_sky_affect = 0.15
	env.fog_aerial_perspective = 0.45
	env.fog_sun_scatter = 0.28
	# contact shading: rocks, plants, the ship and the suit all sit on the
	# ground instead of floating on it
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.1
	env.ssao_power = 1.5
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.18
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	if planet.biome == "barren":
		env.tonemap_exposure = 1.7
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.1
	world_env.environment = env
	add_child(world_env)


## A world turns. The sun starts exactly where it has always started, so the
## light he lands in is unchanged, and then it moves: morning to noon to dusk and
## a short night, one full day in DAY_SECONDS of real time. Night is never pitch
## black - the suit lamp and a cool fill keep the ground readable.
const DAY_SECONDS := 1200.0
const START_HOUR := 9.5
var day_t := 0.0


func day_hours() -> float:
	return fposmod(day_t / DAY_SECONDS * 24.0, 24.0)


func time_text() -> String:
	var h := day_hours()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]


func day_phase() -> String:
	var h := day_hours()
	if h < 5.0 or h >= 20.0:
		return "Night"
	if h < 7.5:
		return "Dawn"
	if h < 17.0:
		return "Day"
	return "Dusk"


## One line for the planet card: the clock and what the light is doing.
func day_text() -> String:
	return "%s  %s" % [time_text(), day_phase()]


func _tick_day(delta: float) -> void:
	if sun == null or planet == null:
		return
	day_t = fposmod(day_t + delta, DAY_SECONDS)
	var h := day_hours()
	# the sun is up from 05:30 to 18:50, which gives a real dusk window instead
	# of dropping from afternoon straight to dark at six
	var lift := sin(PI * clampf((h - 5.5) / 13.0, 0.0, 1.0))
	var anchor := sin(PI * clampf((START_HOUR - 5.5) / 13.0, 0.0, 1.0))
	var k := lift / maxf(anchor, 0.001)
	var night := h < 5.5 or h >= 18.8
	var elev: float = planet.sun_elevation * k
	if night:
		elev = -14.0
	sun.rotation_degrees = Vector3(-elev, planet.sun_azimuth, 0.0)
	var l := clampf(lift, 0.0, 1.0)
	if night:
		sun.light_color = planet.sun_color.lerp(Color(0.55, 0.68, 1.0), 0.7)
		sun.light_energy = planet.sun_energy * 0.22
	else:
		# the low sun is warmer than the noon sun, which is what sells a long
		# afternoon without touching any of the art
		sun.light_color = planet.sun_color.lerp(Color(1.0, 0.66, 0.42), clampf(1.0 - l, 0.0, 1.0) * 0.5)
		sun.light_energy = planet.sun_energy * 1.55 * (0.45 + 0.55 * l)
	if sky_mat != null:
		var warm: Color = planet.sky_horizon.lerp(Color(1.0, 0.58, 0.34), clampf(1.0 - l * 1.5, 0.0, 1.0) * 0.75)
		if night:
			warm = warm.lerp(Color(0.02, 0.03, 0.07), 0.82)
		sky_mat.set_shader_parameter("sky_horizon", warm)
		sky_mat.set_shader_parameter("sky_top", planet.sky_top.lerp(Color(0.01, 0.02, 0.05), 0.78) if night else planet.sky_top)


## How many moons this world has, from its seed. Nothing is added to the game
## by it except the sky: they are the same sphere the ship and the suit are
## built from, lit by the same sun, so they show a real phase for free.
var moon_count := 0
var moons: Array[MeshInstance3D] = []


func _build_moons() -> void:
	moon_count = int(abs(planet.seed_value)) % 3
	if planet != null and planet.biome == "earth":
		moon_count = 1
	for i in moon_count:
		var m := MeshInstance3D.new()
		m.name = "Moon%d" % i
		var sphere := SphereMesh.new()
		sphere.radius = 34.0 if i == 0 else 22.0
		sphere.height = 68.0 if i == 0 else 44.0
		sphere.radial_segments = 24
		sphere.rings = 12
		m.mesh = sphere
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.84, 0.86, 0.90) if i == 0 else Color(0.78, 0.80, 0.86)
		mat.roughness = 1.0
		mat.metallic = 0.0
		# a moon is lit by the same sun, so at night it would show its dark side
		# and vanish; a little of its own light keeps it reading as the moon does
		mat.emission_enabled = true
		mat.emission = Color(0.62, 0.68, 0.82)
		mat.emission_energy_multiplier = 0.55
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		moons.append(m)


## A moon is not a place he can fly to: it sits at a fixed angle in the sky and
## rides with him, so it never gets closer however far he walks.
func _place_moons() -> void:
	if moons.is_empty() or player == null or planet == null:
		return
	for i in moons.size():
		var az := deg_to_rad(planet.sun_azimuth + 180.0 + float(i) * 46.0)
		var el := deg_to_rad(28.0 + float(i) * 11.0)
		var dir := Vector3(sin(az) * cos(el), sin(el), cos(az) * cos(el))
		moons[i].global_position = player.global_position + dir * 1100.0


func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = planet.sun_color
	sun.light_energy = planet.sun_energy * 1.55
	sun.rotation_degrees = Vector3(-planet.sun_elevation, planet.sun_azimuth, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	sun.directional_shadow_split_1 = 0.12
	sun.directional_shadow_split_2 = 0.35
	sun.directional_shadow_split_3 = 0.7
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 1.0
	sun.light_angular_distance = 0.9
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	# cool fill from the opposite side: keeps shadowed sides blue, not black
	fill = DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = planet.sky_top.lerp(Color(0.55, 0.7, 1.0), 0.5)
	fill.light_energy = 0.32
	fill.rotation_degrees = Vector3(-planet.sun_elevation * 0.4 - 12.0, planet.sun_azimuth + 165.0, 0.0)
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	if planet.biome == "barren":
		fill.light_color = Color(0.72, 0.74, 0.82)
		fill.light_energy = 0.9
	add_child(fill)


func _build_water() -> void:
	water = MeshInstance3D.new()
	water.name = "Ocean"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 1400)
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	water.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter("shallow_color", planet.water_color.lightened(0.12))
	m.set_shader_parameter("deep_color", planet.water_color.darkened(0.55))
	water.material_override = m
	water.position.y = planet.sea_level
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visible = planet.has_water
	add_child(water)


func _build_weather() -> void:
	weather = CPUParticles3D.new()
	weather.name = "Weather"
	weather.emitting = false
	weather.amount = 220
	weather.lifetime = 4.0
	weather.local_coords = false
	weather.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	weather.emission_box_extents = Vector3(26, 2, 26)
	weather.direction = Vector3(0.15, -1, 0.05)
	weather.spread = 12.0
	weather.gravity = Vector3(0, -3.0, 0)
	weather.initial_velocity_min = 1.5
	weather.initial_velocity_max = 4.0
	weather.scale_amount_min = 0.05
	weather.scale_amount_max = 0.14
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	weather.material_override = mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	weather.mesh = quad
	weather.visible = false
	add_child(weather)
	_configure_weather()


func _configure_weather() -> void:
	if weather == null:
		return
	var c := Color(1, 1, 1)
	match planet.weather:
		"snow":
			c = Color(0.95, 0.98, 1.0)
			weather.amount = 320
			weather.gravity = Vector3(0.4, -2.2, 0.2)
			weather.scale_amount_min = 0.07
			weather.scale_amount_max = 0.16
		"dust":
			c = planet.sand.lightened(0.25)
			weather.amount = 260
			weather.gravity = Vector3(3.0, -0.6, 1.4)
			weather.scale_amount_min = 0.03
			weather.scale_amount_max = 0.08
		"rain":
			c = Color(0.75, 0.85, 0.95, 0.75)
			weather.amount = 300
			weather.gravity = Vector3(0.6, -14.0, 0.3)
			weather.scale_amount_min = 0.03
			weather.scale_amount_max = 0.06
		"ash":
			c = Color(0.75, 0.55, 0.45)
			weather.amount = 240
			weather.gravity = Vector3(0.8, -1.4, 0.4)
			weather.scale_amount_min = 0.04
			weather.scale_amount_max = 0.1
		"spores":
			c = Color(0.85, 1.0, 0.55)
			weather.amount = 200
			weather.gravity = Vector3(0.2, 0.5, 0.1)
			weather.scale_amount_min = 0.03
			weather.scale_amount_max = 0.09
		_:
			c = Color(1, 1, 1, 0.4)
			weather.amount = 90
			weather.gravity = Vector3(0.2, -0.4, 0.1)
			weather.scale_amount_min = 0.02
			weather.scale_amount_max = 0.05
	var mat := weather.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color = c
	weather.visible = planet.weather != "clear"
	weather.emitting = weather.visible


func apply_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	match quality:
		0:
			view_radius = 2
			chunks_per_frame = 3
		1:
			view_radius = 3
			chunks_per_frame = 3
		_:
			view_radius = 5
			chunks_per_frame = 2
	if sun:
		sun.shadow_enabled = quality > 0
		# Medium drops from 70 to 55 m: past that the cascade was paying for
		# shadow texels the player cannot resolve anyway
		sun.directional_shadow_max_distance = [45.0, 55.0, 110.0][quality]
	if weather:
		var mult: float = [0.4, 1.0, 1.6][quality]
		weather.amount = int(220.0 * mult)
	if grass:
		grass.set_quality(quality)
	if far_terrain:
		far_terrain.set_cut(float(view_radius) * TerrainChunk.SIZE - 6.0)
	# force a re-stream at the new radius
	_last_coord = Vector2i(999999, 999999)


func height_at(x: float, z: float) -> float:
	if planet == null:
		return 0.0
	return planet.height_at(x, z)


func ground_height(x: float, z: float) -> float:
	return height_at(x, z)


func find_spawn() -> Vector3:
	# the generator flattens a landing shelf at the origin of every world
	return Vector3(0.0, planet.height_at(0.0, 0.0) + 1.0, 0.0)


func set_player(p: Node3D) -> void:
	player = p
	grass.player = p
	far_terrain.player = p


func clear_chunks() -> void:
	for c in chunks.keys():
		var n: Node = chunks[c]
		if is_instance_valid(n):
			n.queue_free()
	chunks.clear()
	_queue.clear()
	_last_coord = Vector2i(999999, 999999)


func rebuild(p_seed: int, p_quality: int) -> void:
	clear_chunks()
	for child in get_children():
		if child is WorldEnvironment or child is DirectionalLight3D or child is MeshInstance3D or child is CPUParticles3D:
			child.queue_free()
	world_env = null
	sun = null
	water = null
	weather = null
	setup(p_seed, p_quality)


func _process(_delta: float) -> void:
	if player == null or planet == null:
		return
	_tick_day(_delta)
	_place_moons()
	if weather != null and weather.visible:
		weather.global_position = player.global_position + Vector3(0, 8, 0)
	var pc := _coord_of(player.global_position)
	if pc != _last_coord:
		_last_coord = pc
		_refill_queue(pc)
		_drop_far(pc)
	var made := 0
	while made < chunks_per_frame and not _queue.is_empty():
		var c: Vector2i = _queue.pop_front()
		if not chunks.has(c):
			_make_chunk(c)
			made += 1


func _coord_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / TerrainChunk.SIZE)), int(floor(p.z / TerrainChunk.SIZE)))


func _refill_queue(pc: Vector2i) -> void:
	var want: Array = []
	for dz in range(-view_radius, view_radius + 1):
		for dx in range(-view_radius, view_radius + 1):
			var c := pc + Vector2i(dx, dz)
			if chunks.has(c):
				continue
			var d := Vector2(float(dx), float(dz)).length()
			if d <= float(view_radius) + 0.35:
				want.append({"c": c, "d": d})
	want.sort_custom(func(a, b): return a["d"] < b["d"])
	_queue.clear()
	for w in want:
		_queue.append(w["c"])


func _make_chunk(c: Vector2i) -> void:
	var chunk := TerrainChunk.new()
	if chunk == null:
		return
	chunk.name = "Chunk_%d_%d" % [c.x, c.y]
	add_child(chunk)
	chunk.build(planet, c, {
		"terrain": terrain_mat,
		"rock": prop_rock_mat,
		"flora": prop_flora_mat,
		"grass": grass_mat,
		"crystal": crystal_mat,
		"trunk": trunk_mat,
		"canopy": canopy_mat,
		"leaves": Foliage.leaf_material(planet.foliage_color()),
	}, mined, quality >= 2 and Vector2(float(c.x - _last_coord.x), float(c.y - _last_coord.y)).length() <= 1.5)
	chunks[c] = chunk


func _drop_far(pc: Vector2i) -> void:
	var limit := view_radius + 2
	var gone: Array = []
	for c in chunks.keys():
		if absi(c.x - pc.x) > limit or absi(c.y - pc.y) > limit:
			gone.append(c)
	for c in gone:
		var n: Node = chunks[c]
		if is_instance_valid(n):
			n.queue_free()
		chunks.erase(c)


func spawn_starter_deposit(center: Vector3) -> void:
	# a guaranteed ferrite outcrop just ahead of the landing site so a new
	# astronaut always has something to mine on the first walk
	if mined.has("starter_%d" % planet.seed_value):
		return
	var p := center + Vector3(0, 0, -5.5)
	p.y = height_at(p.x, p.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(planet.seed_value) + 99
	var res := WorldResource.new()
	res.name = "StarterDeposit"
	res.setup("ferrite", "starter_%d" % planet.seed_value, planet, rng)
	res.position = p
	add_child(res)


func mark_mined(id: String) -> void:
	mined[id] = true

## Fade the sky from atmosphere to space as he climbs: the same shader, driven
## to the dark end, so the handoff to orbit has nothing to cut.
func set_space_blend(t: float) -> void:
	t = clampf(t, 0.0, 1.0)
	if sky_mat == null:
		return
	var top := planet.sky_top.lerp(Color(0.004, 0.006, 0.016), t)
	var hor := planet.sky_horizon.lerp(Color(0.02, 0.03, 0.06), t)
	sky_mat.set_shader_parameter("sky_top", top)
	sky_mat.set_shader_parameter("sky_horizon", hor)
	sky_mat.set_shader_parameter("ground_haze", planet.fog_color.darkened(0.35).lerp(Color(0.01, 0.012, 0.02), t))
	sky_mat.set_shader_parameter("star_brightness", lerpf(0.0 if planet.biome == "verdant" else 0.55, 1.0, t))
	sky_mat.set_shader_parameter("cloud_amount", lerpf(0.35 if planet.weather == "clear" else 0.6, 0.0, t))
	sky_mat.set_shader_parameter("mountain_height", lerpf(0.085, 0.0, t))
	sky_mat.set_shader_parameter("giant_size", lerpf(0.19 + float(planet.seed_value % 9) * 0.009, 0.0, t))
