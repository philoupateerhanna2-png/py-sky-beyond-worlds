class_name Creature
extends Area3D
## Procedural alien fauna with a small behaviour state machine:
## graze, wander, flee, chase, attack.

signal died(creature: Creature)

enum State { GRAZE, WANDER, FLEE, CHASE, ATTACK, ALERT, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }

var species := "grazer"
var hostile := false
var hp := 40.0
var max_hp := 40.0
var speed := 3.0
var size := 1.0
var world: World
var player: Player
var state: State = State.GRAZE
var home := Vector3.ZERO
var target := Vector3.ZERO
var attack_cd := 0.0
var damage := 7.0
var aggro_range := 16.0
var _state_t := 0.0
var _struck := false
var _knock := Vector3.ZERO
var _hp_bar: Node3D
var _hp_fill: MeshInstance3D
var _hp_time := 0.0
var _tell_on := false
var _corpse_t := 0.0
var _lunge := Vector3.ZERO
var docile := false
var _t := 0.0
var _state_timer := 0.0
var _body: Node3D
var _neck: Node3D
var _legs: Array[Node3D] = []
var _flash := 0.0
var _mats: Array[StandardMaterial3D] = []
var _hover := 0.0
var _phase := 0.0
var _cycle := 0.0
var _speed_cur := 0.0
var _dead := false


func setup(p_world: World, p_player: Player, p_species: String, rng: RandomNumberGenerator, pos: Vector3) -> void:
	world = p_world
	player = p_player
	species = p_species
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	position = pos
	home = pos
	_t = rng.randf() * 10.0
	_build(rng)
	_pick_wander(rng)
	if hostile:
		var th := world.planet.threat()
		hp = round(60.0 + 50.0 * th)
		max_hp = hp
		damage = 7.0 + 5.0 * th
		speed = 4.6 + 1.6 * th
		aggro_range = 13.0 + 5.0 * th
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.6 * size
	cap.height = 1.6 * size
	col.shape = cap
	col.position.y = 0.8 * size
	add_child(col)


