class_name ArcBlaster
extends Node3D
## The Arc Blaster: automatic energy rifle. Handles magazine, reload, recoil,
## the first-person gun model, travelling bolts and impact effects.

signal ammo_changed(v: int, max_v: int)
signal hit_marker(lethal: bool)
signal reload_state(reloading: bool)
signal fired()

const MAG := 24
const RELOAD_TIME := 1.45
const COOLDOWN := 0.115
const BOLT_SPEED := 95.0
const BOLT_LIFE := 1.6
const DAMAGE := 24.0
const SPREAD := 0.012
const RECOIL_PITCH := 0.009
const MAX_RANGE := 120.0

var player: Player
var world: World
var audio: AudioSynth
var ammo := MAG
var mag := MAG
var damage := DAMAGE
var reloading := false
var reload_t := 0.0
var cooldown := 0.0
var shots := 0
var hits := 0
var kills := 0
var enabled := true
var _bolt_mesh: ArrayMesh
var _bolt_mat: StandardMaterial3D
var _gun: Node3D
var _gun_home := Vector3(0.42, 1.04, -0.12)
var _recoil := 0.0
var _recoil_vel := 0.0
var _flash: MeshInstance3D
var _flash_t := 0.0
var _bolts: Array = []
var _pitch_owed := 0.0
var _since_shot := 9.0
var _fov_punch := 0.0
var _wall_t := 0.0
var _sparks_script: GDScript


func setup(p_player: Player, p_world: World, p_audio: AudioSynth) -> void:
	player = p_player
	world = p_world
	audio = p_audio
	_bolt_mesh = CombatFX.bolt_mesh()
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.albedo_color = Color(0.72, 0.95, 1.0)
	_bolt_mat.emission_enabled = true
	_bolt_mat.emission = Color(0.55, 0.9, 1.0)
	_bolt_mat.emission_energy_multiplier = 8.0
	_build_gun()


func _build_gun() -> void:
	if _gun != null:
		return
	_gun = Node3D.new()
	_gun.name = "ArcBlasterModel"
	player.weapon_mount().add_child(_gun)
	_gun.scale = Vector3(1.25, 1.25, 1.25)
	_gun.position = _gun_home
	_gun.rotation = Vector3(deg_to_rad(-22.0), deg_to_rad(34.0), 0.0)
	var dark := MeshKit.material(Color(0.13, 0.15, 0.18), 0.42, 0.75)
	var mid := MeshKit.material(Color(0.24, 0.27, 0.31), 0.48, 0.65)
	var glow := MeshKit.glowing(Color(0.35, 0.82, 1.0), 3.2)
	var parts := [
		[BoxMesh.new(), dark, Vector3(0, 0, 0), Vector3(0.075, 0.11, 0.5)],
		[BoxMesh.new(), mid, Vector3(0, 0.052, -0.08), Vector3(0.05, 0.03, 0.36)],
		[CylinderMesh.new(), dark, Vector3(0, 0.018, -0.42), Vector3(0.03, 0.03, 0.42)],
		[CylinderMesh.new(), mid, Vector3(0, 0.018, -0.6), Vector3(0.042, 0.042, 0.09)],
		[BoxMesh.new(), dark, Vector3(0, -0.115, 0.1), Vector3(0.055, 0.15, 0.075)],
		[BoxMesh.new(), mid, Vector3(0, -0.02, 0.3), Vector3(0.06, 0.095, 0.2)],
		[BoxMesh.new(), dark, Vector3(0, -0.045, 0.44), Vector3(0.05, 0.11, 0.26)],
		[BoxMesh.new(), dark, Vector3(0, 0.0, -0.5), Vector3(0.038, 0.038, 0.12)],
		[BoxMesh.new(), dark, Vector3(0, 0.072, 0.02), Vector3(0.032, 0.022, 0.24)],
	]
	for i in 3:
		parts.append([CylinderMesh.new(), glow, Vector3(0, 0.018, -0.3 - i * 0.09), Vector3(0.046, 0.046, 0.025)])
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[0]
		mi.material_override = p[1]
		mi.position = p[2]
		mi.scale = p[3]
		if p[0] is CylinderMesh:
			mi.rotation_degrees.x = 90.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gun.add_child(mi)
	# glowing magazine cell
	var cell := MeshInstance3D.new()
	cell.mesh = BoxMesh.new()
	cell.material_override = glow
	cell.position = Vector3(0, -0.115, 0.1)
	cell.scale = Vector3(0.058, 0.05, 0.08)
	_gun.add_child(cell)
	# muzzle flash cone, shown for a couple of frames on each shot
	_flash = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.045
	cone.height = 0.16
	cone.radial_segments = 8
	_flash.mesh = cone
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.albedo_color = Color(0.6, 0.92, 1.0, 0.95)
	_flash.material_override = fm
	_flash.position = Vector3(0, 0.018, -0.66)
	_flash.rotation_degrees.x = -90.0
	_flash.visible = false
	_gun.add_child(_flash)
	# a soft cyan light on the gun so it reads in dark biomes
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.8, 1.0)
	l.light_energy = 0.55
	l.omni_range = 3.0
	l.position = Vector3(0, 0.06, -0.3)
	_gun.add_child(l)


