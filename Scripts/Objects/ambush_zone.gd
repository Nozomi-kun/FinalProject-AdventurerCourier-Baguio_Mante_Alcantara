class_name AmbushZone
extends Area2D
## Trigger area that wakes its enemies and locks the road with a Barricade until they are all
## defeated (GDD "AmbushZone"). Place the enemies as children of the "Enemies" node with
## start_active = false; the zone counts their deaths and reports upward with signals only.
## Layer 8 (Trigger), mask 2 (Player) - set in the scene.

signal started
signal cleared
signal enemy_died(enemy: Enemy, xp: int, gold: int)

# Enemies tougher than this are bosses/minibosses and are never cloned by stage scaling.
const MAX_CLONE_HEALTH: float = 60.0
const MAX_ENEMIES_PER_ZONE: int = 12
const CLONE_SPREAD: float = 36.0  # px from the enemy it copies, so the group looks like a pack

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
	# Spawn first so the copies get the same health/damage/speed multipliers as the originals.
	_spawn_extra_enemies(quest.extra_enemies_per_zone)
	for enemy: Enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.apply_difficulty(quest.enemy_health_mult, quest.enemy_damage_mult, quest.enemy_speed_mult)


# Adds `count` copies of the zone's regular enemies, cycling through them. Done in code so the
# stage scaling lives in the quest .tres and no level scene has to be edited. Must run before the
# deferred reparent in _ready(), which is why the level calls it from its own _ready().
func _spawn_extra_enemies(count: int) -> void:
	var templates: Array[Enemy] = []
	for enemy: Enemy in _enemies:
		if enemy.stats != null and enemy.stats.max_health <= MAX_CLONE_HEALTH and not enemy.scene_file_path.is_empty():
			templates.append(enemy)
	if templates.is_empty() or count <= 0:
		return
	var bounds: Rect2 = _zone_bounds()
	count = mini(count, MAX_ENEMIES_PER_ZONE - _enemies.size())
	for i: int in count:
		var template: Enemy = templates[i % templates.size()]
		var clone: Enemy = (load(template.scene_file_path) as PackedScene).instantiate() as Enemy
		clone.start_active = false  # woken by the trigger like the placed ones
		var angle: float = TAU * float(i) / float(maxi(count, 1)) + randf() * 0.6
		var pos: Vector2 = template.position + Vector2.from_angle(angle) * CLONE_SPREAD * (1.0 + float(i / 6))  # outer ring every 6 copies
		if bounds.has_area():
			pos = pos.clamp(bounds.position, bounds.end)  # never outside the barricaded stretch
		clone.position = pos
		clone.name = "Extra%d" % (i + 1)
		_enemies_root.add_child(clone)
		_enemies.append(clone)


# The trigger's rectangle in zone-local space, shrunk a little so copies stay clear of the edges.
func _zone_bounds() -> Rect2:
	for child: Node in get_children():
		var shape_node := child as CollisionShape2D
		if shape_node != null and shape_node.shape is RectangleShape2D:
			var size: Vector2 = (shape_node.shape as RectangleShape2D).size
			return Rect2(shape_node.position - size * 0.5, size).grow(-16.0)
	return Rect2()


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
