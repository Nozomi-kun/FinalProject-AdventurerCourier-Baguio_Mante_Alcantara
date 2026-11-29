class_name RowanSkin
extends Node
## Swaps Rowan's sprite sheets to match his gear (GameState.look_tier(): 1 = Bronze, the default
## look, up to 6 = Celestial; follows the higher tier of weapon and armor). Child of Player.
## Each tier's SpriteFrames is rebuilt from the original one (same animations, speeds, regions)
## with that tier's sheets as atlases, so player.gd needs no changes. Frames are built once,
## on first use. The scene's own sheets (rowan_green) are a copy of the Bronze look.

const TIER_DIR: String = "res://Assets/Art/Characters/Player/rowan_tiers/lvl%d/"
# Matched against the original atlas file name, e.g. "Swordsman_rowan_Idle_without_shadow.png".
const SHEET_KEYS: Array[String] = ["Idle", "Walk", "attack", "Death", "Hurt"]

var _anim: AnimatedSprite2D
var _frames_by_tier: Dictionary = {}  # int -> SpriteFrames
var _current_tier: int = 0


func _ready() -> void:
	_anim = get_parent().get_node("AnimatedSprite2D") as AnimatedSprite2D
	_frames_by_tier[0] = _anim.sprite_frames  # keep the original as the tier 0 look
	GameState.equipment_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var tier: int = GameState.look_tier()
	if tier == _current_tier:
		return
	_current_tier = tier
	if not _frames_by_tier.has(tier):
		_frames_by_tier[tier] = _build_frames(tier)
	_apply(_frames_by_tier[tier])


# Swapping frames can reset playback, so restore the animation, frame and progress.
func _apply(frames: SpriteFrames) -> void:
	var was_playing: bool = _anim.is_playing()
	var current: StringName = _anim.animation
	var frame: int = _anim.frame
	var progress: float = _anim.frame_progress
	_anim.sprite_frames = frames
	if frames.has_animation(current):
		_anim.animation = current
		_anim.frame = frame
		_anim.frame_progress = progress
		if was_playing:
			_anim.play(current)


func _build_frames(tier: int) -> SpriteFrames:
	var base: SpriteFrames = _frames_by_tier[0]
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var sheets: Dictionary = {}
	for key: String in SHEET_KEYS:
		var path: String = (TIER_DIR % tier) + "Swordsman_lvl%d_%s_without_shadow.png" % [tier, key]
		sheets[key] = load(path) as Texture2D
	for anim_name: StringName in base.get_animation_names():
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, base.get_animation_speed(anim_name))
		frames.set_animation_loop(anim_name, base.get_animation_loop(anim_name))
		for i: int in base.get_frame_count(anim_name):
			var source := base.get_frame_texture(anim_name, i) as AtlasTexture
			var atlas := AtlasTexture.new()
			atlas.region = source.region
			atlas.atlas = _sheet_for(source, sheets)
			frames.add_frame(anim_name, atlas, base.get_frame_duration(anim_name, i))
	return frames


func _sheet_for(source: AtlasTexture, sheets: Dictionary) -> Texture2D:
	var file: String = source.atlas.resource_path.get_file()
	for key: String in SHEET_KEYS:
		if file.contains(key) and sheets[key] != null:
			return sheets[key]
	return source.atlas  # unknown sheet: keep the original rather than break the animation
