class_name SkillVfx
extends AnimatedSprite2D
## One-shot sprite-sheet effect that frees itself when its animation ends.
## Sheets are frames laid out left to right, one row per variant (colour or facing). Defaults
## suit the 64 px sheets in res://Assets/Art/Effects/Skills; first_frame / frame_count trim a
## sheet to the part that is actually drawn, and frame_size handles other grids (e.g. 48 px).

const FRAME_SIZE: int = 64
const ANIM: StringName = &"fx"

# SpriteFrames are built once per sheet/row and shared by every spawned effect.
static var _frames_cache: Dictionary = {}


static func spawn(parent: Node, sheet_path: String, row: int, world_position: Vector2,
		rot: float = 0.0, fx_scale: float = 1.0, fps: float = 20.0,
		first_frame: int = 0, frame_count: int = -1, frame_size: int = FRAME_SIZE) -> SkillVfx:
	var frames: SpriteFrames = _get_frames(sheet_path, row, fps, first_frame, frame_count, frame_size)
	if frames == null:
		return null
	var fx := SkillVfx.new()
	fx.sprite_frames = frames
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # keep the pixel art crisp
	fx.z_index = 5
	fx.rotation = rot
	fx.scale = Vector2.ONE * fx_scale
	# Added to the level (not the player) so the effect stays where the skill was used.
	parent.add_child(fx)
	fx.global_position = world_position
	fx.animation_finished.connect(fx.queue_free)
	fx.play(ANIM)
	return fx


static func _get_frames(sheet_path: String, row: int, fps: float, first_frame: int,
		frame_count: int, frame_size: int) -> SpriteFrames:
	var key: String = "%s|%d|%d|%d|%d|%d" % [sheet_path, row, int(fps), first_frame, frame_count, frame_size]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var texture: Texture2D = load(sheet_path) as Texture2D
	if texture == null:
		push_warning("SkillVfx: could not load %s" % sheet_path)
		return null
	var frames := SpriteFrames.new()
	frames.add_animation(ANIM)
	frames.set_animation_loop(ANIM, false)  # non-looping so animation_finished fires
	frames.set_animation_speed(ANIM, fps)
	var total: int = floori(float(texture.get_width()) / float(frame_size))
	var count: int = total - first_frame if frame_count < 0 else mini(frame_count, total - first_frame)
	for i: int in range(first_frame, first_frame + count):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * frame_size, row * frame_size, frame_size, frame_size)
		frames.add_frame(ANIM, atlas)
	_frames_cache[key] = frames
	return frames
