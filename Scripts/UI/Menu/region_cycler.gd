extends Sprite2D
## Plays a row of equally sized frames from a larger sheet by moving the region rectangle.
## Lets the menu reuse Rowan's existing sprite sheet without cutting new files.

@export var frame_size: Vector2 = Vector2(64.0, 64.0)
@export var start: Vector2 = Vector2(0.0, 192.0)  # top-left of the first frame in the sheet
@export var frame_count: int = 4
@export var fps: float = 3.0

var _time: float = 0.0


func _ready() -> void:
	region_enabled = true
	_apply()


func _process(delta: float) -> void:
	_time += delta
	_apply()


func _apply() -> void:
	var index: int = int(_time * fps) % frame_count
	region_rect = Rect2(start + Vector2(frame_size.x * index, 0.0), frame_size)
