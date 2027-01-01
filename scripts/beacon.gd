class_name Beacon
extends Node3D
## Deployed signal pylon: tripod footing, mast with a dish and a pulsing lamp,
## plus a light shaft and a floating marker so it can be found from a distance.

signal reached

const REACH := 6.0

var world: World
var _t := 0.0
var _lamp_mat: StandardMaterial3D
var _light: OmniLight3D
var _shaft: MeshInstance3D
var _marker: Label3D
var _player: Player
var _done := false


func setup(p_world: World, pos: Vector3, player: Player = null) -> void:
	world = p_world
	_player = player
	position = pos
	rotation.y = randf() * TAU
	_build()
	add_to_group("beacon")


func _build() -> void:
	var shell := MeshKit.material(Color(0.62, 0.64, 0.66), 0.45, 0.55)
	var plate := MeshKit.material(Color(0.2, 0.23, 0.28), 0.5, 0.5)
	var trim := MeshKit.material(Color(0.68, 0.22, 0.04), 0.45, 0.3)
	var glow_col := Color(0.35, 0.9, 1.0)
	_lamp_mat = MeshKit.glowing(glow_col, 2.4)

	# tripod footing
	for i in 3:
		var a := TAU * float(i) / 3.0
		var foot := Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
		var top := Vector3(cos(a) * 0.16, 0.92, sin(a) * 0.16)
		var mid := foot.lerp(top, 0.5)
		var leg := MeshKit.add(self, MeshKit.cyl(0.035, 0.045, foot.distance_to(top), 8), plate, mid)
		leg.look_at_from_position(mid, top, Vector3.UP)
		leg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		MeshKit.add(self, MeshKit.rounded(Vector3(0.16, 0.05, 0.16), 0.3), plate, foot + Vector3(0, 0.02, 0))
		# guy line from the mast collar to each foot
		var stay := MeshKit.add(self, MeshKit.cyl(0.012, 0.012, 1.0, 6), plate, foot.lerp(top, 0.5) + Vector3(0, 0.55, 0))
		stay.look_at_from_position(foot + Vector3(0, 0.05, 0), top + Vector3(0, 0.62, 0), Vector3.UP)
		stay.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		stay.scale = Vector3(1, foot.distance_to(top + Vector3(0, 0.62, 0)), 1)

	# base drum and mast
	MeshKit.add(self, MeshKit.cyl(0.19, 0.22, 0.24, 16), shell, Vector3(0, 0.95, 0))
	MeshKit.add(self, MeshKit.torus(0.2, 0.26), trim, Vector3(0, 1.08, 0))
	MeshKit.add(self, MeshKit.cyl(0.055, 0.07, 2.05, 12), shell, Vector3(0, 2.02, 0))
	for y in [1.35, 1.95]:
		MeshKit.add(self, MeshKit.torus(0.07, 0.095), plate, Vector3(0, y, 0))
	# instrument box and small panel lights
	MeshKit.add(self, MeshKit.rounded(Vector3(0.22, 0.16, 0.13), 0.3), plate, Vector3(0.17, 1.42, 0.02), Vector3(0, 0, -12))
	for k in 3:
		MeshKit.add(self, MeshKit.rounded(Vector3(0.026, 0.026, 0.012), 0.5), _lamp_mat, Vector3(0.13 + k * 0.045, 1.46, -0.05), Vector3(0, 0, -12))

	# dish head: a shallow cone inside a rim, tipped toward the sky
	var head := Node3D.new()
	head.position = Vector3(0, 3.02, 0)
	head.rotation_degrees = Vector3(-34, 0, 0)
	add_child(head)
	var dish := MeshKit.add(head, MeshKit.cyl(0.46, 0.09, 0.26, 22), shell, Vector3.ZERO)
	dish.scale = Vector3(1, 1, 1)
	MeshKit.add(head, MeshKit.torus(0.44, 0.48), plate, Vector3(0, 0.12, 0), Vector3(90, 0, 0))
	MeshKit.add(head, MeshKit.cyl(0.02, 0.02, 0.34, 6), plate, Vector3(0, 0.24, 0))
	MeshKit.add(head, MeshKit.rounded(Vector3(0.07, 0.07, 0.07), 0.8), _lamp_mat, Vector3(0, 0.4, 0))

	# beacon lamp at the mast head
	_lamp_mat = MeshKit.glowing(glow_col, 2.4)
	MeshKit.add(self, MeshKit.rounded(Vector3(0.13, 0.13, 0.13), 1.0), _lamp_mat, Vector3(0, 2.86, 0))
	_light = OmniLight3D.new()
	_light.light_color = glow_col
	_light.light_energy = 2.2
	_light.omni_range = 12.0
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.9, 0)
	add_child(_light)

	# light shaft so the pylon is visible over a ridge
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shaft_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.16)
	shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shaft_mat.no_depth_test = false
	_shaft = MeshInstance3D.new()
	_shaft.mesh = MeshKit.cyl(0.05, 0.11, 26.0, 10)
	_shaft.material_override = shaft_mat
	_shaft.position = Vector3(0, 15.6, 0)
	_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shaft)

	_marker = Label3D.new()
	_marker.text = "SIGNAL BEACON"
	_marker.font_size = 64
	_marker.pixel_size = 0.0055
	_marker.modulate = Color(0.55, 0.95, 1.0)
	_marker.outline_modulate = Color(0.02, 0.06, 0.09, 0.9)
	_marker.outline_size = 16
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.render_priority = 5
	_marker.position = Vector3(0, 3.9, 0)
	add_child(_marker)


func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 2.6)
	# on a world with a weak sun the pylon is the light: it throws a pool on the
	# ground it stands on. Under a strong sun it stays a marker, not a lamp.
	var dark := 1.0
	if world != null and world.sun != null:
		dark = clampf(1.0 - world.sun.light_energy / 1.4, 0.0, 1.0)
	if _light:
		_light.light_energy = (1.1 + 2.8 * dark) * (0.55 + 0.75 * pulse)
		_light.omni_range = 12.0 + 9.0 * dark
	if _shaft:
		var m: StandardMaterial3D = _shaft.material_override
		if m:
			m.albedo_color.a = 0.1 + 0.09 * pulse
	if _marker:
		_marker.modulate.a = 0.65 + 0.35 * pulse
	if _done or _player == null or world == null:
		return
	var d := _player.global_position.distance_to(global_position)
	if d < REACH:
		_done = true
		reached.emit()
