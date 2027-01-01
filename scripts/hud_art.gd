class_name HudArt
extends Control
## Vector icons and frame dressing for the interface, drawn in code.

var kind := "heart"
var tint := Color(0.38, 0.86, 1.0)


static func make(p_kind: String, p_tint: Color, p_size: Vector2) -> HudArt:
	var a := HudArt.new()
	a.kind = p_kind
	a.tint = p_tint
	a.size = p_size
	a.custom_minimum_size = p_size
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


func set_tint(c: Color) -> void:
	tint = c
	queue_redraw()


func _p(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, points.size(), 2):
		out.append(Vector2(points[i], points[i + 1]) * size)
	return out


func _fill(points: Array, c: Color) -> void:
	draw_colored_polygon(_p(points), c)


func _dot(x: float, y: float, r: float, c: Color) -> void:
	draw_circle(Vector2(x, y) * size, r * size.x, c)


func _draw() -> void:
	var c := tint
	var dark := Color(0.04, 0.07, 0.1)
	match kind:
		"brackets":
			var k := 11.0
			for corner in [Vector2(0, 0), Vector2(size.x, 0), Vector2(0, size.y), size]:
				var sx := 1.0 if corner.x == 0.0 else -1.0
				var sy := 1.0 if corner.y == 0.0 else -1.0
				draw_line(corner, corner + Vector2(k * sx, 0), c, 2.0)
				draw_line(corner, corner + Vector2(0, k * sy), c, 2.0)
		"heart":
			_dot(0.32, 0.36, 0.22, c)
			_dot(0.68, 0.36, 0.22, c)
			_fill([0.11, 0.43, 0.89, 0.43, 0.5, 0.92], c)
		"shield":
			_fill([0.5, 0.04, 0.9, 0.18, 0.84, 0.64, 0.5, 0.96, 0.16, 0.64, 0.1, 0.18], c)
			_fill([0.5, 0.2, 0.74, 0.29, 0.7, 0.6, 0.5, 0.78], dark)
		"oxygen":
			draw_arc(size * 0.5, size.x * 0.4, 0, TAU, 24, c, 2.0, true)
			_dot(0.4, 0.5, 0.15, c)
			_dot(0.68, 0.64, 0.09, c)
		"fuel":
			_fill([0.58, 0.02, 0.2, 0.56, 0.44, 0.56, 0.36, 0.98, 0.8, 0.4, 0.54, 0.4], c)
		"rifle":
			_fill([0.04, 0.42, 0.62, 0.34, 0.96, 0.36, 0.96, 0.46, 0.66, 0.5, 0.62, 0.58, 0.44, 0.58, 0.38, 0.76, 0.28, 0.74, 0.32, 0.56, 0.2, 0.56, 0.04, 0.68], c)
			_fill([0.3, 0.27, 0.56, 0.25, 0.56, 0.32, 0.3, 0.34], c)
		"drill":
			_fill([0.12, 0.34, 0.6, 0.34, 0.6, 0.56, 0.4, 0.56, 0.36, 0.82, 0.22, 0.82, 0.26, 0.56, 0.12, 0.56], c)
			_fill([0.62, 0.3, 0.9, 0.45, 0.62, 0.6], c.lightened(0.3))
		"ferrite":
			_fill([0.18, 0.62, 0.3, 0.3, 0.58, 0.18, 0.84, 0.4, 0.78, 0.76, 0.44, 0.86], c)
			_fill([0.3, 0.3, 0.58, 0.18, 0.52, 0.48], c.lightened(0.3))
		"carbon":
			_fill([0.5, 0.92, 0.16, 0.56, 0.24, 0.22, 0.46, 0.48], c)
			_fill([0.5, 0.92, 0.84, 0.46, 0.76, 0.1, 0.52, 0.42], c.lightened(0.2))
		"sodium":
			_fill([0.5, 0.06, 0.66, 0.34, 0.6, 0.86, 0.4, 0.86, 0.34, 0.34], c.lightened(0.2))
			_fill([0.24, 0.36, 0.36, 0.54, 0.34, 0.86, 0.16, 0.86, 0.12, 0.56], c)
			_fill([0.78, 0.42, 0.9, 0.62, 0.84, 0.86, 0.66, 0.86, 0.66, 0.6], c)
		"plating":
			for i in 3:
				var y := 0.24 + i * 0.2
				_fill([0.14, y + 0.12, 0.34, y, 0.86, y, 0.66, y + 0.12], c.darkened(0.1 * i))
		"cell":
			_fill([0.28, 0.16, 0.72, 0.16, 0.72, 0.9, 0.28, 0.9], c.darkened(0.35))
			_fill([0.42, 0.08, 0.58, 0.08, 0.58, 0.16, 0.42, 0.16], c)
			_fill([0.34, 0.36, 0.66, 0.36, 0.66, 0.7, 0.34, 0.7], c)
		"medkit":
			_fill([0.14, 0.28, 0.86, 0.28, 0.86, 0.82, 0.14, 0.82], c)
			_fill([0.44, 0.38, 0.56, 0.38, 0.56, 0.72, 0.44, 0.72], Color.WHITE)
			_fill([0.32, 0.49, 0.68, 0.49, 0.68, 0.61, 0.32, 0.61], Color.WHITE)
		"diamond":
			_fill([0.5, 0.0, 1.0, 0.5, 0.5, 1.0, 0.0, 0.5], c)
			_fill([0.5, 0.24, 0.76, 0.5, 0.5, 0.76, 0.24, 0.5], dark)
			_fill([0.5, 0.38, 0.62, 0.5, 0.5, 0.62, 0.38, 0.5], c)
		"temp":
			draw_line(Vector2(0.5, 0.1) * size, Vector2(0.5, 0.7) * size, c, 2.5)
			_dot(0.5, 0.74, 0.2, c)
		"cloud":
			_dot(0.34, 0.6, 0.2, c)
			_dot(0.56, 0.46, 0.25, c)
			_dot(0.72, 0.62, 0.17, c)
			_fill([0.34, 0.6, 0.72, 0.6, 0.72, 0.79, 0.34, 0.8], c)
		"warning":
			_fill([0.5, 0.08, 0.96, 0.9, 0.04, 0.9], c)
			_fill([0.45, 0.36, 0.55, 0.36, 0.53, 0.66, 0.47, 0.66], dark)
			_dot(0.5, 0.77, 0.06, dark)
		"portrait":
			_fill([0.06, 1.0, 0.14, 0.76, 0.34, 0.66, 0.66, 0.66, 0.86, 0.76, 0.94, 1.0], Color(0.62, 0.66, 0.72))
			_fill([0.36, 0.66, 0.64, 0.66, 0.6, 0.76, 0.4, 0.76], dark)
			_dot(0.5, 0.42, 0.31, Color(0.78, 0.81, 0.86))
			_fill([0.29, 0.3, 0.42, 0.22, 0.6, 0.22, 0.72, 0.32, 0.71, 0.52, 0.6, 0.6, 0.42, 0.6, 0.3, 0.52], Color(0.07, 0.09, 0.13))
			draw_polyline(_p([0.33, 0.34, 0.44, 0.27, 0.58, 0.27]), Color(0.45, 0.85, 1.0, 0.9), 2.0, true)
			_dot(0.18, 0.43, 0.07, Color(0.3, 0.8, 1.0))
			_dot(0.82, 0.43, 0.07, Color(0.3, 0.8, 1.0))
