class_name AmbushZone
extends Area2D
## Trigger area that wakes its enemies and locks the road with a Barricade until they are all
## defeated (GDD "AmbushZone"). Place the enemies as children of the "Enemies" node with
## start_active = false; the zone counts their deaths and reports upward with signals only.
## Layer 8 (Trigger), mask 2 (Player) - set in the scene.

signal started
signal cleared
signal enemy_died(enemy: Enemy, xp: int, gold: int)

# Enemies must sort against the player, so they leave the zone for the level's y-sorted
# container (any node in this group) as soon as the level is built.
const Y_SORT_GROUP: StringName = &"y_sort_objects"

@export var barricade_path: NodePath = ^"Barricade"
@export var enemies_path: NodePath = ^"Enemies"

@onready var _barricade: Barricade = get_node(barricade_path) as Barricade
@onready var _enemies_root: Node2D = get_node(enemies_path) as Node2D

var is_active: bool = false
var is_cleared: bool = false

var _enemies: Array[Enemy] = []
var _alive: int = 0


func _ready() -> void:
	for child: Node in _enemies_root.get_children():
		var enemy: Enemy = child as Enemy
		if enemy != null:
			_enemies.append(enemy)
	body_entered.connect(_on_body_entered)
	# Deferred: the level is still adding its own children when this _ready runs.
	_move_enemies_to_sorted_parent.call_deferred()


# The level calls this once, so the zone never has to know which quest is running.
func apply_difficulty(quest: QuestData) -> void:
	if quest == null:
		return
	for enemy: Enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.apply_difficulty(quest.enemy_health_mult, quest.enemy_damage_mult, quest.enemy_speed_mult)


func _move_enemies_to_sorted_parent() -> void:
	var sorted_parent: Node = get_tree().get_first_node_in_group(Y_SORT_GROUP)
	if sorted_parent == null:
		return
	for enemy: Enemy in _enemies:
		enemy.reparent(sorted_parent, true)  # keeps the global position set in the editor


func _on_body_entered(body: Node2D) -> void:
	if is_active or is_cleared or not body.is_in_group(&"player"):
		return
	is_active = true
	set_deferred("monitoring", false)  # one-shot: the trigger never fires twice
	for enemy: Enemy in _enemies:
		if is_instance_valid(enemy):
			_alive += 1
			enemy.died.connect(_on_enemy_died)
			enemy.activate()
	_barricade.raise()
	started.emit()
	if _alive == 0:  # an empty zone must never lock the player in
		_finish()


func _on_enemy_died(enemy: Enemy, xp: int, gold: int) -> void:
	enemy_died.emit(enemy, xp, gold)
	_alive -= 1
	if _alive <= 0:
		_finish()


func _finish() -> void:
	is_active = false
	is_cleared = true
	_barricade.lower()
	cleared.emit()
