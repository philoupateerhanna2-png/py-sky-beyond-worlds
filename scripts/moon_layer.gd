class_name MoonLayer
extends Control
## The moons, drawn over the sky rather than in it. A sphere a kilometre out is
## eaten by the atmosphere fog, and the sky shader is baked once at world build so
## a moon put in it never moves or updates. A projected disc cannot be fogged out
## and costs nothing: one polygon per moon.

var player: Player
var world: World
var _dirs: Array[Vector3] = []


func setup(p: Player, w: World) -> void:
	player = p
	world = w
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# the HUD is laid out in 1280x720 space and scaled to the window; a Control
	# added without a size draws nothing, which is what hid the first attempt.
	# anchors stay at their defaults so this explicit size is the one that holds.
	position = Vector2.ZERO
	size = Vector2(1280.0, 720.0)


func _process(_delta: float) -> void:
	if player == null or world == null or player.camera == null:
		return
	if _dirs.size() != world.moon_dirs.size():
		_dirs = world.moon_dirs.duplicate()
	queue_redraw()


func _draw() -> void:
	if player == null or player.camera == null or world == null:
		return
	var cam := player.camera
	var fwd := -cam.global_transform.basis.z
	var night := world.day_phase() == "Night"
	# direction toward the sun: a directional light shines along -z, so the sun
	# itself sits on the light's +z side
	var sun_dir := Vector3.UP
	if world.sun != null:
		sun_dir = world.sun.global_transform.basis.z.normalized()
	for i in _dirs.size():
		var d: Vector3 = _dirs[i]
		if fwd.dot(d) <= 0.05:
			continue
		var at: Vector2 = cam.unproject_position(cam.global_position + d * 1000.0)
		var scale_y: float = size.y if size.y > 1.0 else 720.0
		# about 1.6 degrees across: a big moon, but not a sticker on the sky
		var r: float = (18.0 if i == 0 else 12.0) * (scale_y / 720.0)
		# how much of the disc the sun lights, from the angle between the sun and
		# the moon as seen from here: opposite the sun reads full, beside it new
		var elong: float = clampf(d.angle_to(sun_dir), 0.0, PI)
		var lit: float = clampf((1.0 - cos(elong)) * 0.5, 0.0, 1.0)
		var a: float = 0.94 if night else 0.32
		# the unlit disc, then the lit region on top: its edge is the terminator,
		# an ellipse whose width follows the phase, so a full moon is round and a
		# half moon is a clean half rather than a sticker with a dark circle on it
		draw_circle(at, r, Color(0.06, 0.07, 0.10, a))
		if lit <= 0.02:
			continue
		var sun_at: Vector2 = cam.unproject_position(cam.global_position + sun_dir * 1000.0)
		var u: Vector2 = sun_at - at
		if u.length() < 0.001:
			u = Vector2(1.0, 0.0)
		u = u.normalized()
		var v: Vector2 = Vector2(-u.y, u.x)
		var k: float = 1.0 - 2.0 * lit
		var pts := PackedVector2Array()
		var steps := 14
		for s in steps + 1:
			var th: float = -PI * 0.5 + PI * float(s) / float(steps)
			pts.append(at + u * (cos(th) * r) + v * (sin(th) * r))
		for s in steps + 1:
			var th: float = PI * 0.5 - PI * float(s) / float(steps)
			pts.append(at + u * (k * cos(th) * r) + v * (sin(th) * r))
		draw_colored_polygon(pts, Color(0.87, 0.89, 0.94, a))
