extends Sprite2D
## Endless horizontal scroll: slides the region window across a repeating texture,
## so one image loops forever with no second sprite and no visible seam.

@export var speed: float = 3.0  # art pixels per second; positive drifts left

var _offset: float = 0.0


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	region_enabled = true
	_apply()


func _process(delta: float) -> void:
	_offset = fposmod(_offset + speed * delta, float(texture.get_width()))
	_apply()


func _apply() -> void:
	# floorf keeps the layer on whole art pixels, so it crawls instead of shimmering.
	region_rect = Rect2(floorf(_offset), 0.0, texture.get_width(), texture.get_height())
