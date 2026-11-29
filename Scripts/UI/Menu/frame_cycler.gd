extends Sprite2D
## Loops through a horizontal sprite sheet (set Hframes in the Inspector). Used for flags.

@export var fps: float = 6.0
@export var random_phase: bool = true

var _time: float = 0.0


func _ready() -> void:
	if random_phase:
		_time = randf() * float(hframes * vframes) / fps  # flags should not wave in unison


func _process(delta: float) -> void:
	_time += delta
	frame = int(_time * fps) % (hframes * vframes)
