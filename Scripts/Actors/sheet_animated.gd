class_name SheetAnimated
extends StaticBody2D
## Looping sprite-sheet character or prop (guild NPCs, the fire on the magic circle).
## Everything is set in the Inspector, so a new NPC needs no new script and no hand-built
## SpriteFrames: pick the sheet, the frame size, the row and how many frames to loop.

@export var display_name: String = "Guild member"
@export var sheet: Texture2D
## Size of ONE frame in the sheet, in pixels.
@export var frame_size: Vector2i = Vector2i(32, 32)
## Row in the sheet (rows are usually facings: front, left, right, back).
@export var row: int = 0
@export var first_frame: int = 0
@export var frame_count: int = 1
@export var fps: float = 6.0
## Pixel row of the character's feet inside a frame. Used to put the feet on this node's
## ground point so y-sorting against the player works.
@export var feet_y: float = 31.0
## Pixel column of the body centre inside a frame. Leave at -1 for "the frame's centre";
## set it when the art is drawn off-centre (e.g. a mage with a spell stream to one side).
@export var feet_x: float = -1.0
@export var flip_h: bool = false
## Off for things the player may walk through (fire) or can't reach anyway (behind a desk).
@export var blocks_movement: bool = true

# The player's origin sits 13 px above its feet; matching that keeps y-sort consistent.
const FEET_OFFSET: float = 13.0
const ANIM: StringName = &"loop"

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _body: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	if sheet == null:
		push_warning("SheetAnimated '%s' has no sheet assigned." % name)
		return
	_sprite.sprite_frames = _build_frames()
	var center_x: float = frame_size.x / 2.0 if feet_x < 0.0 else feet_x
	_sprite.offset = Vector2(frame_size.x / 2.0 - center_x, FEET_OFFSET - (feet_y - frame_size.y / 2.0))
	_sprite.flip_h = flip_h
	_sprite.play(ANIM)
	# Random start frame so a room of identical idle loops doesn't breathe in unison.
	_sprite.set_frame_and_progress(randi() % maxi(frame_count, 1), 0.0)
	_body.set_deferred("disabled", not blocks_movement)


func _build_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation(ANIM)
	frames.set_animation_loop(ANIM, true)
	frames.set_animation_speed(ANIM, fps)
	for i: int in frame_count:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2((first_frame + i) * frame_size.x, row * frame_size.y, frame_size.x, frame_size.y)
		frames.add_frame(ANIM, atlas)
	return frames