func _mat(c: Color, emission: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.78
	m.metallic = 0.0
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emission
	m.set_meta("glow", emission)
	m.set_meta("glow_col", c)
	_mats.append(m)
	return m


func _hide_mat(c: Color) -> StandardMaterial3D:
	# organic hide: photo texture, triplanar, tinted per creature
	var m := StandardMaterial3D.new()
	var tex: Texture2D = null
	var path := "res://textures/dry_ground_01_diff.jpg"
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex != null:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(2.2, 2.2, 2.2)
	m.normal_enabled = true
	var npath := "res://textures/dry_ground_01_nor_gl.jpg"
	if ResourceLoader.exists(npath):
		m.normal_texture = load(npath)
		m.normal_scale = 1.2
	var rpath := "res://textures/dry_ground_01_rough.jpg"
	if ResourceLoader.exists(rpath):
		m.roughness_texture = load(rpath)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.albedo_color = Color(minf(c.r * 1.3, 1.0), minf(c.g * 1.3, 1.0), minf(c.b * 1.3, 1.0))
	m.roughness = 0.82
	# rim light so an animal still reads as a silhouette on a dark world
	m.rim_enabled = true
	m.rim = 0.9
	m.rim_tint = 0.7
	_mats.append(m)
	return m


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	return mi


func _build(rng: RandomNumberGenerator) -> void:
	_body = Node3D.new()
	add_child(_body)
	var pal: PlanetParams = world.planet
	var hide_col := pal.ground_mid.lerp(Color.from_hsv(rng.randf(), 0.35, 0.6), 0.5)
	var accent := hide_col.lightened(0.25)
	var dark := hide_col.darkened(0.45)
	match species:
		"grazer":
			hostile = false
			hp = 40.0
			speed = 3.2
			size = rng.randf_range(1.15, 1.45)
		"floater":
			hostile = false
			hp = 25.0
			speed = 2.2
			size = rng.randf_range(0.6, 0.8)
			_hover = rng.randf_range(1.6, 2.8)
		"stalker":
			hostile = true
			hp = 70.0
			speed = 5.6
			size = rng.randf_range(1.0, 1.3)
			hide_col = hide_col.darkened(0.3)
			accent = Color(0.42, 0.20, 0.16)
		_:
			pass
	if pal.biome == "earth":
		hide_col = Color(0.55, 0.38, 0.22).darkened(rng.randf_range(0.0, 0.25))
		accent = Color(0.82, 0.70, 0.52)
		dark = Color(0.16, 0.11, 0.08)
	max_hp = hp
	var S := size
	var hide := _hide_mat(hide_col)
	var hide_light := _hide_mat(accent)
	var hoof := _mat(dark)
	var eye := _mat(Color(0.05, 0.04, 0.04), 0.6)
	eye.roughness = 0.15

	if species == "stalker":
		_build_stalker(hide, hide_light, hoof, accent, S)
		return

	# body mass: deep chest, tucked belly, rounded rump (nose is +Z)
	_body.add_child(_mesh(MeshKit.loft([[-0.70 * S, 0.04 * S, 0.05 * S, 1.02 * S], [-0.58 * S, 0.24 * S, 0.27 * S, 1.02 * S],
		[-0.32 * S, 0.32 * S, 0.35 * S, 1.0 * S], [0.02 * S, 0.27 * S, 0.29 * S, 1.02 * S], [0.34 * S, 0.33 * S, 0.40 * S, 1.0 * S],
		[0.56 * S, 0.25 * S, 0.32 * S, 1.04 * S], [0.70 * S, 0.05 * S, 0.08 * S, 1.08 * S]], 22, 0.9), hide, Vector3.ZERO))
	# neck rises from the shoulders to a long-muzzled head
	var npos := Vector3(0, 1.08 * S, 0.52 * S)
	_neck = Node3D.new()
	_neck.position = npos
	_body.add_child(_neck)
	_neck.add_child(_mesh(MeshKit.tube([[0.0, 0.17 * S, 0.22 * S, 0.0], [0.28 * S, 0.12 * S, 0.15 * S, 0.0], [0.58 * S, 0.085 * S, 0.10 * S, 0.0]], 16, 1.0), hide, Vector3.ZERO, Vector3(36, 0, 0)))
	var head_node := Node3D.new()
	head_node.position = Vector3(0, 1.58 * S, 0.88 * S) - npos
	head_node.rotation_degrees.x = 14
	_neck.add_child(head_node)
	head_node.add_child(_mesh(MeshKit.loft([[-0.13 * S, 0.05 * S, 0.06 * S, 0.0], [-0.04 * S, 0.13 * S, 0.135 * S, 0.0], [0.10 * S, 0.11 * S, 0.11 * S, -0.01 * S],
		[0.24 * S, 0.065 * S, 0.07 * S, -0.04 * S], [0.36 * S, 0.055 * S, 0.055 * S, -0.055 * S], [0.39 * S, 0.01, 0.01, -0.055 * S]], 16, 0.9), hide, Vector3.ZERO))
	head_node.add_child(_mesh(MeshKit.rounded(Vector3(0.1, 0.08, 0.06) * S, 0.8), hoof, Vector3(0, -0.055 * S, 0.37 * S)))
	var horn_mat: Material = _mat(accent) if hostile else hide_light
	for side in [-1.0, 1.0]:
		head_node.add_child(_mesh(MeshKit.rounded(Vector3(0.04, 0.04, 0.03) * S, 1.0), eye, Vector3(0.108 * S * side, 0.035 * S, 0.06 * S)))
		head_node.add_child(_mesh(MeshKit.rounded(Vector3(0.06, 0.19, 0.035) * S, 0.9), hide, Vector3(0.14 * S * side, 0.12 * S, -0.06 * S), Vector3(0, 0, -48 * side)))
		# branched horns
		head_node.add_child(_mesh(MeshKit.cyl(0.016 * S, 0.032 * S, 0.34 * S, 7), horn_mat, Vector3(0.11 * S * side, 0.27 * S, -0.08 * S), Vector3(-18, 0, -24 * side)))
		head_node.add_child(_mesh(MeshKit.cyl(0.004, 0.018 * S, 0.2 * S, 6), horn_mat, Vector3(0.17 * S * side, 0.36 * S, -0.03 * S), Vector3(38, 0, -34 * side)))
	if hostile:
		for i in 5:
			_body.add_child(_mesh(MeshKit.cyl(0.0, 0.055 * S, 0.2 * S, 6), _mat(accent), Vector3(0, (1.38 - absf(i - 2.0) * 0.02) * S, (-0.42 + i * 0.22) * S), Vector3(-18, 0, 0)))
	# tail with a pale tuft
	_body.add_child(_mesh(MeshKit.tube([[-0.5 * S, 0.02 * S, 0.02 * S, 0.0], [0.0, 0.075 * S, 0.075 * S, 0.0]], 10, 1.0), hide, Vector3(0, 1.12 * S, -0.66 * S), Vector3(34, 0, 0)))
	_body.add_child(_mesh(MeshKit.rounded(Vector3(0.11, 0.2, 0.11) * S, 1.0), hide_light, Vector3(0, 0.66 * S, -0.98 * S), Vector3(34, 0, 0)))

	# four jointed legs: heavy upper, slim lower with a knee, dark hoof
	for i in 4:
		var front := i < 2
		var sx := 1.0 if i % 2 == 0 else -1.0
		var leg := Node3D.new()
		leg.position = Vector3(0.2 * S * sx, 0.92 * S, (0.42 if front else -0.44) * S)
		_body.add_child(leg)
		var thick := 1.0 if front else 1.35
		leg.add_child(_mesh(MeshKit.tube([[-0.46 * S, 0.05 * S, 0.055 * S, 0.0], [-0.24 * S, 0.072 * S * thick, 0.095 * S * thick, 0.0], [0.08 * S, 0.1 * S * thick, 0.14 * S * thick, 0.0]], 12, 1.0), hide, Vector3.ZERO))
		var knee := Node3D.new()
		knee.position.y = -0.45 * S
		leg.add_child(knee)
		knee.add_child(_mesh(MeshKit.tube([[-0.43 * S, 0.035 * S, 0.04 * S, 0.0], [-0.3 * S, 0.028 * S, 0.033 * S, 0.0], [0.02 * S, 0.052 * S, 0.06 * S, 0.0]], 10, 1.0), hide, Vector3.ZERO))
		knee.add_child(_mesh(MeshKit.tube([[-0.48 * S, 0.062 * S, 0.075 * S, 0.012 * S], [-0.41 * S, 0.042 * S, 0.048 * S, 0.0]], 10, 0.8), hoof, Vector3.ZERO))
		_legs.append(leg)

	if species == "floater":
		# no legs: a gas bladder and trailing tendrils instead
		for l in _legs:
			l.visible = false
		var sac := SphereMesh.new()
		sac.radius = 0.5 * S
		sac.height = 0.8 * S
		_body.add_child(_mesh(sac, hide_light, Vector3(0, 1.5 * S, 0.1 * S), Vector3.ZERO, Vector3(1.0, 0.8, 1.1)))
		for i in 3:
			var tend := CylinderMesh.new()
			tend.top_radius = 0.02
			tend.bottom_radius = 0.05
			tend.height = 0.9 * S
			_body.add_child(_mesh(tend, hide, Vector3((float(i) - 1.0) * 0.22 * S, 0.55 * S, 0.15 * S)))

	if hostile:
		for i in 5:
			var spike := CylinderMesh.new()
			spike.top_radius = 0.0
			spike.bottom_radius = 0.07 * S
			spike.height = 0.34 * S
			var ang := float(i) / 5.0 * TAU
			_body.add_child(_mesh(spike, _mat(accent), Vector3(cos(ang) * 0.28 * S, 1.32 * S, sin(ang) * 0.24 * S), Vector3(cos(ang) * 18.0, 0, sin(ang) * 18.0)))


func _threat_update(delta: float, dist: float, to_player: Vector3) -> void:
	match state:
		State.GRAZE, State.WANDER, State.FLEE:
			if dist < aggro_range and _state_t <= 0.0:
				_enter(State.ALERT, 0.7)
				_state_timer = 0.0
				var synth := get_tree().get_first_node_in_group("audio")
				if synth and synth.has_method("play_at"):
					synth.play_at("growl", global_position, -6.0, randf_range(0.9, 1.1))
		State.ALERT:
			_state_t -= delta
			if _state_t <= 0.0:
				_enter(State.CHASE, 0.0)
		State.CHASE:
			if dist < 3.1 * size and attack_cd <= 0.0:
				_enter(State.WINDUP, 0.62)
				_struck = false
			elif dist > aggro_range * 1.8:
				_enter(State.GRAZE, 0.0)
		State.WINDUP:
			_state_t -= delta
			if _state_t <= 0.0:
				_enter(State.STRIKE, 0.24)
				_struck = false
				var flat := Vector3(to_player.x, 0, to_player.z).normalized()
				_lunge = flat * 9.0
				var synth := get_tree().get_first_node_in_group("audio")
				if synth and synth.has_method("play_at"):
					synth.play_at("swipe", global_position, -5.0, randf_range(0.9, 1.1))
		State.STRIKE:
			_state_t -= delta
			if not _struck and dist < 3.6 * size:
				_struck = true
				player.damage(damage, true, global_position)
				if player.has_method("toast"):
					player.toast.emit("%s struck you" % species.capitalize())
				var synth := get_tree().get_first_node_in_group("audio")
				if synth and synth.has_method("play"):
					synth.play("hit", -6.0, 1.0)
			if _state_t <= 0.0:
				attack_cd = 1.5
				_enter(State.RECOVER, 0.85)
		State.RECOVER:
			_state_t -= delta
			if _state_t <= 0.0:
				_enter(State.CHASE, 0.0)
		State.STAGGER:
			_state_t -= delta
			if _state_t <= 0.0:
				_enter(State.CHASE, 0.0)


## The hostile species: a hunched ambush predator. High shoulder hump over a
## low-slung rear, wedge head carried low with an open fanged jaw, bone plates
## across the shoulders and a ridge of long spines down the back. Heavy
## clawed forelimbs, wide stance.
func _build_stalker(hide: Material, hide_light: Material, hoof: Material, accent: Color, S: float) -> void:
	# faint bioluminescence in the horns, fangs and shoulder plates: the animal
	# carries its own light, so it is findable on a world with no sunlight to spare
	var bone := _mat(accent.lightened(0.08), 0.32)
	bone.roughness = 0.5
	var plate := _mat(accent.darkened(0.15), 0.22)
	plate.roughness = 0.45
	plate.metallic = 0.15
	var glow_eye := _mat(Color(1.0, 0.55, 0.15), 2.2)
	# hunched trunk: chest and shoulder hump high, back sloping down to the hips
	_body.add_child(_mesh(MeshKit.loft([
		[-0.82 * S, 0.10 * S, 0.10 * S, 0.92 * S],
		[-0.62 * S, 0.30 * S, 0.26 * S, 0.98 * S],
		[-0.30 * S, 0.36 * S, 0.30 * S, 1.06 * S],
		[0.06 * S, 0.44 * S, 0.40 * S, 1.16 * S],
		[0.34 * S, 0.50 * S, 0.46 * S, 1.24 * S],
		[0.58 * S, 0.40 * S, 0.40 * S, 1.20 * S],
		[0.78 * S, 0.20 * S, 0.22 * S, 1.10 * S]], 22, 0.85), hide, Vector3.ZERO))
	# low-slung neck and wedge head, carried forward and down
	var npos := Vector3(0, 1.18 * S, 0.70 * S)
	_neck = Node3D.new()
	_neck.position = npos
	_body.add_child(_neck)
	_neck.add_child(_mesh(MeshKit.tube([[-0.1 * S, 0.26 * S, 0.30 * S, 0.0], [0.12 * S, 0.2 * S, 0.22 * S, 0.0], [0.34 * S, 0.15 * S, 0.16 * S, 0.0]], 16, 1.0), hide, Vector3.ZERO, Vector3(74, 0, 0)))
	var head_node := Node3D.new()
	head_node.position = Vector3(0, -0.08 * S, 0.46 * S)
	head_node.rotation_degrees.x = 26
	_neck.add_child(head_node)
	# skull: broad at the back, tapering to a flat snout
	head_node.add_child(_mesh(MeshKit.loft([[-0.16 * S, 0.06 * S, 0.07 * S, 0.0], [-0.06 * S, 0.17 * S, 0.17 * S, 0.0], [0.08 * S, 0.19 * S, 0.15 * S, -0.01 * S],
		[0.24 * S, 0.14 * S, 0.10 * S, -0.03 * S], [0.40 * S, 0.09 * S, 0.065 * S, -0.04 * S], [0.46 * S, 0.02 * S, 0.02 * S, -0.04 * S]], 16, 0.9), hide, Vector3.ZERO))
	# lower jaw, hinged open
	var jaw := Node3D.new()
	jaw.position = Vector3(0, -0.06 * S, 0.02 * S)
	jaw.rotation_degrees.x = 24
	head_node.add_child(jaw)
	jaw.add_child(_mesh(MeshKit.loft([[-0.08 * S, 0.07 * S, 0.045 * S, 0.0], [0.1 * S, 0.1 * S, 0.05 * S, -0.005 * S], [0.3 * S, 0.075 * S, 0.035 * S, -0.01 * S], [0.4 * S, 0.02 * S, 0.02 * S, -0.01 * S]], 14, 0.9), hide_light, Vector3.ZERO))
	# fangs: upper and lower rows, longest at the front
	for side in [-1.0, 1.0]:
		for k in 4:
			var fz := 0.14 + k * 0.075
			var fl := (0.13 - k * 0.012) * S
			head_node.add_child(_mesh(MeshKit.cyl(0.0, 0.022 * S, fl, 6), bone, Vector3(0.075 * S * side * (1.0 - k * 0.08), -0.075 * S, fz * S), Vector3(172, 0, 0)))
			jaw.add_child(_mesh(MeshKit.cyl(0.0, 0.02 * S, fl * 0.8, 6), bone, Vector3(0.06 * S * side * (1.0 - k * 0.08), 0.035 * S, fz * S), Vector3(-8, 0, 0)))
		# brow ridge and glowing eye set under it
		head_node.add_child(_mesh(MeshKit.rounded(Vector3(0.07, 0.05, 0.2) * S, 0.6), plate, Vector3(0.12 * S * side, 0.1 * S, 0.08 * S), Vector3(-12, 0, -16 * side)))
		head_node.add_child(_mesh(MeshKit.rounded(Vector3(0.045, 0.035, 0.045) * S, 0.9), glow_eye, Vector3(0.145 * S * side, 0.055 * S, 0.13 * S)))
		# swept-back horns, like a bull
		head_node.add_child(_mesh(MeshKit.cyl(0.006, 0.05 * S, 0.34 * S, 7), bone, Vector3(0.17 * S * side, 0.18 * S, -0.02 * S), Vector3(-38, 0, -58 * side)))
		# cheek frills / mandible spurs
		head_node.add_child(_mesh(MeshKit.cyl(0.0, 0.04 * S, 0.24 * S, 6), plate, Vector3(0.19 * S * side, 0.0, -0.04 * S), Vector3(-30, 0, -96 * side)))
	# shoulder plates: two overlapping slabs over each shoulder
	for side in [-1.0, 1.0]:
		_body.add_child(_mesh(MeshKit.rounded(Vector3(0.16, 0.34, 0.52) * S, 0.55), plate, Vector3(0.4 * S * side, 1.5 * S, 0.36 * S), Vector3(8, 0, -28 * side)))
		_body.add_child(_mesh(MeshKit.rounded(Vector3(0.12, 0.26, 0.38) * S, 0.55), plate, Vector3(0.34 * S * side, 1.44 * S, 0.06 * S), Vector3(4, 0, -32 * side)))
		_body.add_child(_mesh(MeshKit.cyl(0.0, 0.05 * S, 0.22 * S, 6), bone, Vector3(0.52 * S * side, 1.66 * S, 0.36 * S), Vector3(-18, 0, -36 * side)))
	# dorsal spine ridge, tallest over the shoulders
	for i in 9:
		var u := float(i) / 8.0
		var z := lerpf(0.62, -0.72, u)
		var y := lerpf(1.58, 1.16, u)
		var h := lerpf(0.42, 0.2, absf(u - 0.18) * 1.4)
		_body.add_child(_mesh(MeshKit.cyl(0.0, 0.055 * S, h * S, 6), plate if i % 2 == 0 else bone, Vector3(0, y * S, z * S), Vector3(-38, 0, 0)))
	# whip tail with a spiked tip
	_body.add_child(_mesh(MeshKit.tube([[-0.52 * S, 0.04 * S, 0.04 * S, 0.0], [-0.2 * S, 0.09 * S, 0.09 * S, 0.0], [0.0, 0.13 * S, 0.13 * S, 0.0]], 10, 1.0), hide, Vector3(0, 0.96 * S, -0.72 * S), Vector3(48, 0, 0)))
	_body.add_child(_mesh(MeshKit.cyl(0.0, 0.07 * S, 0.22 * S, 6), bone, Vector3(0, 0.56 * S, -1.24 * S), Vector3(130, 0, 0)))
	# four limbs: massive clawed forelimbs, crouched hind legs, wide stance
	for i in 4:
		var front := i < 2
		var sx := 1.0 if i % 2 == 0 else -1.0
		var leg := Node3D.new()
		leg.position = Vector3((0.42 if front else 0.3) * S * sx, 0.94 * S, (0.44 if front else -0.52) * S)
		leg.rotation.z = -0.13 * sx
		_body.add_child(leg)
		var thick := 1.5 if front else 1.05
		leg.add_child(_mesh(MeshKit.tube([[-0.5 * S, 0.075 * S * thick, 0.085 * S * thick, 0.0], [-0.26 * S, 0.1 * S * thick, 0.13 * S * thick, 0.0], [0.1 * S, 0.16 * S * thick, 0.2 * S * thick, 0.0]], 12, 1.0), hide, Vector3.ZERO))
		var knee := Node3D.new()
		knee.position.y = -0.48 * S
		leg.add_child(knee)
		knee.add_child(_mesh(MeshKit.tube([[-0.46 * S, 0.045 * S, 0.05 * S, 0.0], [-0.3 * S, 0.04 * S, 0.05 * S, 0.0], [0.02 * S, 0.07 * S * thick, 0.085 * S * thick, 0.0]], 10, 1.0), hide, Vector3.ZERO))
		knee.add_child(_mesh(MeshKit.tube([[-0.48 * S, 0.085 * S, 0.1 * S, 0.025 * S], [-0.41 * S, 0.06 * S, 0.07 * S, 0.01 * S]], 10, 0.8), hoof, Vector3.ZERO))
		# three hooked claws
		for c in 3:
			knee.add_child(_mesh(MeshKit.cyl(0.0, 0.03 * S, 0.17 * S, 5), bone, Vector3((float(c) - 1.0) * 0.06 * S, -0.47 * S, 0.1 * S), Vector3(118, 0, (float(c) - 1.0) * -14)))
		_legs.append(leg)


func _pick_wander(rng: RandomNumberGenerator) -> void:
	# grazers keep their distance: a deer nose in the camera is not wildlife,
	# and on the first frame it hides the thing the guide points at
	var pick := home
	for attempt in 6:
		var a := rng.randf() * TAU
		var r := rng.randf_range(3.0, 14.0)
		var t := home + Vector3(cos(a) * r, 0, sin(a) * r)
		if world.planet.has_water and world.height_at(t.x, t.z) < world.planet.sea_level + 1.0:
			continue
		if not hostile and player != null and t.distance_to(player.global_position) < 12.0:
			continue
		pick = t
		break
	target = pick
	_state_timer = rng.randf_range(2.0, 5.0)


func take_damage(amount: float, at: Vector3 = Vector3.ZERO, dir: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	hp -= amount
	_flash = 0.12
	for m in _mats:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.86, 0.62)
		m.emission_energy_multiplier = 0.4 + float(m.get_meta("glow", 0.0))
	_hp_time = 2.5
	if hostile and hp > 0.0:
		# hit reaction: shoved back, staggers out of a wind-up, turns to fight
		_knock += Vector3(dir.x, 0, dir.z).normalized() * 8.0
		if state == State.WINDUP or state == State.STRIKE:
			_enter(State.STAGGER, 0.62)
		elif state == State.GRAZE or state == State.WANDER:
			_enter(State.CHASE, 0.0)
		if attack_cd < 0.5:
			attack_cd = 0.5
	if hp <= 0.0:
		_die(dir)


## Back to the material's own resting glow after a hit flash or an attack tell.
func _restore_glow(m: StandardMaterial3D) -> void:
	var base := float(m.get_meta("glow", 0.0))
	m.emission = m.get_meta("glow_col", Color.WHITE)
	m.emission_energy_multiplier = base
	m.emission_enabled = base > 0.01


func _enter(s: State, t: float) -> void:
	state = s
	_state_t = t


func _die(dir: Vector3 = Vector3.ZERO) -> void:
	_dead = true
	state = State.DEAD
	if _hp_bar != null:
		_hp_bar.visible = false
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.emitting = true
	burst.amount = 34
	burst.lifetime = 0.9
	burst.explosiveness = 0.9
	burst.direction = Vector3(0, 1, 0)
	burst.spread = 180.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 6.5
	burst.gravity = Vector3(0, -6, 0)
	burst.scale_amount_min = 0.06
	burst.scale_amount_max = 0.16
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.material_override = m
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.3)
	burst.mesh = q
	burst.color = Color(0.5, 0.85, 1.0) if hostile else Color(0.9, 0.8, 0.6)
	var parent := get_parent()
	if parent != null:
		parent.add_child(burst)
		burst.global_position = global_position + Vector3(0, size, 0)
	died.emit(self)
	# the body stays where it fell: knees buckle, it rolls onto its side, settles, then dissolves
	if dir.length() > 0.01:
		_knock = Vector3(dir.x, 0, dir.z).normalized() * 3.0
	var tw := create_tween()
	tw.tween_property(_body, "rotation:z", 1.42, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(_body, "position:y", -0.32 * size, 0.55)
	tw.parallel().tween_property(_body, "rotation:x", 0.12, 0.55)
	tw.tween_interval(6.5)
	tw.tween_property(_body, "position:y", -0.9 * size, 2.2)
	tw.tween_callback(queue_free)


func _build_hp_bar() -> void:
	if _hp_bar != null:
		return
	_hp_bar = Node3D.new()
	_hp_bar.position = Vector3(0, 2.05 * size, 0)
	add_child(_hp_bar)
	var back := MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(0.92, 0.09)
	back.mesh = bq
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.02, 0.03, 0.04, 0.8)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bm.no_depth_test = true
	back.material_override = bm
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_bar.add_child(back)
	_hp_fill = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.88, 0.06)
	_hp_fill.mesh = fq
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(0.95, 0.32, 0.24)
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.no_depth_test = true
	_hp_fill.material_override = fm
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_fill.position = Vector3(0, 0, 0.002)
	_hp_bar.add_child(_hp_fill)
	_hp_bar.visible = false


