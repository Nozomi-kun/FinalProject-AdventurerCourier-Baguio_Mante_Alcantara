extends Node2D
## Combat sandbox. Fight goblins in waves, try Flash Step, skills and potions.
##   R = reset the fight    Esc = back to the main menu

const GOBLIN: PackedScene = preload("res://Scenes/Actors/Enemies/goblin_raider.tscn")
const MENU_SCENE: String = "res://Scenes/main.tscn"
const ARENA_SIZE: Vector2i = Vector2i(640, 400)

@export var goblins_per_wave: int = 3
@export var wave_delay: float = 2.5

@onready var _objects: Node2D = $Objects
@onready var _spawns: Node2D = $Spawns
@onready var _wave_label: Label = $UI/WaveLabel

var _alive: int = 0
var _wave: int = 0
var _player: Node2D


func _ready() -> void:
	AudioManager.stop_music()
	_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null:
		var skill_component: SkillComponent = _player.get_node_or_null("SkillComponent") as SkillComponent
		if skill_component != null:
			skill_component.ignore_level_locks = true  # sandbox: every skill usable
			skill_component.courier_level = 99
	if _player != null:
		var camera: Camera2D = _player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			camera.limit_left = 0
			camera.limit_top = 0
			camera.limit_right = ARENA_SIZE.x
			camera.limit_bottom = ARENA_SIZE.y
	_spawn_wave()


func _unhandled_input(event: InputEvent) -> void:
	# Esc is the pause menu's now (it has a Main Menu button); only R is handled here.
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reset_fight()


func _spawn_wave() -> void:
	_wave += 1
	var points: Array[Node] = _spawns.get_children()
	var count: int = mini(goblins_per_wave + _wave - 1, points.size() * 2)
	for i in count:
		var goblin: Enemy = GOBLIN.instantiate() as Enemy
		var point: Marker2D = points[i % points.size()] as Marker2D
		goblin.position = point.position + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
		goblin.died.connect(_on_goblin_died)
		_objects.add_child(goblin)
		_alive += 1
	_wave_label.text = "WAVE %d" % _wave


func _on_goblin_died(_enemy: Enemy, xp: int, gold: int) -> void:
	print("Goblin defeated: +%d XP, +%d gold (not applied yet: no progression system)" % [xp, gold])
	_alive -= 1
	if _alive <= 0:
		await get_tree().create_timer(wave_delay).timeout
		if is_inside_tree():
			_spawn_wave()


func _reset_fight() -> void:
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		node.queue_free()
	_alive = 0
	_wave = 0
	if _player != null and _player.has_method("revive"):
		_player.call("revive")
		_player.global_position = Vector2(320.0, 280.0)
	_spawn_wave()
