extends Sprite2D
## Gentle wind sway. Set the sprite's Offset so its origin sits at the base of the trunk;
## the rotation then pivots there.

@export var max_degrees: float = 0.8
@export var speed: float = 0.45  # cycles per second
@export var phase: float = -1.0  # negative = random


func _ready() -> void:
	if phase < 0.0:
		phase = randf() * TAU


func _process(_delta: float) -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	rotation_degrees = sin(t * speed * TAU + phase) * max_degrees
