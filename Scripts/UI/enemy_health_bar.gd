class_name EnemyHealthBar
extends Node2D
## Tiny bar over an enemy. Hidden until the enemy is damaged, then fades after a few seconds
## (the GDD's HUD rule), so a calm field is not covered in bars.

@export var bar_size: Vector2 = Vector2(16.0, 2.0)

var _ratio: float = 1.0
var _time_left: float = 0.0


func _ready() -> void:
	visible = false
	z_index = 50


func show_ratio(ratio: float, seconds: float = 3.0) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	_time_left = seconds
	visible = true
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_time_left -= delta
		if _time_left <= 0.0:
			visible = false


func _draw() -> void:
	var origin: Vector2 = Vector2(-bar_size.x * 0.5, 0.0)
	draw_rect(Rect2(origin - Vector2.ONE, bar_size + Vector2(2.0, 2.0)), Color(0.1, 0.06, 0.1, 0.9))
	draw_rect(Rect2(origin, Vector2(bar_size.x * _ratio, bar_size.y)), Color(0.86, 0.22, 0.22))
