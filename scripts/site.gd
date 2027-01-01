class_name Site
extends Node3D
## One abandoned outpost per world, placed by the planet seed: a cracked dome,
## a leaning mast and a sealed crate. The crate is the cache - it opens once and
## pays what the seed decided, so a world has something on it that was put there
## rather than grown there.

signal cache_opened(reward: Dictionary)

const CACHE_REACH := 3.2

var planet_seed := 0
var looted := false
var cache_position := Vector3.ZERO
var reward: Dictionary = {}

var _crate: Node3D
var _seam: MeshInstance3D
var _lamp: OmniLight3D
var _marker: Label3D
var _t := 0.0


func build(seed_no: int, planet: PlanetParams, p_looted: bool, face_dir: Vector3 = Vector3.ZERO) -> void:
	planet_seed = seed_no
	looted = p_looted
	# the door and the crate face the way he will walk in from
	if face_dir.length() > 0.01:
		rotation.y = atan2(face_dir.x, face_dir.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no * 7919 + 13
	# what the cache holds is fixed by the seed, so the same world pays the same
	reward = {
		"ferrite": rng.randi_range(14, 26),
		"carbon": rng.randi_range(9, 18),
		"sodium": rng.randi_range(5, 12),
	}
	if rng.randf() < 0.5:
		reward["cell"] = 1
	_build(planet, rng)
	if looted:
		_close_crate()


func _build(planet: PlanetParams, rng: RandomNumberGenerator) -> void:
	var shell := MeshKit.material(Color(0.58, 0.6, 0.62), 0.55, 0.35)
	var dark := MeshKit.material(Color(0.24, 0.26, 0.29), 0.6, 0.3)
	var trim := MeshKit.material(Color(0.7, 0.34, 0.12), 0.5, 0.25)
	var glow := Color(0.45, 0.95, 0.9)

	# the floor pad it stands on
	MeshKit.add(self, MeshKit.cyl(3.4, 3.6, 0.18, 20), dark, Vector3(0, 0.09, 0))

	# a broken perimeter wall: the outpost reads as a ruin from any approach,
	# not as a shed, because the wall is broken rather than whole
	var wall_h := [1.15, 0.62, 1.4, 0.35, 1.0, 0.78]
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.32
		var seg := MeshKit.add(self, MeshKit.rounded(Vector3(1.5, float(wall_h[i]), 0.22), 0.08), shell,
			Vector3(cos(a) * 3.1, float(wall_h[i]) * 0.5, sin(a) * 3.1))
		seg.rotation.y = -a + PI * 0.5
		# a cap of trim on the two that are still standing tall
		if float(wall_h[i]) > 1.1:
			MeshKit.add(self, MeshKit.rounded(Vector3(1.55, 0.1, 0.3), 0.2), trim,
				Vector3(cos(a) * 3.1, float(wall_h[i]) + 0.04, sin(a) * 3.1)).rotation.y = -a + PI * 0.5

	# one slab that came down and stayed down
	var fallen := MeshKit.add(self, MeshKit.rounded(Vector3(2.1, 0.22, 0.9), 0.1), dark, Vector3(-2.6, 0.24, 2.4))
	fallen.rotation.y = 0.7
	fallen.rotation.z = 0.12

	# a dome that has lost a third of itself
	var dome := MeshKit.add(self, MeshKit.cyl(2.5, 2.6, 2.2, 18), shell, Vector3(0, 1.28, 0))
	dome.scale = Vector3(1.0, 1.0, 1.0)
	MeshKit.add(self, MeshKit.cyl(2.05, 2.5, 0.24, 18), trim, Vector3(0, 2.46, 0))
	# the missing wedge, said with two slabs rather than a cut mesh
	for i in 2:
		var a := 0.9 + float(i) * 0.42
		var slab := MeshKit.add(self, MeshKit.rounded(Vector3(1.1, 2.0, 0.28), 0.1), dark,
			Vector3(cos(a) * 2.1, 1.1, sin(a) * 2.1))
		slab.rotation.y = -a

	# door frame on the open side
	MeshKit.add(self, MeshKit.rounded(Vector3(0.16, 1.7, 0.16), 0.1), trim, Vector3(-1.05, 0.95, 1.9))
	MeshKit.add(self, MeshKit.rounded(Vector3(0.16, 1.7, 0.16), 0.1), trim, Vector3(1.05, 0.95, 1.9))
	MeshKit.add(self, MeshKit.rounded(Vector3(2.26, 0.16, 0.16), 0.1), trim, Vector3(0, 1.8, 1.9))

	# the mast, leaning the way it fell
	var mast := Node3D.new()
	mast.position = Vector3(2.2, 0.2, -1.4)
	mast.rotation_degrees = Vector3(0, 0, -13)
	add_child(mast)
	MeshKit.add(mast, MeshKit.cyl(0.07, 0.11, 5.4, 10), shell, Vector3(0, 2.7, 0))
	MeshKit.add(mast, MeshKit.torus(0.12, 0.34), trim, Vector3(0, 4.3, 0), Vector3(90, 0, 0))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(0.95, 0.45, 0.2)
	_lamp.light_energy = 1.2
	_lamp.omni_range = 9.0
	_lamp.shadow_enabled = false
	_lamp.position = Vector3(0, 5.5, 0)
	mast.add_child(_lamp)

	# the cache: a crate against the dome, seam glowing while it is sealed
	_crate = Node3D.new()
	_crate.position = Vector3(1.75, 0.55, 1.55)
	_crate.rotation.y = 0.5
	add_child(_crate)
	MeshKit.add(_crate, MeshKit.rounded(Vector3(1.0, 1.0, 0.72), 0.12), dark, Vector3.ZERO)
	_seam = MeshKit.add(_crate, MeshKit.rounded(Vector3(1.02, 0.06, 0.74), 0.5), MeshKit.glowing(glow, 2.2), Vector3(0, 0.18, 0))
	MeshKit.add(_crate, MeshKit.rounded(Vector3(0.2, 0.2, 0.06), 0.3), trim, Vector3(0, 0.0, 0.38))
	cache_position = global_position + _crate.position + Vector3(0, 0.5, 0)

	_marker = Label3D.new()
	_marker.text = "ABANDONED SITE"
	_marker.font_size = 56
	_marker.pixel_size = 0.006
	_marker.modulate = Color(1.0, 0.86, 0.45)
	_marker.outline_modulate = Color(0.03, 0.04, 0.05, 0.9)
	_marker.outline_size = 22
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.render_priority = 4
	_marker.position = Vector3(0, 3.9, 0)
	add_child(_marker)


func _process(delta: float) -> void:
	_t += delta
	if _lamp != null:
		_lamp.light_energy = 0.9 + 0.35 * sin(_t * 1.7)


## Opens the crate. Returns the reward once, and nothing after that.
func open_cache() -> Dictionary:
	if looted:
		return {}
	looted = true
	_close_crate()
	cache_opened.emit(reward.duplicate())
	return reward.duplicate()


func _close_crate() -> void:
	if _seam != null:
		_seam.visible = false
	if _crate != null:
		_crate.rotation_degrees = Vector3(0, 0, 0)


func reward_text() -> String:
	var parts: Array[String] = []
	for k in reward.keys():
		var n := int(reward[k])
		# ore names are masses, not counts: "21 Ferrite", but "2 Cells"
		parts.append("%d %s%s" % [n, String(k).capitalize(), "s" if (n > 1 and String(k) == "cell") else ""])
	return ", ".join(parts)
