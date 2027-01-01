class_name PirateShip
extends Node3D
## A raider in orbit: chases the explorer, fires bursts, and comes apart when
## its shield and hull are gone. The wreck keeps drifting with the debris.

signal destroyed(at: Vector3, by_player: bool)
signal hit_player(amount: float)

const CHASE_SPEED := 96.0
const STRAFE_SPEED := 34.0
const FIRE_RANGE := 620.0
const FIRE_CD := 2.2
const BOLT_SPEED := 210.0
const BOLT_DAMAGE := 3.5

var shield := 55.0
var max_shield := 55.0
var hull := 90.0
var max_hull := 90.0
var velocity := Vector3.ZERO
var wrecked := false
var target: Node3D
var _t := 0.0
var _fire_t := 2.0
var _hit_t := 0.0
var _roll := 0.0
var _spin := Vector3.ZERO
var _glow: Array[StandardMaterial3D] = []
var _bolts: Array = []
var _bolt_mesh: ArrayMesh
var _bolt_mat: StandardMaterial3D
var _wreck_t := 0.0
var _debris: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func setup(p_target: Node3D, seed_no: int) -> void:
	target = p_target
	_rng.seed = seed_no
	_bolt_mesh = CombatFX.bolt_mesh()
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(1.0, 0.62, 0.3)
	_bolt_mat.emission_enabled = true
	_bolt_mat.emission = Color(1.0, 0.45, 0.15)
	_bolt_mat.emission_energy_multiplier = 7.0
	_build()


func _build() -> void:
	var dark := MeshKit.material(Color(0.36, 0.28, 0.29), 0.38, 0.6)
	var mid := MeshKit.material(Color(0.62, 0.24, 0.19), 0.42, 0.45)
	var bone := MeshKit.material(Color(0.68, 0.62, 0.57), 0.42, 0.35)
	var glow := MeshKit.glowing(Color(1.0, 0.4, 0.12), 4.2)
	_glow.append(glow)
	# a soft red halo so a raider is findable against black space at range
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(1.0, 0.45, 0.25, 0.5), Color(1.0, 0.3, 0.12, 0.16), Color(1.0, 0.2, 0.1, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.albedo_texture = gt
	sm.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2(18, 18)
	var halo := MeshInstance3D.new()
	halo.mesh = quad
	halo.material_override = sm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	# forward hull: a wedge with a hooked nose
	MeshKit.add(self, MeshKit.loft([
		[-6.0, 0.04, 0.04, 0.0], [-4.6, 0.55, 0.4, 0.0], [-2.4, 0.95, 0.62, 0.0],
		[0.6, 1.15, 0.75, 0.0], [3.0, 0.95, 0.62, 0.0], [4.4, 0.5, 0.34, 0.0],
	], 18, 0.35), dark, Vector3.ZERO)
	MeshKit.add(self, MeshKit.rounded(Vector3(1.5, 0.6, 2.6), 0.4), mid, Vector3(0, 0.42, 0.4))
	MeshKit.add(self, MeshKit.rounded(Vector3(0.5, 0.34, 1.2), 0.5), bone, Vector3(0, 0.78, -1.4), Vector3(-8, 0, 0))
	# cockpit slit and running lights
	MeshKit.add(self, MeshKit.rounded(Vector3(0.7, 0.2, 0.3), 0.4), glow, Vector3(0, 0.72, -2.5))
	for side in [-1.0, 1.0]:
		# swept blade wings
		var wing := PackedVector2Array([Vector2(0.6 * side, -1.0), Vector2(4.4 * side, 1.6), Vector2(4.5 * side, 2.6), Vector2(0.6 * side, 2.4)])
		MeshKit.add(self, MeshKit.plate(wing, 0.14), mid, Vector3(0, 0.35, 0), Vector3(0, 0, -14.0 * side))
		MeshKit.add(self, MeshKit.cyl(0.09, 0.11, 2.4, 10), bone, Vector3(4.2 * side, 0.5, 2.2), Vector3(90, 0, 0))
		MeshKit.add(self, MeshKit.torus(0.3, 0.36), dark, Vector3(3.0 * side, 0.4, 2.6), Vector3(90, 0, 0))
		# wing-tip lamps: the silhouette has to read against black space
		var tip := MeshKit.glowing(Color(1.0, 0.28, 0.16), 5.5)
		MeshKit.add(self, MeshKit.rounded(Vector3(0.24, 0.13, 0.55), 0.5), tip, Vector3(4.35 * side, 0.5, 1.1))
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.32, 0.18)
		lamp.light_energy = 2.6
		lamp.omni_range = 22.0
		lamp.position = Vector3(4.3 * side, 0.5, 1.1)
		add_child(lamp)
		MeshKit.add(self, MeshKit.cyl(0.26, 0.26, 0.08), glow, Vector3(3.0 * side, 0.4, 2.66), Vector3(90, 0, 0))
		# chin guns
		MeshKit.add(self, MeshKit.cyl(0.06, 0.06, 1.1, 8), bone, Vector3(0.5 * side, -0.18, -2.6), Vector3(90, 0, 0))
	# a lamp so the raider reads against black space instead of vanishing
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.55, 0.35)
	lamp.light_energy = 2.2
	lamp.omni_range = 26.0
	lamp.shadow_enabled = false
	lamp.position = Vector3(0, 1.2, -1.0)
	add_child(lamp)
	# dorsal spikes give it a hostile silhouette
	for k in 3:
		MeshKit.add(self, MeshKit.cyl(0.0, 0.14, 0.9 - k * 0.16, 6), bone, Vector3(0, 0.95 + k * 0.05, 0.6 + k * 0.9), Vector3(-18, 0, 0))


