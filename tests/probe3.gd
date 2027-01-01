extends Node

func _ready() -> void:
	await get_tree().process_frame
	var main = load("res://main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 40:
		await get_tree().process_frame
	main.enter_space(1)
	await get_tree().process_frame
	main.space.debug_spawn(2, 190.0)
	for k in 6:
		await get_tree().create_timer(0.5).timeout
		for p in main.space.pirates:
			print("pirate ", p.name, " dist=", int(p.global_position.distance_to(main.space.ship.global_position)), " wreck=", p.wrecked, " bolts=", p.bolts())
		print("t=", k * 0.5, " shield=", main.space.shield, " hull=", main.space.hull)
	get_tree().quit()
