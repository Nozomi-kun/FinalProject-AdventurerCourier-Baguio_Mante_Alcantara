class_name FireballProjectile
extends Node2D
## The Fireball skill's bolt (the fire mage's spell, cropped from the guild mage sheet).
## It flies straight, leaving small flames behind, and bursts on the first enemy it reaches or
## at the end of its range. Damage is handed back through `on_hit` so SkillComponent stays the
## one place that knows how enemies are hurt.

const BOLT: Texture2D = preload("res://Assets/Art/Effects/Skills/fireball_bolt.png")
const FIRE_SHEET: String = "res://Assets/Art/Characters/NPCs/GuildHall/Fire.png"  # 8 frames of 48 px
const FIRE_FRAME: int = 48
const HIT_RADIUS: float = 11.0
const TRAIL_INTERVAL: float = 0.05

var _direction: Vector2 = Vector2.RIGHT
var _speed: float = 240.0
var _max_distance: float = 170.0
var _on_hit: Callable
var _travelled: float = 0.0
var _trail_timer: float = 0.0
var _done: bool = false


static func spawn(parent: Node, from_position: Vector2, direction: Vector2, speed: float,
		max_distance: float, on_hit: Callable) -> FireballProjectile:
	var ball := FireballProjectile.new()
	ball._direction = direction.normalized()
	ball._speed = speed
	ball._max_distance = max_distance
	ball._on_hit = on_hit
	ball.z_index = 5
	parent.add_child(ball)
	ball.global_position = from_position
	# Muzzle flash where the spell leaves Rowan's hand.
	SkillVfx.spawn(parent, FIRE_SHEET, 0, from_position, 0.0, 0.45, 24.0, 1, 3, FIRE_FRAME)
	return ball


func _ready() -> void:
	var sprite := Sprite2D.new()
	sprite.texture = BOLT
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(1.3, 1.3)
	# The cropped bolt points left, so turn it half a circle past the travel direction.
	sprite.rotation = _direction.angle() + PI
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if _done:
		return
	var step: float = _speed * delta
	global_position += _direction * step
	_travelled += step

	_trail_timer -= delta
	if _trail_timer <= 0.0:
		_trail_timer = TRAIL_INTERVAL
		var puff: SkillVfx = SkillVfx.spawn(get_parent(), FIRE_SHEET, 0, global_position,
				0.0, 0.3, 28.0, 1, 4, FIRE_FRAME)
		if puff != null:
			puff.modulate = Color(1.0, 1.0, 1.0, 0.7)
			puff.z_index = 4

	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node2D = node as Node2D
		if enemy != null and enemy.visible and enemy.global_position.distance_to(global_position) <= HIT_RADIUS + 4.0:
			if _on_hit.is_valid():
				_on_hit.call(enemy)
			_burst()
			return
	if _travelled >= _max_distance:
		_burst()


func _burst() -> void:
	_done = true
	SkillVfx.spawn(get_parent(), FIRE_SHEET, 0, global_position, 0.0, 0.9, 18.0, 2, 6, FIRE_FRAME)
	queue_free()
