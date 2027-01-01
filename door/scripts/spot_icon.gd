extends Control
## Значок на объекте: глаз, рука или приоткрытая дверь-ромб.

const INK := Color("ebe8e2")
const RED := Color("cf372d")
const SHADOW := Color(0, 0, 0, 0.55)

var kind := "eye"
var hot := false
var dim := false
var selected := false:
	set(value):
		selected = value
		queue_redraw()
var glyph := 34.0
var opacity := 0.67


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(48, 48)


func _draw() -> void:
	var center := size * 0.5
	var ink := INK
	ink.a = opacity * (0.45 if dim else 1.0)
	var ring := maxf(22.0, minf(size.x, size.y) * 0.42)
	if selected:
		ink.a = 1.0
		draw_arc(center, ring, 0.0, TAU, 36, Color(0.92, 0.90, 0.84, 0.95), 2.4, true)
	if hot:
		draw_arc(center, ring, 0.0, TAU, 36, Color(RED.r, RED.g, RED.b, 0.92), 2.6, true)
		var pip := center + Vector2(ring * 0.70, -ring * 0.70)
		draw_circle(pip, 6.0, RED)
		draw_arc(pip, 6.0, 0.0, TAU, 16, Color("140c0a"), 1.4, true)
	_glyph(center + Vector2(0.6, 1.2), SHADOW)
	_glyph(center, ink)


func _glyph(center: Vector2, color: Color) -> void:
	var k := glyph / 32.0
	match kind:
		"hand":
			_stroke(_hand_points(center, k), color, 2.15 * k * 1.15, false)
		"door", "diamond":
			_stroke(_map(center, k, [Vector2(13, 2.5), Vector2(2.5, 16), Vector2(13, 29.5)]), color, 2.15 * k * 1.15, true)
			_stroke(_map(center, k, [Vector2(19, 7), Vector2(29.5, 16), Vector2(19, 25)]), color, 2.15 * k * 1.15, true)
			draw_circle(center + Vector2((23.75 - 16.0) * k, 0), 1.35 * k, color)
		_:
			_stroke(_eye_outline(center, k), color, 2.15 * k * 1.15, true)
			draw_arc(center, 4.6 * k, 0.0, TAU, 20, color, 2.15 * k * 1.15, true)


func _eye_outline(center: Vector2, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append_array(_bezier(center, k, Vector2(1.5, 16), Vector2(9, 3.5), Vector2(23, 3.5), Vector2(30.5, 16)))
	var bot := _bezier(center, k, Vector2(30.5, 16), Vector2(23, 28.5), Vector2(9, 28.5), Vector2(1.5, 16))
	for i in range(1, bot.size()):
		pts.append(bot[i])
	return pts


func _hand_points(center: Vector2, k: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(_pt(center, k, Vector2(11, 30)))
	pts.append(_pt(center, k, Vector2(10, 26)))
	pts.append(_pt(center, k, Vector2(4, 17.5)))
	_append_bezier(pts, center, k, Vector2(4, 17.5), Vector2(2, 14.5), Vector2(5, 12.5), Vector2(7, 15))
	pts.append(_pt(center, k, Vector2(9.5, 18)))
	pts.append(_pt(center, k, Vector2(9.5, 8)))
	_append_bezier(pts, center, k, Vector2(9.5, 8), Vector2(9.5, 5), Vector2(13.5, 5), Vector2(13.5, 8))
	pts.append(_pt(center, k, Vector2(13.5, 14)))
	pts.append(_pt(center, k, Vector2(13.5, 4.5)))
	_append_bezier(pts, center, k, Vector2(13.5, 4.5), Vector2(13.5, 1.5), Vector2(17.8, 1.5), Vector2(17.8, 4.5))
	pts.append(_pt(center, k, Vector2(17.8, 14)))
	pts.append(_pt(center, k, Vector2(17.8, 6.5)))
	_append_bezier(pts, center, k, Vector2(17.8, 6.5), Vector2(17.8, 3.6), Vector2(22, 3.6), Vector2(22, 6.5))
	pts.append(_pt(center, k, Vector2(22, 15)))
	pts.append(_pt(center, k, Vector2(22, 10)))
	_append_bezier(pts, center, k, Vector2(22, 10), Vector2(22, 7.2), Vector2(26.3, 7.2), Vector2(26.3, 10))
	pts.append(_pt(center, k, Vector2(26.3, 20)))
	_append_bezier(pts, center, k, Vector2(26.3, 20), Vector2(26.3, 24), Vector2(23, 26.5), Vector2(22, 30))
	return pts


func _map(center: Vector2, k: float, raw: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for item in raw:
		pts.append(_pt(center, k, item))
	return pts


func _pt(center: Vector2, k: float, p: Vector2) -> Vector2:
	return center + Vector2((p.x - 16.0) * k, (p.y - 16.0) * k)


func _bezier(center: Vector2, k: float, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 17:
		var t := float(i) / 16.0
		var u := 1.0 - t
		var p := u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3
		pts.append(_pt(center, k, p))
	return pts


func _append_bezier(pts: PackedVector2Array, center: Vector2, k: float, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> void:
	var curve := _bezier(center, k, p0, p1, p2, p3)
	for i in range(1, curve.size()):
		pts.append(curve[i])


func _stroke(points: PackedVector2Array, color: Color, width: float, closed: bool) -> void:
	if points.size() < 2:
		return
	var pts := points.duplicate()
	if closed:
		pts.append(points[0])
	draw_polyline(pts, color, width, true)
