@tool
class_name CooldownPie
extends Control
## Dark pie that shrinks clockwise from 12 o'clock. Set `fraction` to remaining / total.

@export var color: Color = Color(0.0, 0.0, 0.0, 0.58)

var fraction: float = 0.0:
	set(value):
		if is_equal_approx(fraction, value):
			return
		fraction = value
		queue_redraw()


func _draw() -> void:
	if fraction <= 0.0:
		return
	var center: Vector2 = size * 0.5
	var pie_radius: float = minf(size.x, size.y) * 0.5 * 0.92
	var points := PackedVector2Array([center])
	var steps: int = 32
	for i in range(steps + 1):
		var angle: float = -PI / 2.0 + TAU * fraction * float(i) / float(steps)
		points.append(center + Vector2.from_angle(angle) * pie_radius)
	draw_colored_polygon(points, color)
