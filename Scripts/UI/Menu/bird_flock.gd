extends Node2D
## Sends a small flock of birds across the sky every so often. Drawn in art pixels,
## so it must live under the (scaled) World node.

@export var bird_texture: Texture2D
@export var lane: Rect2 = Rect2(-24.0, 10.0, 330.0, 34.0)  # flight band, art pixels
@export var min_wait: float = 5.0
@export var max_wait: float = 12.0

var _birds: Array[Dictionary] = []
var _wait: float = 2.0


func _process(delta: float) -> void:
	if _birds.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_spawn_flock()
		return
	for i in range(_birds.size() - 1, -1, -1):
		var bird: Dictionary = _birds[i]
		var sprite: Sprite2D = bird["sprite"]
		bird["time"] += delta
		sprite.position.x += float(bird["speed"]) * delta
		sprite.position.y = float(bird["y"]) + sin(float(bird["time"]) * 2.2 + float(bird["phase"])) * 1.5
		sprite.frame = int(float(bird["time"]) * 7.0 + float(bird["phase"])) % 3
		var left_edge: bool = float(bird["speed"]) < 0.0 and sprite.position.x < lane.position.x
		var right_edge: bool = float(bird["speed"]) > 0.0 and sprite.position.x > lane.end.x
		if left_edge or right_edge:
			sprite.queue_free()
			_birds.remove_at(i)
	if _birds.is_empty():
		_wait = randf_range(min_wait, max_wait)


func _spawn_flock() -> void:
	if bird_texture == null:
		return
	var going_right: bool = randf() < 0.5
	var lead_y: float = randf_range(lane.position.y, lane.end.y)
	var base_speed: float = randf_range(16.0, 24.0) * (1.0 if going_right else -1.0)
	for i in randi_range(3, 5):
		var sprite := Sprite2D.new()
		sprite.texture = bird_texture
		sprite.hframes = 3
		sprite.position = Vector2((lane.position.x if going_right else lane.end.x) - float(i) * 9.0 * signf(base_speed),
				lead_y + float(i % 2) * 5.0)
		add_child(sprite)
		_birds.append({"sprite": sprite, "speed": base_speed + randf_range(-2.0, 2.0),
				"y": sprite.position.y, "phase": randf() * TAU, "time": 0.0})
