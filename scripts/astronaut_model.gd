class_name AstronautModel
extends RefCounted
## Builds the astronaut's exploration suit from lofted, tapered segments.
## The forward axis is -Z. Pivots: shoulders at y 1.41, hips at y 0.84.


static func build(torso: Node3D, arms: Array[Node3D], legs: Array[Node3D]) -> void:
	var shell := MeshKit.textured("shell", 2.6)
	shell.resource_name = "shell"
	var plate := MeshKit.textured("plate", 2.6)
	plate.resource_name = "plate"
	var cloth := MeshKit.textured("cloth", 5.0)
	cloth.resource_name = "cloth"
	var trim := MeshKit.textured("trim", 3.0)
	trim.resource_name = "trim"
	var visor := MeshKit.material(Color(0.022, 0.03, 0.04), 0.04, 1.0)
	visor.resource_name = "visor"
	visor.rim_enabled = true
	visor.rim = 0.85
	visor.clearcoat_enabled = true
	visor.clearcoat = 1.0
	visor.clearcoat_roughness = 0.04
	visor.emission_enabled = true
	visor.emission = Color(0.05, 0.10, 0.16)
	visor.emission_energy_multiplier = 0.18
	var cyan := MeshKit.glowing(Color(0.16, 0.75, 1.0), 2.2)
	var A := torso

	var trunk_node := Node3D.new()
	trunk_node.scale = Vector3(1.14, 1.0, 1.14)
	A.add_child(trunk_node)
	# tapered trunk: pelvis, narrow waist, broad chest
	MeshKit.add(trunk_node, MeshKit.tube([[0.76, 0.13, 0.10, 0], [0.84, 0.19, 0.14, 0], [0.93, 0.17, 0.125, 0], [1.02, 0.14, 0.11, 0], [1.14, 0.17, 0.125, -0.005], [1.30, 0.23, 0.155, -0.01], [1.42, 0.235, 0.14, 0], [1.50, 0.13, 0.10, 0], [1.55, 0.085, 0.085, 0]]), cloth, Vector3.ZERO)
	# hard chest and back shell
	MeshKit.add(trunk_node, MeshKit.tube([[1.17, 0.13, 0.08, -0.07], [1.26, 0.205, 0.11, -0.065], [1.37, 0.225, 0.115, -0.055], [1.46, 0.15, 0.08, -0.04]], 24, 0.6), shell, Vector3.ZERO)
	MeshKit.add(trunk_node, MeshKit.tube([[1.00, 0.10, 0.045, -0.095], [1.07, 0.12, 0.05, -0.095], [1.15, 0.09, 0.04, -0.10]], 18, 0.5), plate, Vector3.ZERO)
	# chest rig: control box, straps, status lights
	MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.17, 0.11, 0.07), 0.3), plate, Vector3(0, 1.28, -0.185))
	MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.09, 0.018, 0.02), 0.4), cyan, Vector3(0, 1.30, -0.223))
	MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.03, 0.022, 0.02), 0.6), trim, Vector3(0.045, 1.255, -0.223))
	for side in [-1.0, 1.0]:
		MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.045, 0.40, 0.035), 0.3), cloth, Vector3(0.125 * side, 1.31, -0.162), Vector3(5, 0, 9 * side))
		MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.09, 0.11, 0.07), 0.35), plate, Vector3(0.175 * side, 0.89, -0.09), Vector3(0, -30 * side, 0))
	MeshKit.add(trunk_node, MeshKit.torus(0.135, 0.175), plate, Vector3(0, 0.955, 0), Vector3.ZERO, Vector3(1.05, 1.1, 0.8))
	MeshKit.add(trunk_node, MeshKit.rounded(Vector3(0.07, 0.055, 0.03), 0.3), trim, Vector3(0, 0.955, -0.14))

	# backpack: frame, two domed tanks, hoses and a small reactor ring
	MeshKit.add(A, MeshKit.rounded(Vector3(0.30, 0.46, 0.13), 0.3), plate, Vector3(0, 1.26, 0.19))
	MeshKit.add(A, MeshKit.rounded(Vector3(0.14, 0.34, 0.08), 0.35), shell, Vector3(0, 1.24, 0.27))
	MeshKit.add(A, MeshKit.torus(0.035, 0.058), cyan, Vector3(0, 1.32, 0.315), Vector3(90, 0, 0), Vector3(1, 0.5, 1))
	for side in [-1.0, 1.0]:
		var x: float = 0.135 * side
		MeshKit.add(A, MeshKit.tube([[0.99, 0.045, 0.045, 0], [1.03, 0.078, 0.078, 0], [1.43, 0.078, 0.078, 0], [1.49, 0.05, 0.05, 0]], 18, 1.0), shell, Vector3(x, 0, 0.29))
		for y in [1.09, 1.36]:
			MeshKit.add(A, MeshKit.torus(0.072, 0.088), trim if y > 1.2 else plate, Vector3(x, y, 0.29))
		MeshKit.add(A, MeshKit.cyl(0.028, 0.028, 0.06, 10), plate, Vector3(x, 1.52, 0.29))
		MeshKit.add(A, MeshKit.torus(0.07, 0.092), cloth, Vector3(x, 1.50, 0.17), Vector3(0, 0, 90), Vector3(1, 0.8, 1.5))
		MeshKit.add(A, MeshKit.cyl(0.042, 0.03, 0.09, 12), plate, Vector3(x, 0.955, 0.29))
	MeshKit.add(A, MeshKit.cyl(0.005, 0.008, 0.3, 6), cloth, Vector3(0.21, 1.66, 0.22), Vector3(0, 0, -9))

	# helmet: collar ring, round shell, curved visor bubble
	MeshKit.add(A, MeshKit.torus(0.095, 0.15), plate, Vector3(0, 1.535, 0), Vector3.ZERO, Vector3(1.05, 0.9, 1))
	# the shell, then a crown over it and a brow over the visor: the head is the
	# silhouette at play distance, so it cannot be a plain ball
	MeshKit.add(A, MeshKit.rounded(Vector3(0.315, 0.32, 0.325), 1.0, 32, 24), shell, Vector3(0, 1.705, 0.012))
	MeshKit.add(A, MeshKit.rounded(Vector3(0.30, 0.105, 0.305), 0.95, 32, 20), shell, Vector3(0, 1.818, 0.012))
	MeshKit.add(A, MeshKit.rounded(Vector3(0.295, 0.062, 0.10), 0.55, 26, 14), shell, Vector3(0, 1.788, -0.138))
	# a smaller, darker visor under that brow
	MeshKit.add(A, MeshKit.rounded(Vector3(0.235, 0.175, 0.19), 0.9, 30, 20), visor, Vector3(0, 1.697, -0.112))
	MeshKit.add(A, MeshKit.torus(0.118, 0.132), plate, Vector3(0, 1.697, -0.126), Vector3(90, 0, 0), Vector3(1.06, 1.0, 0.78))
	MeshKit.add(A, MeshKit.rounded(Vector3(0.255, 0.085, 0.175), 0.6, 22, 12), plate, Vector3(0, 1.598, -0.082))
	MeshKit.add(A, MeshKit.rounded(Vector3(0.055, 0.03, 0.2), 0.4), trim, Vector3(0, 1.895, 0.045))
	for side in [-1.0, 1.0]:
		MeshKit.add(A, MeshKit.cyl(0.058, 0.064, 0.05, 20), plate, Vector3(0.163 * side, 1.70, 0.02), Vector3(0, 0, 90))
		MeshKit.add(A, MeshKit.cyl(0.022, 0.022, 0.012, 12), cyan, Vector3(0.192 * side, 1.70, 0.02), Vector3(0, 0, 90))

	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0.305 * side, 1.41, 0)
		A.add_child(arm)
		arm.scale = Vector3(1.18, 1.0, 1.18)
		MeshKit.add(arm, MeshKit.rounded(Vector3(0.17, 0.15, 0.19), 0.85), shell, Vector3(0.012 * side, 0.01, 0), Vector3(0, 0, -16 * side))
		MeshKit.add(arm, MeshKit.torus(0.066, 0.082), trim, Vector3(0.026 * side, -0.05, 0), Vector3(0, 0, -16 * side), Vector3(1, 0.7, 1.1))
		MeshKit.add(arm, MeshKit.tube([[-0.31, 0.050, 0.052, 0], [-0.20, 0.062, 0.064, 0], [-0.08, 0.068, 0.070, 0], [0.0, 0.055, 0.055, 0]]), cloth, Vector3(0.022 * side, 0, 0))
		var fore := Node3D.new()
		fore.name = "Forearm"
		fore.position = Vector3(0.03 * side, -0.30, 0)
		fore.rotation_degrees = Vector3(14, 0, 3 * side)
		arm.add_child(fore)
		MeshKit.add(fore, MeshKit.rounded(Vector3(0.115, 0.10, 0.12), 0.9), plate, Vector3.ZERO)
		MeshKit.add(fore, MeshKit.tube([[-0.25, 0.043, 0.045, 0], [-0.21, 0.066, 0.068, 0], [-0.10, 0.062, 0.066, 0], [-0.03, 0.048, 0.050, 0]]), shell, Vector3.ZERO)
		MeshKit.add(fore, MeshKit.rounded(Vector3(0.02, 0.09, 0.035), 0.4), cyan, Vector3(0.06 * side, -0.13, 0))
		MeshKit.add(fore, MeshKit.torus(0.038, 0.058), plate, Vector3(0, -0.255, 0))
		# forearm guard and cuff: the arm needs a break in it at game distance
		MeshKit.add(fore, MeshKit.rounded(Vector3(0.105, 0.20, 0.055), 0.45), plate, Vector3(0, -0.135, -0.062))
		MeshKit.add(fore, MeshKit.torus(0.052, 0.068), plate, Vector3(0, -0.075, 0))
		MeshKit.add(fore, MeshKit.rounded(Vector3(0.062, 0.10, 0.092), 0.6), cloth, Vector3(0, -0.315, 0))
		for f in 3:
			MeshKit.add(fore, MeshKit.tube([[-0.06, 0.012, 0.012, 0], [0.0, 0.015, 0.015, 0]], 8), cloth, Vector3(0, -0.36, -0.028 + f * 0.028))
		MeshKit.add(fore, MeshKit.tube([[-0.055, 0.012, 0.012, 0], [0.0, 0.017, 0.017, 0]], 8), cloth, Vector3(-0.025 * side, -0.305, -0.055), Vector3(-30, 0, 0))
		arms.append(arm)

		var leg := Node3D.new()
		leg.position = Vector3(0.115 * side, 0.84, 0)
		A.add_child(leg)
		leg.scale = Vector3(1.2, 1.0, 1.15)
		MeshKit.add(leg, MeshKit.tube([[-0.39, 0.062, 0.066, 0], [-0.25, 0.080, 0.086, 0], [-0.08, 0.098, 0.103, 0], [0.02, 0.085, 0.09, 0]]), cloth, Vector3(0.008 * side, 0, 0))
		MeshKit.add(leg, MeshKit.tube([[-0.31, 0.04, 0.02, -0.07], [-0.20, 0.066, 0.035, -0.072], [-0.07, 0.056, 0.03, -0.078]], 16, 0.7), shell, Vector3(0.02 * side, 0, 0))
		MeshKit.add(leg, MeshKit.rounded(Vector3(0.10, 0.11, 0.075), 0.7), plate, Vector3(0.008 * side, -0.40, -0.052))
		MeshKit.add(leg, MeshKit.tube([[-0.73, 0.058, 0.062, 0], [-0.64, 0.066, 0.072, 0.004], [-0.52, 0.076, 0.082, 0.008], [-0.40, 0.058, 0.062, 0]]), shell, Vector3(0.008 * side, 0, 0))
		MeshKit.add(leg, MeshKit.torus(0.058, 0.078), trim, Vector3(0.008 * side, -0.685, 0))
		MeshKit.add(leg, MeshKit.tube([[-0.80, 0.075, 0.13, -0.035], [-0.755, 0.078, 0.115, -0.022], [-0.70, 0.068, 0.078, 0]], 20, 0.65), plate, Vector3(0.008 * side, 0, 0))
		MeshKit.add(leg, MeshKit.tube([[-0.835, 0.082, 0.14, -0.035], [-0.80, 0.082, 0.14, -0.035]], 20, 0.6), cloth, Vector3(0.008 * side, 0, 0))
		legs.append(leg)
