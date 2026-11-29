class_name Barricade
extends StaticBody2D
## Wooden barricade that closes the road at the far end of an ambush zone (GDD "Barricade").
## It is built from fence posts in code so one scene fits any road width: set `height` to the
## walkable width at that spot. The AmbushZone calls raise() / lower(); this node never decides
## when to do either ("call down").
## Layer 1 (World), mask 0 - set in the scene.

const FENCE_TEXTURE: Texture2D = preload("res://Assets/Art/Environment/Structures/walls/fences.png")
const POST_REGION: Rect2 = Rect2(0.0, 48.0, 16.0, 16.0)
const POST_SIZE: float = 16.0
const WIDTH: float = 10.0

@export var height: float = 160.0
@export var fade_time: float = 0.3

@onready var _shape: CollisionShape2D = $CollisionShape2D

var is_raised: bool = false
var _posts: Node2D
var _tween: Tween


func _ready() -> void:
	# A fresh shape per instance: a scene sub-resource would be shared by every barricade.
	var rect := RectangleShape2D.new()
	rect.size = Vector2(WIDTH, height)
	_shape.shape = rect
	_shape.disabled = true
	_posts = Node2D.new()
	_posts.modulate.a = 0.0
	add_child(_posts)
	for i: int in int(ceil(height / POST_SIZE)):
		var post := Sprite2D.new()
		post.texture = FENCE_TEXTURE
		post.region_enabled = true
		post.region_rect = POST_REGION
		post.centered = false
		post.position = Vector2(-POST_SIZE * 0.5, -height * 0.5 + i * POST_SIZE)
		_posts.add_child(post)


func raise() -> void:
	if is_raised:
		return
	is_raised = true
	AudioManager.play_sfx(&"barricade_up")
	# Deferred: raise() is called from an Area2D signal, i.e. inside a physics callback.
	_shape.set_deferred("disabled", false)
	_fade_to(1.0)


func lower() -> void:
	if not is_raised:
		return
	is_raised = false
	AudioManager.play_sfx(&"barricade_down")
	_shape.set_deferred("disabled", true)  # the road reopens at once, the fade is cosmetic
	_fade_to(0.0)


func _fade_to(alpha: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_posts, "modulate:a", alpha, fade_time)
