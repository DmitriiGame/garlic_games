extends Control
## Мелкие значки комнат из линий. Новых файлов с рисунками нет.

var kind := "dot"
var ink := Color("f0e6d2")
var mark := Color("c04538")


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 2.0 or h < 2.0:
		return
	match kind:
		"clock":
			var center := size * 0.5
			var radius := minf(w, h) * 0.36
			draw_arc(center, radius, 0.0, TAU, 28, ink, 2.0, true)
			draw_line(center, center + Vector2(0, -radius * 0.62), ink, 2.0, true)
			draw_line(center, center + Vector2(radius * 0.45, radius * 0.08), ink, 2.0, true)
		"eye":
			draw_arc(Vector2(w * 0.5, h * 0.58), w * 0.40, PI + 0.55, TAU - 0.55, 14, ink, 2.0, true)
			draw_arc(Vector2(w * 0.5, h * 0.42), w * 0.40, 0.55, PI - 0.55, 14, ink, 2.0, true)
			draw_circle(Vector2(w * 0.5, h * 0.5), minf(w, h) * 0.1, ink)
		"boards":
			draw_line(Vector2(w * 0.18, h * 0.78), Vector2(w * 0.82, h * 0.22), mark, 3.5, true)
			draw_line(Vector2(w * 0.18, h * 0.22), Vector2(w * 0.82, h * 0.78), mark, 3.5, true)
		"table":
			draw_line(Vector2(w * 0.12, h * 0.34), Vector2(w * 0.88, h * 0.34), ink, 2.4, true)
			draw_line(Vector2(w * 0.26, h * 0.34), Vector2(w * 0.26, h * 0.82), ink, 2.0, true)
			draw_line(Vector2(w * 0.74, h * 0.34), Vector2(w * 0.74, h * 0.82), ink, 2.0, true)
		"stove":
			draw_rect(Rect2(w * 0.14, h * 0.16, w * 0.72, h * 0.68), ink, false, 2.0)
			for spot in [Vector2(0.36, 0.40), Vector2(0.64, 0.40), Vector2(0.36, 0.66), Vector2(0.64, 0.66)]:
				draw_arc(Vector2(w * spot.x, h * spot.y), w * 0.08, 0.0, TAU, 12, mark, 1.6, true)
		"cupboard":
			draw_rect(Rect2(w * 0.14, h * 0.12, w * 0.72, h * 0.76), ink, false, 2.0)
			draw_line(Vector2(w * 0.5, h * 0.12), Vector2(w * 0.5, h * 0.88), ink, 2.0, true)
			draw_circle(Vector2(w * 0.38, h * 0.5), 1.6, ink)
			draw_circle(Vector2(w * 0.62, h * 0.5), 1.6, ink)
		_:
			draw_arc(size * 0.5, minf(w, h) * 0.16, 0.0, TAU, 16, ink, 2.0, true)
