class_name Interactor
extends Node
## Aiming, mining and the laser. Raycasts from the camera each frame.

const REACH := 5.0
const MINE_TIME := 1.15
const FIRE_COOLDOWN := 0.22

var player: Player
var world: World
var inventory: Inventory
var audio: AudioSynth
var target: WorldResource
var target_label := ""
var mine_progress := 0.0
var mining := false
var fire_cd := 0.0
var prompt_3d: Label3D
var _tick := 0.0
var blaster: ArcBlaster
var _mined_last: WorldResource


func setup(p_player: Player, p_world: World, p_inv: Inventory, p_audio: AudioSynth) -> void:
	player = p_player
	world = p_world
	inventory = p_inv
	audio = p_audio
	prompt_3d = Label3D.new()
	prompt_3d.text = "[E]  Gather"
	# small in the world: it sits on a rock a couple of metres away, so it has
	# to read as a label on the thing, not as a title across the sky
	prompt_3d.font_size = 72
	prompt_3d.pixel_size = 0.0011
	prompt_3d.modulate = Color(0.92, 0.98, 1.0)
	prompt_3d.outline_modulate = Color(0.02, 0.05, 0.08, 0.9)
	prompt_3d.outline_size = 12
	prompt_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt_3d.no_depth_test = true
	prompt_3d.render_priority = 10
	prompt_3d.visible = false
	prompt_3d.top_level = true
	add_child(prompt_3d)


func _process(delta: float) -> void:
	if player == null or world == null:
		return
	fire_cd = max(0.0, fire_cd - delta)

	if player.in_ship:
		target = null
		target_label = ""
		if prompt_3d:
			prompt_3d.visible = false
		return

	_scan_target()
	_update_prompt_3d()

	# a panel being open stops the drill too: E is not a mining key while the
	# satchel or the chart has the screen
	mine_step(delta, Touch.down(KEY_E) and not _locked())

	var holding_trigger := Touch.fire() and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Touch.active)
	if blaster != null and holding_trigger and not _locked():
		if blaster.try_fire():
			fire_cd = FIRE_COOLDOWN
	if Touch.down(KEY_R) and blaster != null and not _locked():
		blaster.start_reload()


func _locked() -> bool:
	return player.look_enabled == false


func mine_step(delta: float, holding: bool) -> void:
	mining = false
	# progress belongs to the rock he is working, not to him: looking at a
	# second deposit starts that one from nothing
	if target != _mined_last:
		if _mined_last != null and is_instance_valid(_mined_last):
			_mined_last.set_progress(0.0)
		_mined_last = target
		mine_progress = 0.0
	if target != null and holding:
		mining = true
		mine_progress += delta / MINE_TIME
		_tick += delta
		if target != null and is_instance_valid(target):
			target.set_progress(mine_progress)
		if _tick > 0.22:
			_tick = 0.0
			if audio:
				audio.play_at("mine_break", target.global_position if target != null else player.global_position, -12.0, randf_range(0.9, 1.15))
			# chips and dust off the face while he works it
			if target != null and is_instance_valid(target) and world != null:
				CombatFX.rock_hit(world, target.global_position + Vector3(0, 0.75, 0), Vector3.UP)
		if mine_progress >= 1.0:
			_collect()
	else:
		mine_progress = maxf(0.0, mine_progress - delta * 2.5)
		if target != null and is_instance_valid(target):
			target.set_progress(mine_progress)


func scan_target() -> void:
	_scan_target()


func _scan_target() -> void:
	var space := player.get_world_3d().direct_space_state
	var from := player.aim_origin()
	var to := from + player.aim_direction() * REACH
	var q := PhysicsRayQueryParameters3D.create(from, to, 2)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var found: WorldResource = null
	if not hit.is_empty() and hit.get("collider") is WorldResource:
		found = hit.get("collider")
	if found == null:
		# forgiving pick: the closest deposit in front of the astronaut, so
		# mining does not demand pixel perfect aim with a third person camera
		var near := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = REACH
		near.shape = sphere
		near.transform = Transform3D(Basis(), player.global_position + Vector3(0, 1.0, 0))
		near.collision_mask = 2
		near.exclude = [player.get_rid()]
		var hits := space.intersect_shape(near, 12)
		var best := 1e9
		var fwd := player.aim_direction()
		fwd.y = 0.0
		fwd = fwd.normalized()
		for h in hits:
			var c = h.get("collider")
			if c is WorldResource:
				var to_it: Vector3 = c.global_position - player.global_position
				to_it.y = 0.0
				# only what is actually in front of him counts: a wide cone let
				# the prompt claim a deposit that was behind his shoulder
				if to_it.length() < 0.01 or to_it.normalized().dot(fwd) < 0.62:
					continue
				if c.global_position.distance_to(player.global_position) > REACH * 0.98:
					continue
				var d: float = c.global_position.distance_to(player.global_position)
				if d < best:
					best = d
					found = c
	if found != target and target != null and is_instance_valid(target):
		target.set_highlight(false)
	if found != null:
		target = found
		target_label = found.label
		found.set_highlight(true)
	else:
		target = null
		target_label = ""


## The deposit's own name sits on the thing he is looking at: the three kinds
## look alike at distance, and the prompt used to say only "Gather".
func _update_prompt_3d() -> void:
	if prompt_3d == null:
		return
	if target == null or not is_instance_valid(target) or _locked():
		prompt_3d.visible = false
		return
	prompt_3d.text = prompt_for(target_label)
	prompt_3d.global_position = target.global_position + Vector3(0, 1.15, 0)
	prompt_3d.visible = true


func prompt_for(label: String) -> String:
	return "HOLD  E  -  %s" % label.to_upper()


func prompt_text() -> String:
	if player != null and player.in_ship:
		return ""
	if target != null:
		return "HOLD  E  -  MINE %s" % target_label.to_upper()
	return ""


func _collect() -> void:
	if target == null:
		return
	var kind := target.kind
	var amount := target.amount
	var id := target.resource_id
	world.mark_mined(id)
	target.set_highlight(false)
	if world != null:
		CombatFX.rock_hit(world, target.global_position + Vector3(0, 0.7, 0), Vector3.UP, Color(1.0, 0.86, 0.5))
	target.harvest()
	target = null
	target_label = ""
	mine_progress = 0.0
	inventory.add(kind, amount)
	if audio:
		audio.play("pickup_clink", -8.0, 1.0)
	if player:
		player.toast.emit("+%d %s" % [amount, inventory.label_for(kind)])
