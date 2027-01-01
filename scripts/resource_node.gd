class_name WorldResource
extends StaticBody3D
## A mineable surface deposit: rock (ferrite), plant (carbon), crystal (sodium).

var kind: String = "ferrite"
var amount: int = 4
var resource_id: String = ""
var label: String = "Ferrite"
var _mesh: MeshInstance3D
var _t: float = 0.0
var _spin: float = 0.0
var _glow_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _body: Node3D


## A cyan ring at the base of whatever the crosshair is on, so the prompt
## points at something the player can actually see.
func set_highlight(on: bool) -> void:
	if on and _ring == null:
		var t := TorusMesh.new()
		t.inner_radius = 1.05
		t.outer_radius = 1.22
		t.rings = 24
		t.ring_segments = 8
		_ring = MeshInstance3D.new()
		_ring.mesh = t
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.42, 0.95, 1.0, 0.7)
		_ring.material_override = m
		_ring.position = Vector3(0, 0.06, 0)
		add_child(_ring)
	if _ring != null:
		_ring.visible = on


func setup(p_kind: String, p_id: String, planet: PlanetParams, rng: RandomNumberGenerator) -> void:
	kind = p_kind
	resource_id = p_id
	collision_layer = 2
	collision_mask = 0
	_t = rng.randf() * TAU
	var body := Node3D.new()
	add_child(body)
	_body = body
	match kind:
		"ferrite":
			label = "Ferrite"
			amount = rng.randi_range(4, 9)
			_build_rock(body, planet, rng)
		"carbon":
			label = "Carbon"
			amount = rng.randi_range(3, 7)
			_build_plant(body, planet, rng)
		"sodium":
			label = "Sodium"
			amount = rng.randi_range(2, 5)
			_build_crystal(body, planet, rng)
		_:
			label = "Ferrite"
			_build_rock(body, planet, rng)
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.1
	col.shape = sphere
	col.position = Vector3(0, 0.9, 0)
	add_child(col)


func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m


func _build_rock(body: Node3D, planet: PlanetParams, rng: RandomNumberGenerator) -> void:
	# faceted ore boulder with metallic flecks
	var s := rng.randf_range(0.6, 1.1)
	var m := _mat(planet.rock.lerp(planet.sand, rng.randf_range(0.1, 0.4)), 0.8, 0.25)
	m.albedo_texture = load("res://textures/rocky_terrain_diff.jpg")
	m.albedo_color = m.albedo_color.lightened(0.45)
	m.normal_enabled = true
	m.normal_texture = load("res://textures/rocky_terrain_nor_gl.jpg")
	m.uv1_triplanar = true
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = Props.boulder_mesh()
		mi.material_override = m
		var k := s if i == 0 else s * rng.randf_range(0.25, 0.45)
		var at := Vector3.ZERO if i == 0 else Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
		mi.position = at + Vector3(0, k * 0.35, 0)
		mi.scale = Vector3(k, k * 0.8, k)
		mi.rotation.y = rng.randf() * TAU
		body.add_child(mi)
		if i == 0:
			_mesh = mi


func _build_plant(body: Node3D, planet: PlanetParams, rng: RandomNumberGenerator) -> void:
	var tint := planet.ground_mid.lerp(Color(0.45, 0.75, 0.35), rng.randf_range(0.25, 0.7))
	var mi := MeshInstance3D.new()
	mi.mesh = Foliage.bush()
	mi.material_override = Foliage.leaf_material(tint)
	if planet.biome in BiomeFlora.OWN_FLORA:
		var kind: Dictionary = BiomeFlora.kinds(planet)[1]
		mi.mesh = kind["mesh"]
		mi.material_override = kind["mat"] if kind["mat"] != null else MeshKit.material(planet.rock, 0.9, 0.0)
	var s := rng.randf_range(0.9, 1.3)
	mi.scale = Vector3(s, s * 1.2, s)
	body.add_child(mi)
	_mesh = mi


func _build_crystal(body: Node3D, planet: PlanetParams, rng: RandomNumberGenerator) -> void:
	var hue := fposmod(planet.sky_top.h + 0.45, 1.0)
	var c := Color.from_hsv(hue, 0.55, 0.95)
	_glow_mat = _mat(c, 0.15, 0.2)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = c
	_glow_mat.emission_energy_multiplier = 1.6
	var n := rng.randi_range(3, 5)
	for i in n:
		var prism := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = rng.randf_range(0.12, 0.26)
		cm.height = rng.randf_range(0.9, 2.1)
		cm.radial_segments = 5
		prism.mesh = cm
		prism.material_override = _glow_mat
		var ang := float(i) / float(n) * TAU + rng.randf_range(-0.3, 0.3)
		var lean := rng.randf_range(0.08, 0.35)
		prism.position = Vector3(cos(ang) * 0.25, cm.height * 0.45, sin(ang) * 0.25)
		prism.rotation = Vector3(cos(ang) * lean, rng.randf() * TAU, sin(ang) * lean)
		body.add_child(prism)
		if i == 0:
			_mesh = prism
	var light := OmniLight3D.new()
	light.light_color = c
	light.light_energy = 0.6
	light.omni_range = 3.2
	light.position.y = 0.8
	light.shadow_enabled = false
	body.add_child(light)


func _process(delta: float) -> void:
	_t += delta
	if kind == "sodium" and _mesh != null:
		_spin += delta * 0.6
		_mesh.rotation.y = _spin


## Mining progress 0 to 1: the outcrop shrinks and shivers as it comes apart,
## so a held E has something to read before the numbers land.
func set_progress(p: float) -> void:
	if _body == null:
		return
	var k := clampf(p, 0.0, 1.0)
	var sc := lerpf(1.0, 0.86, k)
	_body.scale = Vector3(sc, sc, sc)
	var shake := 0.035 * k
	_body.position = Vector3(randf_range(-shake, shake), 0.0, randf_range(-shake, shake))


func harvest() -> int:
	queue_free()
	return amount