func _process(delta: float) -> void:
	if player == null:
		return
	cooldown = max(0.0, cooldown - delta)
	if reloading:
		reload_t -= delta
		if reload_t <= 0.0:
			reloading = false
			ammo = mag
			ammo_changed.emit(ammo, mag)
			reload_state.emit(false)
	if _flash_t > 0.0:
		_flash_t -= delta
		if _flash_t <= 0.0 and _flash:
			_flash.visible = false
	# gun follows a damped spring, so a burst pushes it back and it settles
	# over about a third of a second instead of snapping to rest
	_recoil_vel += (-92.0 * _recoil - 15.0 * _recoil_vel) * delta
	_recoil = maxf(-0.25, _recoil + _recoil_vel * delta)
	if _gun:
		_gun.position = _gun_home + Vector3(0.0, 0.012, 0.06) * _recoil
		_gun.rotation = Vector3(deg_to_rad(-22.0) + deg_to_rad(2.6) * _recoil, deg_to_rad(34.0), deg_to_rad(0.8) * _recoil)
		# sway with walking
		_gun.position += Vector3(-0.05, 0.05, 0.2) * _wall_t
		_gun.position.x += sin(player._phase) * 0.006 * clampf(player.move_speed / 6.0, 0.0, 1.0)
		_gun.position.y += absf(cos(player._phase)) * 0.006 * clampf(player.move_speed / 6.0, 0.0, 1.0)
	# recoil climbs while he holds the trigger and settles back when he stops,
	# so a burst walks up the target and then comes home
	_since_shot += delta
	if _since_shot > 0.2 and _pitch_owed > 0.0:
		var back := minf(_pitch_owed, 1.4 * delta)
		_pitch_owed -= back
		player.pitch = clampf(player.pitch - back, -0.55, 1.15)
	_fov_punch = maxf(0.0, _fov_punch - delta * 9.0)
	player.fov_punch = _fov_punch
	# bring the rifle in when the muzzle is against a wall, so it does not
	# spear through the rock in front of him
	var want_wall := 0.0
	var space := player.get_world_3d().direct_space_state
	if space != null:
		var o := player.aim_origin()
		var q2 := PhysicsRayQueryParameters3D.create(o, o + player.aim_direction() * 1.5, 1 | 8)
		q2.exclude = [player.get_rid()]
		var h2 := space.intersect_ray(q2)
		if not h2.is_empty():
			want_wall = clampf(1.0 - o.distance_to(h2["position"]) / 1.5, 0.0, 1.0)
	_wall_t = lerpf(_wall_t, want_wall, clampf(delta * 9.0, 0.0, 1.0))
	_step_bolts(delta)
	_update_viewmodel()


func _update_viewmodel() -> void:
	if _gun:
		_gun.visible = not player.in_ship and enabled


func can_fire() -> bool:
	return enabled and not reloading and cooldown <= 0.0 and ammo > 0 and not player.in_ship


func try_fire() -> bool:
	if reloading or cooldown > 0.0 or player.in_ship:
		return false
	if ammo <= 0:
		start_reload()
		return false
	ammo -= 1
	shots += 1
	cooldown = COOLDOWN
	ammo_changed.emit(ammo, mag)
	# each shot adds to the spring rather than resetting it, so held fire climbs
	_recoil = minf(_recoil + 0.85, 2.2)
	_recoil_vel += 1.4
	_pitch_owed += RECOIL_PITCH
	_since_shot = 0.0
	_fov_punch = minf(_fov_punch + 0.85, 2.0)
	_fire_bolt()
	if ammo == 0:
		start_reload()
	return true


func start_reload() -> void:
	if reloading or ammo >= mag:
		return
	reloading = true
	reload_t = RELOAD_TIME
	reload_state.emit(true)
	if audio:
		audio.play("reload", -10.0, 1.0)
	if _gun:
		var tw := create_tween()
		tw.tween_property(_gun, "rotation_degrees:x", -34.0, 0.22)
		tw.tween_interval(0.9)
		tw.tween_property(_gun, "rotation_degrees:x", 0.0, 0.25)