func _process(delta: float) -> void:
	if _dead or player == null or world == null:
		return
	_t += delta
	_state_timer -= delta
	attack_cd = max(0.0, attack_cd - delta)
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			for m in _mats:
				_restore_glow(m)
				m.emission = m.albedo_color

	var to_player := player.global_position - global_position
	var dist := to_player.length()
	var move_dir := Vector3.ZERO
	var speed_want := 0.0

	if hostile and not docile:
		_threat_update(delta, dist, to_player)
	match state:
		State.GRAZE:
			speed_want = 0.0
			if _state_timer <= 0.0:
				var rng := RandomNumberGenerator.new()
				rng.seed = int(global_position.x * 13.0 + global_position.z * 7.0 + _t * 100.0)
				_pick_wander(rng)
				state = State.WANDER
		State.WANDER:
			move_dir = (target - global_position)
			move_dir.y = 0.0
			if move_dir.length() < 1.5:
				state = State.GRAZE
				_state_timer = 2.0
			else:
				move_dir = move_dir.normalized()
				speed_want = speed * 0.45
		State.FLEE:
			move_dir = -to_player
			move_dir.y = 0.0
			move_dir = move_dir.normalized()
			speed_want = speed
		State.CHASE:
			move_dir = Vector3(to_player.x, 0, to_player.z).normalized()
			speed_want = speed
		State.ALERT:
			speed_want = 0.0
			move_dir = Vector3(to_player.x, 0, to_player.z).normalized()
		State.WINDUP:
			speed_want = 0.0
			move_dir = Vector3(to_player.x, 0, to_player.z).normalized()
		State.STRIKE:
			speed_want = 0.0
		State.RECOVER, State.STAGGER:
			speed_want = 0.0

	# never stand in his face: a docile animal that finds itself too close turns
	# and walks off, so the lens stays clear on the landing site
	if not hostile and dist < 8.0:
		move_dir = -to_player
		move_dir.y = 0.0
		if move_dir.length() > 0.01:
			move_dir = move_dir.normalized()
			speed_want = speed

	_speed_cur = lerp(_speed_cur, speed_want, delta * 4.0)
	if state == State.STRIKE:
		var lp := global_position + _lunge * delta
		global_position.x = lp.x
		global_position.z = lp.z
	if _knock.length() > 0.05:
		var kp := global_position + _knock * delta
		var kh: float = world.height_at(kp.x, kp.z)
		if not (world.planet.has_water and kh < world.planet.sea_level - 0.5):
			global_position.x = kp.x
			global_position.z = kp.z
		_knock = _knock.move_toward(Vector3.ZERO, 14.0 * delta)
	if move_dir.length() > 0.01:
		var next := global_position + move_dir * _speed_cur * delta
		var ground: float = world.height_at(next.x, next.z)
		if world.planet.has_water and ground < world.planet.sea_level - 0.5:
			# do not walk into the ocean
			next = global_position
			ground = world.height_at(next.x, next.z)
		global_position.x = next.x
		global_position.z = next.z
		var lift: float = _hover + sin(_t * 1.6) * 0.12 if _hover > 0.0 else 0.0
		var target_y: float = ground + lift
		global_position.y = lerp(global_position.y, target_y, delta * 8.0)
		var face := atan2(move_dir.x, move_dir.z)
		_body.rotation.y = lerp_angle(_body.rotation.y, face, delta * 6.0)
	else:
		var ground: float = world.height_at(global_position.x, global_position.z)
		var lift: float = _hover + sin(_t * 1.6) * 0.12 if _hover > 0.0 else 0.0
		global_position.y = lerp(global_position.y, ground + lift, delta * 8.0)

	_pose_hostile(delta)
	_gait(delta)
	if _hp_bar != null and _hp_bar.visible:
		_hp_time -= delta
		if _hp_time <= 0.0 or _dead:
			_hp_bar.visible = false


