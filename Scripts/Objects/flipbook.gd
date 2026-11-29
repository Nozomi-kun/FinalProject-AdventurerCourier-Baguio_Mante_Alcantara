class_name Flipbook
extends Sprite2D
## Loops the frames of a horizontal sprite strip (torches, campfires). A Sprite2D with hframes
## is much cheaper than an AnimatedSprite2D + SpriteFrames for a prop that only loops one strip.
## The start time is randomised so neighbouring flames do not flicker in lockstep.

@export var fps: float = 8.0

var _time: float = 0.0


func _ready() -> void:
	# region_enabled + hframes would slice the cropped region instead of the whole strip, which
	# makes the flame jump around. Frames come from hframes alone.
	region_enabled = false
	_time = randf() * float(hframes * vframes)


func _process(delta: float) -> void:
	_time += delta * fps
	frame = int(_time) % (hframes * vframes)
