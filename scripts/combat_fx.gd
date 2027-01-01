class_name CombatFX
extends RefCounted
## Short-lived combat visuals: impact sparks, muzzle flash, energy bolts.


static func _add_mat(c: Color, energy: float, additive: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	return m


static func _particles(parent: Node, pos: Vector3, normal: Vector3, count: int, color: Color, speed: float, size: float, life: float, spread: float, gravity: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = count
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = normal
	p.spread = spread
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 2.0
	p.damping_max = 5.0
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = color
	p.material_override = _add_mat(Color.WHITE, 3.0)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	p.mesh = q
	p.position = pos
	parent.add_child(p)
	p.get_tree().create_timer(life + 0.4).timeout.connect(p.queue_free)
	return p


## Rock or ground hit: hot orange sparks and a brief flash of dust.
static func rock_hit(parent: Node, pos: Vector3, normal: Vector3, tint: Color = Color(1.0, 0.72, 0.35)) -> void:
	_particles(parent, pos + normal * 0.05, normal, 16, tint, 7.0, 0.06, 0.45, 65.0, 9.0)
	_particles(parent, pos + normal * 0.08, normal, 6, Color(0.55, 0.48, 0.42, 0.55), 1.6, 0.28, 0.8, 55.0, 0.6)
	flash(parent, pos + normal * 0.1, 0.1, tint, 0.055)


## Creature hit: bright cyan-white energy splash plus embers.
static func creature_hit(parent: Node, pos: Vector3, from: Vector3, lethal: bool = false) -> void:
	var n := (pos - from).normalized()
	var c := Color(0.45, 0.85, 1.0) if not lethal else Color(1.0, 0.55, 0.25)
	_particles(parent, pos, n, 20, c, 8.0, 0.06, 0.4, 80.0, 4.0)
	_particles(parent, pos, Vector3.UP, 8, Color(1.0, 0.6, 0.3), 3.0, 0.05, 0.6, 110.0, 8.0)
	flash(parent, pos, 0.12, c, 0.06)


## Ground dust: soft, non-additive, spreads and fades. Used where a hull meets
## the surface on touchdown or lifts off it.
static func dust_puff(parent: Node, pos: Vector3, tint: Color = Color(0.72, 0.67, 0.58)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 26
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.direction = Vector3.UP
	p.spread = 88.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.5
	p.gravity = Vector3(0, -0.7, 0)
	p.damping_min = 2.4
	p.damping_max = 4.2
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.15
	p.color = Color(tint.r, tint.g, tint.b, 0.3)
	var m := _add_mat(Color.WHITE, 0.0, false)
	m.emission_enabled = false
	p.material_override = m
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	p.mesh = q
	p.position = pos
	parent.add_child(p)
	p.get_tree().create_timer(p.lifetime + 0.4).timeout.connect(p.queue_free)


static func flash(parent: Node, pos: Vector3, radius: float, color: Color, life: float) -> void:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	mi.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r, color.g, color.b, 0.9)
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 1.6
	l.omni_range = radius * 10.0
	l.position = pos
	parent.add_child(l)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.chain().tween_callback(mi.queue_free)
	var tw2 := l.create_tween()
	tw2.tween_property(l, "light_energy", 0.0, life)
	tw2.tween_callback(l.queue_free)


static func bolt_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	var r := 0.038
	var l := 1.3
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var p0 := Vector3(cos(a) * r, sin(a) * r, 0)
		var p1 := Vector3(cos(b) * r, sin(b) * r, 0)
		var q0 := Vector3(cos(a) * r * 0.4, sin(a) * r * 0.4, l)
		var q1 := Vector3(cos(b) * r * 0.4, sin(b) * r * 0.4, l)
		for tri: Array in [[p0, p1, q1], [p0, q1, q0]]:
			var nrm: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			for v in tri:
				st.set_normal(nrm)
				st.set_color(Color.WHITE)
				st.add_vertex(v)
	return st.commit()
