class_name SlashProjectile
extends Node2D
## Wind Sword Slash: a crescent of wind (the swing-only sheet from the Orc1 folder) that flies
## forward in the facing direction. It pierces: every enemy it passes through is hurt once.
## Damage goes back through `on_hit`, so SkillComponent stays the one place that hurts enemies.

const SHEET: String = "res://Assets/Art/Enemies/Orc1/Orc1_attack/orc1_attack_swing.png"
const CELL: int = 64
const FIRST_FRAME: int = 2   # the arc is drawn in columns 2-5 of the 8-column sheet
const FRAME_COUNT: int = 4
const ROWS: Dictionary = {"down": 0, "up": 1, "left": 2, "right": 3}  # one row per facing
const FPS: float = 16.0
const TINT: Color = Color(0.75, 0.95, 1.0, 1.0)
const ART_LEAD: float = 12.0   # the drawn arc sits this far ahead of the cell centre
const HIT_RADIUS: float = 20.0 # the crescent is wide, so it catches enemies a little to the sides
const FADE_FRACTION: float = 0.25

static var _frames_cache: Dictionary = {}

var _direction: Vector2 = Vector2.DOWN
var _speed: float = 260.0
var _max_distance: float = 140.0
var _on_hit: Callable
var _travelled: float = 0.0
var _already_hit: Dictionary = {}  # instance id -> true, so a pierced enemy is hurt once
var _sprite: AnimatedSprite2D


static func spawn(parent: Node, from_position: Vector2, direction: Vector2, speed: float,
		max_distance: float, on_hit: Callable) -> SlashProjectile:
	var slash := SlashProjectile.new()
	slash._direction = direction.normalized()
	slash._speed = speed
	slash._max_distance = max_distance
	slash._on_hit = on_hit
	slash.z_index = 5
	parent.add_child(slash)
	slash.global_position = from_position
	return slash


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = TINT
	_sprite.scale = Vector2(0.85, 0.85)
	_sprite.sprite_frames = _get_frames(_facing_row())
	add_child(_sprite)
	_sprite.play(&"fly")


func _physics_process(delta: float) -> void:
	var step: float = _speed * delta
	global_position += _direction * step
	_travelled += step

	var remaining: float = _max_distance - _travelled
	var alpha: float = clampf(remaining / (_max_distance * FADE_FRACTION), 0.0, 1.0)
	_sprite.modulate = Color(TINT.r, TINT.g, TINT.b, alpha)

	var hit_center: Vector2 = global_position + _direction * ART_LEAD
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node2D = node as Node2D
		if enemy == null or not enemy.visible or _already_hit.has(enemy.get_instance_id()):
			continue
		if enemy.global_position.distance_to(hit_center) <= HIT_RADIUS:
			_already_hit[enemy.get_instance_id()] = true
			if _on_hit.is_valid():
				_on_hit.call(enemy)
	if remaining <= 0.0:
		queue_free()


func _facing_row() -> int:
	var direction_name: String
	if absf(_direction.x) > absf(_direction.y):
		direction_name = "right" if _direction.x > 0.0 else "left"
	else:
		direction_name = "down" if _direction.y > 0.0 else "up"
	return ROWS[direction_name]


static func _get_frames(row: int) -> SpriteFrames:
	if _frames_cache.has(row):
		return _frames_cache[row]
	var texture: Texture2D = load(SHEET) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"fly")
	frames.set_animation_loop(&"fly", true)  # keeps shimmering while it travels
	frames.set_animation_speed(&"fly", FPS)
	for i: int in range(FIRST_FRAME, FIRST_FRAME + FRAME_COUNT):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = Rect2(i * CELL, row * CELL, CELL, CELL)
		frames.add_frame(&"fly", atlas)
	_frames_cache[row] = frames
	return frames