func _process(delta: float) -> void:
	_t += delta
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
		for g in _glow:
			g.emission_energy_multiplier = 2.6 + 3.4 * (_hit_t / 0.12)
	if wrecked:
		_wreck(delta)
		return
	_chase(delta)
	_shoot(delta)
	_step_bolts(delta)


## He is diving for the deck: break off instead of shooting him into the
## ground. Clearing the target is enough - the chase, the guns and the bolts
## in flight all check it, so nothing reaches him once he is on his way down.
func break_off() -> void:
	if target != null and is_instance_valid(target):
		var away := global_position - target.global_position
		if away.length() < 1.0:
			away = Vector3.UP
		velocity = velocity.lerp(away.normalized() * CHASE_SPEED * 0.6, 0.6)
	target = null


func _chase(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to := target.global_position - global_position
	var dist := to.length()
	var dir := to.normalized()
	# hold a firing distance instead of ramming: close in, then orbit
	var lateral := dir.cross(Vector3.UP).normalized() * sin(_t * 0.55)
	var want := dir * CHASE_SPEED
	if dist < 200.0:
		want = -dir * STRAFE_SPEED * 1.2 + lateral * STRAFE_SPEED * 0.5
	elif dist < 340.0:
		want = lateral * STRAFE_SPEED + dir * CHASE_SPEED * 0.18
	velocity = velocity.move_toward(want, 42.0 * delta)
	global_position += velocity * delta
	if dir.length() > 0.1:
		var up := Vector3.UP if absf(dir.y) < 0.94 else Vector3.RIGHT
		var look := global_position + dir
		_roll = lerpf(_roll, clampf(-dir.cross(Vector3.UP).dot(Vector3.RIGHT) * 0.8, -0.7, 0.7), delta * 3.0)
		look_at(look, up)
		rotate_object_local(Vector3.FORWARD, _roll)


func _shoot(delta: float) -> void:
	_fire_t -= delta
	if target == null or not is_instance_valid(target) or _fire_t > 0.0:
		return
	var to := target.global_position - global_position
	if to.length() > FIRE_RANGE:
		return
	if (-global_transform.basis.z).dot(to.normalized()) < 0.86:
		return
	_fire_t = FIRE_CD * _rng.randf_range(0.85, 1.2)
	for side in [-1.0, 1.0]:
		var from := global_transform * Vector3(0.5 * side, -0.18, -3.2)
		var aim := target.global_position + Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-7, 7), _rng.randf_range(-9, 9))
		var dir := (aim - from).normalized()
		var b := MeshInstance3D.new()
		b.mesh = _bolt_mesh
		b.material_override = _bolt_mat
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.top_level = true
		add_child(b)
		b.look_at_from_position(from, from + dir, Vector3.UP)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.2)
		l.light_energy = 1.8
		l.omni_range = 9.0
		b.add_child(l)
		_bolts.append({"node": b, "dir": dir, "life": 4.0, "prev": from})


func _step_bolts(delta: float) -> void:
	var i := _bolts.size() - 1
	while i >= 0:
		var b: Dictionary = _bolts[i]
		b["life"] -= delta
		var node: MeshInstance3D = b["node"]
		if b["life"] <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_bolts.remove_at(i)
			i -= 1
			continue
		var prev: Vector3 = b["prev"]
		var next: Vector3 = prev + b["dir"] * BOLT_SPEED * delta
		if target != null and is_instance_valid(target) and next.distance_to(target.global_position) < 9.0:
			hit_player.emit(BOLT_DAMAGE)
			node.queue_free()
			_bolts.remove_at(i)
			i -= 1
			continue
		node.global_position = next
		b["prev"] = next
		i -= 1


func take_damage(amount: float, at: Vector3) -> void:
	if wrecked:
		return
	var absorbed := minf(shield, amount)
	shield -= absorbed
	hull -= amount - absorbed
	_hit_t = 0.12
	CombatFX.flash(get_parent(), at, 0.7, Color(1.0, 0.7, 0.3), 0.22)
	if hull <= 0.0:
		_explode()


func _explode() -> void:
	wrecked = true
	velocity *= 0.35
	_spin = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.6, 0.6))
	for g in _glow:
		g.emission_energy_multiplier = 0.2
	# debris: hull chunks thrown clear, drifting with the wreck
	var chunk := MeshKit.material(Color(0.1, 0.09, 0.1), 0.6, 0.4)
	for k in 7:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(_rng.randf_range(0.4, 1.6), _rng.randf_range(0.2, 0.8), _rng.randf_range(0.4, 1.8))
		m.mesh = box
		m.material_override = chunk
		m.top_level = true
		get_parent().add_child(m)
		m.global_position = global_position + Vector3(_rng.randf_range(-3, 3), _rng.randf_range(-2, 2), _rng.randf_range(-3, 3))
		m.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		_debris.append(m)
	CombatFX.flash(get_parent(), global_position, 4.0, Color(1.0, 0.55, 0.2), 0.5)
	destroyed.emit(global_position, true)


func _wreck(delta: float) -> void:
	_wreck_t += delta
	rotation += _spin * delta
	global_position += velocity * delta
	# the wreck tumbles away and dims out, it does not vanish on the spot
	if _wreck_t > 26.0:
		for d in _debris:
			if is_instance_valid(d):
				d.queue_free()
		queue_free()


func bolts() -> int:
	return _bolts.size()
