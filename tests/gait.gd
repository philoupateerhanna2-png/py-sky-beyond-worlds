extends Node
## Developer tool: side-on frames of one walking and one running animal.
## Run with --fixed-fps 24; writes PNGs to PYSKY_GAIT_DIR.

var main: Node
var cam: Camera3D
var beast: Creature
var n := 0
var shot := 0
var run_speed := false


func _ready() -> void:
	main = load("res://main.tscn").instantiate()
	add_child(main)


func _process(_delta: float) -> void:
	n += 1
	if n == 2:
		main.hud.visible = false
		main.player.process_mode = Node.PROCESS_MODE_DISABLED
		main.player.visible = false
		main.creatures.process_mode = Node.PROCESS_MODE_DISABLED
		for c in main.creatures.creatures:
			c.queue_free()
		main.creatures.creatures.clear()
		main.player.global_position = Vector3(0, 80, 60)
		beast = Creature.new()
		add_child(beast)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		beast.setup(main.world, main.player, "grazer", rng, Vector3(-2, main.world.height_at(-2, -8), -8))
		beast.process_mode = Node.PROCESS_MODE_DISABLED
		cam = Camera3D.new()
		cam.fov = 34.0
		add_child(cam)
		cam.current = true
	if beast == null or n < 6:
		return
	# drive it in a straight line at a fixed pace
	var dt := 1.0 / 24.0
	var v := 4.0 if n >= 46 else 1.4
	beast.state = Creature.State.WANDER
	beast._t += dt
	beast._speed_cur = v
	beast.global_position.x += v * dt
	beast.global_position.y = main.world.height_at(beast.global_position.x, beast.global_position.z)
	beast._body.rotation.y = PI * 0.5
	beast._gait(dt)
	var at := beast.global_position + Vector3(0, 0.9 * beast.size, 0)
	cam.look_at_from_position(at + Vector3(0, 0.5, 6.2), at, Vector3.UP)
	if (n >= 20 and n < 44 and n % 3 == 0) or (n >= 56 and n < 68 and n % 2 == 0):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/g%02d.png" % [OS.get_environment("PYSKY_GAIT_DIR"), shot])
		shot += 1
	if n >= 69:
		get_tree().quit()