func reload_progress() -> float:
	if not reloading:
		return 0.0
	return 1.0 - clampf(reload_t / RELOAD_TIME, 0.0, 1.0)


func _muzzle() -> Vector3:
	if _gun:
		return _gun.global_position + _gun.global_transform.basis * Vector3(0, 0.018, -0.75)
	return player.aim_origin()


func _fire_bolt() -> void:
	var from := _muzzle()
	var dir := player.aim_direction()
	dir = (dir + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * SPREAD).normalized()
	# find what the crosshair is on so the bolt visibly converges there
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(player.aim_origin(), player.aim_origin() + dir * MAX_RANGE, 1 | 4)
	q.collide_with_areas = true
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var aim: Vector3 = hit["position"] if not hit.is_empty() else player.aim_origin() + dir * MAX_RANGE
	# point blank: the muzzle is already past the target, so resolve the hit now
	# instead of spawning a bolt that starts inside the animal
	if from.distance_to(aim) < 1.0:
		if _flash:
			_flash.visible = true
			_flash.rotation_degrees.z = randf() * 360.0
			_flash.scale = Vector3.ONE * randf_range(0.85, 1.25)
			_flash_t = 0.03
		player.kick(0.34)
		if audio:
			audio.play("blaster", -8.0, randf_range(0.94, 1.08))
		if not hit.is_empty():
			_impact(hit.get("collider"), aim, hit.get("normal", -dir), dir)
		fired.emit()
		return
	var b := MeshInstance3D.new()
	b.mesh = _bolt_mesh
	b.material_override = _bolt_mat
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.top_level = true
	add_child(b)
	var d: Vector3 = (aim - from).normalized()
	if d.length() > 0.1:
		var up := Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT
		b.look_at_from_position(from, from + d, up)
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 0.82, 1.0)
	l.light_energy = 2.2
	l.omni_range = 5.5
	b.add_child(l)
	_bolts.append({"node": b, "dir": d, "life": BOLT_LIFE, "prev": from})
	if _flash:
		_flash.visible = true
		_flash.rotation_degrees.z = randf() * 360.0
		_flash.scale = Vector3.ONE * randf_range(0.85, 1.25)
		_flash_t = 0.03
	player.pitch = clamp(player.pitch + RECOIL_PITCH * randf_range(0.8, 1.2), -0.55, 1.15)
	player.kick(0.3)
	if audio:
		audio.play("blaster", -8.0, randf_range(0.94, 1.08))
	fired.emit()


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
		var dir: Vector3 = b["dir"]
		var next := prev + dir * BOLT_SPEED * delta
		var space := player.get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(prev, next, 1 | 4)
		q.collide_with_areas = true
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var pos: Vector3 = hit["position"]
			var col = hit.get("collider")
			var normal: Vector3 = hit.get("normal", -dir)
			_impact(col, pos, normal, dir)
			node.queue_free()
			_bolts.remove_at(i)
			i -= 1
			continue
		node.global_position = next
		b["prev"] = next
		i -= 1


func _impact(col, pos: Vector3, normal: Vector3, dir: Vector3) -> void:
	var root := get_parent()
	if col is Creature:
		var c: Creature = col
		var lethal := c.hp <= damage
		c.take_damage(damage, pos, dir)
		CombatFX.creature_hit(root, pos, pos - dir * 2.0, lethal)
		# a bright pop at the point of impact so a hit reads across the field
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.82, 0.62) if not lethal else Color(1.0, 0.55, 0.4)
		flash.light_energy = 7.0 if not lethal else 12.0
		flash.omni_range = 4.5
		root.add_child(flash)
		flash.global_position = pos
		var tw := flash.create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 0.16)
		tw.tween_callback(flash.queue_free)
		player.kick(0.18)
		hits += 1
		if lethal:
			kills += 1
		hit_marker.emit(lethal)
		if audio:
			audio.play_at("hit", pos, -9.0, randf_range(1.15, 1.35))
	else:
		var tint := Color(1.0, 0.72, 0.35)
		if world != null and world.planet != null:
			tint = Color(1.0, 0.72, 0.35).lerp(world.planet.rock, 0.35)
		CombatFX.rock_hit(root, pos, normal, tint)
		if audio:
			audio.play_at("impact", pos, -13.0, randf_range(0.9, 1.2))


func clear_bolts() -> void:
	for b in _bolts:
		if is_instance_valid(b["node"]):
			b["node"].queue_free()
	_bolts.clear()


func refill() -> void:
	ammo = mag
	reloading = false
	ammo_changed.emit(ammo, mag)
	reload_state.emit(false)
