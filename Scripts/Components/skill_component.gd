class_name SkillComponent
extends Node
## Owns skill cooldowns and effects. Child of the Player; listens to the player's
## `skill_requested(slot)` signal ("signal up") and reports back through `skill_used`.
## Enemies only need to be in the "enemies" group and optionally implement
## take_damage(amount: float) and stun(seconds: float).

signal skill_used(slot: int, skill_id: StringName)

@export var skills: Array[SkillData] = []
## The loadout, Courier Level and weapon damage come from GameState (Character screen).
## Turn this on for sandboxes (combat_test) so every skill works regardless of level.
@export var ignore_level_locks: bool = false
@export var courier_level: int = 5
@export var weapon_damage: float = 12.0

var _cooldowns: Dictionary = {}  # slot -> seconds remaining
var _player: CharacterBody2D


func _ready() -> void:
	_player = get_parent() as CharacterBody2D
	_sync_from_game_state()
	GameState.skills_changed.connect(_sync_from_game_state)
	GameState.equipment_changed.connect(_sync_from_game_state)
	GameState.xp_changed.connect(_on_xp_changed)
	if _player != null and _player.has_signal("skill_requested"):
		_player.connect("skill_requested", request)


func _on_xp_changed(_xp: int, _level: int) -> void:
	_sync_from_game_state()


# Pulls the equipped skills (slot order), level and weapon damage. Cooldowns are kept.
func _sync_from_game_state() -> void:
	skills = []
	for slot: int in GameState.SKILL_SLOTS:
		skills.append(GameState.skill_in_slot(slot + 1))
	courier_level = 99 if ignore_level_locks else GameState.level
	weapon_damage = GameState.weapon_damage()


func _process(delta: float) -> void:
	for slot: Variant in _cooldowns.keys():
		_cooldowns[slot] = maxf(float(_cooldowns[slot]) - delta, 0.0)


# x = seconds remaining, y = total cooldown. Used by the HUD for the sweep overlay.
func get_cooldown(slot: int) -> Vector2:
	var data: SkillData = _data(slot)
	if data == null:
		return Vector2.ZERO
	return Vector2(float(_cooldowns.get(slot, 0.0)), data.cooldown)


func is_unlocked(slot: int) -> bool:
	var data: SkillData = _data(slot)
	return data != null and courier_level >= data.unlock_level


func request(slot: int) -> void:
	var data: SkillData = _data(slot)
	if data == null or _player == null:
		return
	if not is_unlocked(slot):
		# Tell the player why nothing happened instead of failing silently.
		if not bool(_player.get("is_dead")) and float(_cooldowns.get(&"locked_hint", 0.0)) <= 0.0:
			_cooldowns[&"locked_hint"] = 1.0
			FloatingText.spawn(_player, _player.global_position + Vector2(0.0, -26.0),
					"%s: Lv %d" % [data.display_name, data.unlock_level], Color(1.0, 0.7, 0.4))
		return
	if float(_cooldowns.get(slot, 0.0)) > 0.0 or bool(_player.get("is_dead")):
		return
	_cooldowns[slot] = data.cooldown
	match data.kind:
		"slash":
			_slash(data)
		"bash":
			_bash(data)
		"fireball":
			_fireball(data)
	skill_used.emit(slot, data.id)


func _data(slot: int) -> SkillData:
	var index: int = slot - 1
	return skills[index] if index >= 0 and index < skills.size() else null


# Where Rowan's body is drawn (his sprite cell is centred on this), used to anchor effects.
func _body_center() -> Vector2:
	var sprite: AnimatedSprite2D = _player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	return sprite.global_position + sprite.offset if sprite != null else _player.global_position


func _facing() -> Vector2:
	var facing: Vector2 = _player.get("facing_vector")
	return facing if facing != Vector2.ZERO else Vector2.DOWN


# Wind Sword Slash: a crescent of wind that flies forward and cuts through every enemy it meets.
func _slash(data: SkillData) -> void:
	var damage: float = weapon_damage * data.damage_multiplier
	var facing: Vector2 = _facing()
	AudioManager.play_sfx(&"skill_slash")
	SlashProjectile.spawn(_player.get_parent(), _body_center() + facing * 8.0, facing,
			data.projectile_speed, data.range_px,
			func(enemy: Node2D) -> void: _hit(enemy, damage, 0.0))


# Shield Bash: a floating shield pops up in front of Rowan, then slams forward. The damage and
# stun land when the shield does (the callback), not when the key is pressed.
func _bash(data: SkillData) -> void:
	var damage: float = weapon_damage * data.damage_multiplier
	var facing: Vector2 = _facing()
	ShieldVfx.spawn(_player.get_parent(), _player.global_position, facing, data.range_px,
			func() -> void: _bash_impact(data, damage, facing))


func _bash_impact(data: SkillData, damage: float, facing: Vector2) -> void:
	if not is_instance_valid(_player):
		return
	AudioManager.play_sfx(&"skill_bash")  # lands with the shield, not with the key press
	var half_cone: float = cos(deg_to_rad(65.0))
	for enemy: Node2D in _enemies_in_range(data.range_px + 6.0):
		var to_enemy: Vector2 = _player.global_position.direction_to(enemy.global_position)
		if to_enemy.dot(facing) >= half_cone:
			_hit(enemy, damage, data.stun_time)


# Fireball: the bolt carries its own damage; _hit runs when it reaches an enemy.
func _fireball(data: SkillData) -> void:
	var damage: float = weapon_damage * data.damage_multiplier
	var facing: Vector2 = _facing()
	AudioManager.play_sfx(&"fireball_cast")
	FireballProjectile.spawn(_player.get_parent(), _body_center() + facing * 10.0 + Vector2(0.0, 2.0),
			facing, data.projectile_speed, data.range_px,
			func(enemy: Node2D) -> void:
				AudioManager.play_sfx(&"fireball_hit")
				_hit(enemy, damage, 0.0))


func _enemies_in_range(range_px: float) -> Array[Node2D]:
	var found: Array[Node2D] = []
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node2D = node as Node2D
		if enemy != null and enemy.visible and _player.global_position.distance_to(enemy.global_position) <= range_px:
			found.append(enemy)
	return found


# Duck-typed so enemies need no shared base class yet.
func _hit(enemy: Node2D, damage: float, stun_seconds: float) -> void:
	if enemy.has_method("take_damage"):
		enemy.call("take_damage", damage)
	if stun_seconds > 0.0 and enemy.has_method("stun"):
		enemy.call("stun", stun_seconds)
