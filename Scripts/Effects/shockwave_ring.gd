class_name ShockwaveRing
extends Node2D
## A quick expanding ring for ground-slam attacks. Purely visual: the damage comes from the
## attacker's Hitbox. Spawn it with ShockwaveRing.spawn(parent, position, radius).

var _radius: float = 40.0
var _progress: float = 0.0


static func spawn(parent: Node, at: Vector2, radius: float) -> void:
	var ring := ShockwaveRing.new()
	ring._radius = radius
	ring.global_position = at
	ring.z_index = 5
	parent.add_child(ring)
	var tween: Tween = ring.create_tween()
	tween.tween_property(ring, "_progress", 1.0, 0.35)
	tween.tween_callback(ring.queue_free)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var r: float = _radius * clampf(_progress, 0.05, 1.0)
	var alpha: float = 1.0 - _progress
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(0.75, 0.9, 1.0, alpha), 2.0)
	draw_arc(Vector2.ZERO, r * 0.7, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, alpha * 0.6), 1.0)