## Telegraph and attack poses for hostile animals: rears back, flares spines
## and glows before lunging; recoils when staggered.
func _pose_hostile(delta: float) -> void:
	if not hostile or _dead:
		return
	if _hp_bar == null:
		_build_hp_bar()
	var want_vis := _hp_time > 0.0 and hp < max_hp
	_hp_bar.visible = want_vis
	if want_vis:
		var f := clampf(hp / max_hp, 0.0, 1.0)
		_hp_fill.scale.x = maxf(f, 0.001)
		_hp_fill.position.x = -0.44 * (1.0 - f)
		_hp_bar.global_rotation = Vector3.ZERO
		if player.camera:
			_hp_bar.global_rotation.y = atan2(player.camera.global_position.x - _hp_bar.global_position.x, player.camera.global_position.z - _hp_bar.global_position.z)
	var rear := 0.0
	if state == State.WINDUP:
		rear = -0.34 * sin(PI * clampf(1.0 - _state_t / 0.62, 0.0, 1.0))
	elif state == State.STRIKE:
		rear = 0.3
	elif state == State.STAGGER:
		rear = 0.18
	_body.rotation.x += lerpf(0.0, rear, minf(1.0, delta * 14.0))
	_body.position.z += rear * 0.4 * size
	var flare := 0.0
	if state == State.WINDUP:
		flare = clampf(1.0 - _state_t / 0.62, 0.0, 1.0)
		# the tell: the hide heats up from dull ember to a bright warning before
		# the lunge, so a player watching it knows what is coming
		for m in _mats:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.32, 0.16)
			m.emission_energy_multiplier = 0.1 + flare * flare * 2.2
		_tell_on = true
	elif _tell_on and _flash <= 0.0:
		for m in _mats:
			_restore_glow(m)
		_tell_on = false
	_body.scale = Vector3.ONE * (1.0 + flare * 0.09)


