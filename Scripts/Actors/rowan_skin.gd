class_name RowanSkin
extends Node
## Swaps Rowan's sprite sheets to match his gear. Armor and weapon are separate looks
## (GameState.look_pair(): armor tier 1-6 for the body, weapon tier 1-6 for the sword), so iron
## armor with a mithral sword shows exactly that. Child of Player.
## Each tier's SpriteFrames is rebuilt from the original one (same animations, speeds, regions)
## with that tier's sheets as atlases, so player.gd needs no changes. Frames are built once,
## on first use. The scene's own sheets (rowan_green) are a copy of the Bronze look.

const TIER_DIR: String = "res://Assets/Art/Characters/Player/rowan_tiers/lvl%d/"
# Pre-mixed sheets for "armor tier A with the sword (and slash arc) of tier W", made from the tier
# sheets by tools/mix_rowan_looks.py. Used whenever the two tiers differ.
const MIX_DIR: String = "res://Assets/Art/Characters/Player/rowan_mix/a%d_w%d/"
# Matched against the original atlas file name, e.g. "Swordsman_rowan_Idle_without_shadow.png".
const SHEET_KEYS: Array[String] = ["Idle", "Walk", "attack", "Death", "Hurt"]
# Bronze Armor and the starter tunic share the tier-1 sheets (green tunic), so the bronze shirt is a
# shader recolor of the green pixels instead of 30 extra baked sheets. Shared with the character menu.
const BRONZE_ARMOR_ID: StringName = &"bronze_armor"
const BRONZE_SHIRT_SHADER: Shader = preload("res://Assets/Shaders/bronze_shirt.gdshader")
static var _bronze_material: ShaderMaterial

## One shared material, or null when the shirt should keep its normal colors.
static func shirt_material() -> ShaderMaterial:
	if GameState.armor_id != BRONZE_ARMOR_ID:
		return null
	if _bronze_material == null:
		_bronze_material = ShaderMaterial.new()
		_bronze_material.shader = BRONZE_SHIRT_SHADER
	return _bronze_material


var _anim: AnimatedSprite2D
var _frames_by_tier: Dictionary = {}  # int -> SpriteFrames
var _current_look: Vector2i = Vector2i.ZERO  # (armor tier, weapon tier)


func _ready() -> void:
	_anim = get_parent().get_node("AnimatedSprite2D") as AnimatedSprite2D
	_frames_by_tier[0] = _anim.sprite_frames  # keep the original sprite's layout as the template
	GameState.equipment_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	# Before the look comparison: padded tunic -> bronze armor keeps the same tier-1 sheets.
	_anim.material = shirt_material()
	var look: Vector2i = GameState.look_pair()
	if look == _current_look:
		return
	_current_look = look
	var key: int = look.x * 10 + look.y
	if not _frames_by_tier.has(key):
		_frames_by_tier[key] = _build_frames(look)
	_apply(_frames_by_tier[key])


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


func _build_frames(look: Vector2i) -> SpriteFrames:
	var base: SpriteFrames = _frames_by_tier[0]
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	var sheets: Dictionary = {}
	for key: String in SHEET_KEYS:
		var path: String
		if look.x == look.y:
			path = (TIER_DIR % look.x) + "Swordsman_lvl%d_%s_without_shadow.png" % [look.x, key]
		else:
			path = (MIX_DIR % [look.x, look.y]) + "Swordsman_a%d_w%d_%s_without_shadow.png" % [look.x, look.y, key]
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
