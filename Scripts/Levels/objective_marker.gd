class_name ObjectiveMarker
extends Area2D
## Pulsing floor ring that asks the player to walk somewhere. Emits `reached` once, then hides.
## Layer 8 (Trigger), mask 2 (Player) - set in the scene. Drawn in code, so it needs no art.

signal reached

@export var radius: float = 14.0
@export var ring_color: Color = Color(1.0, 0.9, 0.4)

var _pulse: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	set_active(false)


func set_active(value: bool) -> void:
	visible = value
	set_process(value)
	# Deferred: this can be called from a physics callback. Turning monitoring on also reports
	# bodies that are already standing inside.
	set_deferred("monitoring", value)


func _process(delta: float) -> void:
	_pulse += delta * 3.0
	queue_redraw()


func _draw() -> void:
	var r: float = radius + sin(_pulse) * 1.5
	draw_circle(Vector2.ZERO, r - 1.0, Color(ring_color, 0.18))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, ring_color, 1.5)


func _on_body_entered(_body: Node2D) -> void:
	set_active(false)
	reached.emit()