## Four-beat walk or two-beat trot. Each foot spends most of the cycle planted
## and sweeping backwards, then folds at the knee and swings forward. The cycle
## rate follows ground speed so the feet do not slide.
func _gait(delta: float) -> void:
	if _legs.size() < 4:
		return
	var S := size
	var running := _speed_cur > speed * 0.65
	var amount := clampf(_speed_cur / 0.8, 0.0, 1.0)
	var reach := 0.55 if running else 0.38
	var duty := 0.5 if running else 0.66
	var stride := 2.0 * 0.92 * S * sin(reach)
	_cycle = fposmod(_cycle + delta * _speed_cur * duty / stride, 1.0)
	# order: front pair, hind pair; walk is hind, fore, other hind, other fore
	var offs: Array = [0.0, 0.5, 0.5, 0.0] if running else [0.25, 0.75, 0.0, 0.5]
	for i in 4:
		var u := fposmod(_cycle + float(offs[i]), 1.0)
		var swing_a := 0.0
		var bend := 0.0
		if u < duty:
			swing_a = lerpf(-reach, reach, u / duty)
		else:
			var k := (u - duty) / (1.0 - duty)
			swing_a = lerpf(reach, -reach, smoothstep(0.0, 1.0, k))
			bend = sin(PI * k)
		_legs[i].rotation.x = swing_a * amount
		var knee := _legs[i].get_child(1) as Node3D
		# fore knees fold the hoof back, hind hocks fold it forward and up
		knee.rotation.x = bend * amount * (1.25 if i < 2 else -0.95)
	# the body rises twice per cycle, pitches a little and the head nods
	var beat := _cycle * TAU * (1.0 if running else 2.0)
	var idle := sin(_t * 1.3) * 0.008
	_body.position.y = (cos(beat) * (0.085 if running else 0.04) - 0.04) * S * amount + idle * S
	_body.rotation.x = sin(beat) * (0.05 if running else 0.022) * amount
	if _neck != null:
		var graze := 0.95 if state == State.GRAZE and amount < 0.2 and fposmod(_t * 0.11, 1.0) < 0.55 else 0.0
		_neck.rotation.x = lerpf(_neck.rotation.x, graze + sin(beat + 0.9) * 0.07 * amount, minf(1.0, delta * 3.0))
