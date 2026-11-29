extends CharacterBody2D
## Player. Reads only Input Map actions, so keyboard and touch controls share one code path.
## Attacks aim automatically (nearest enemy in range, otherwise the facing direction).

signal dodged  # kept for existing listeners; emitted when Flash Step starts
signal potion_requested
signal skill_requested(slot: int)  # slot 1 = skill1, slot 2 = skill2
signal potions_changed(count: int)  # NEW (combat)
signal player_died  # NEW (combat): the mission-failed screen will listen to this

# Names must match Project Settings > Input Map exactly (case-sensitive).
const ACT_LEFT: StringName = &"Left"
const ACT_RIGHT: StringName = &"Right"
const ACT_UP: StringName = &"Up"
const ACT_DOWN: StringName = &"Down"
const ACT_ATTACK: StringName = &"attack"
const ACT_DODGE: StringName = &"dodge"        # rename "Dodge" in the Input Map
const ACT_POTION: StringName = &"use_potion"  # add this in the Input Map
const ACT_SKILL1: StringName = &"skill1"
const ACT_SKILL2: StringName = &"skill2"

# -1.0 makes get_vector use each action's own deadzone from the Input Map.
const STICK_DEADZONE: float = -1.0

# Seconds between footsteps while walking (walk speed is 100 px/s).
const STEP_INTERVAL: float = 0.3

# Validated in _ready so a typo fails loudly instead of silently doing nothing.
const REQUIRED_ACTIONS: Array[StringName] = [
	ACT_LEFT, ACT_RIGHT, ACT_UP, ACT_DOWN,
	ACT_ATTACK, ACT_DODGE, ACT_POTION, ACT_SKILL1, ACT_SKILL2,
]

@export var speed: float = 100.0
@export_group("Flash Step")
@export var flash_speed: float = 200.0
@export var flash_duration: float = 0.09          # 200 * 0.09 = 18 px
@export var flash_invulnerable_time: float = 0.07 # must stay <= flash_duration
@export var flash_cooldown: float = 1.0
@export var flash_tint: Color = Color(0.6, 0.9, 1.0, 0.7)
@export var afterimage_interval: float = 0.02     # shorter, so the trail still shows in 0.09 s
@export var afterimage_fade: float = 0.25
@export_group("Auto Aim")
@export var aim_range: float = 48.0
@export_group("Combat")  # NEW (combat)
@export var max_health: float = 100.0
@export var attack_damage: float = 12.0          # Worn Shortsword; equipment will set this later
@export var attack_reach: float = 10.0           # distance of the swing in front of Rowan
@export var attack_radius: float = 10.0
@export var attack_knockback: float = 110.0
## 0 = rooted during the swing (old behaviour), 1 = full speed. Lets thumbs keep moving.
@export_range(0.0, 1.0, 0.05) var attack_move_scale: float = 0.5
## A press made during a swing is remembered this long and fires when the swing ends.
@export var attack_buffer_time: float = 0.25
@export var armor_defense: float = 0.0           # damage taken = max(1, enemy damage - defense)
@export var hurt_invulnerable_time: float = 0.5  # GDD: brief invulnerability after a hit
@export var potion_count: int = 3
@export var potion_heal: float = 40.0

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var facing: String = "down"   # "down", "up", "right" (left = right + flip_h)
var facing_vector: Vector2 = Vector2.DOWN
var is_attacking: bool = false
var is_dead: bool = false
var is_dodging: bool = false  # true while flash stepping (name kept for other scripts)
var is_invulnerable: bool = false  # Flash Step i-frames; checked when a hit arrives
# Ground type under Rowan: &"wood", &"grass", &"dirt" or &"stone". Each level sets it.
var footstep_surface: StringName = &"dirt"

# NEW (combat) ---- built in _ensure_combat_nodes(), or put nodes with these names in player.tscn
var health: HealthComponent
var hurtbox: Hurtbox
var attack_hitbox: Hitbox
var _knockback: Vector2 = Vector2.ZERO
var _hurt_invuln_left: float = 0.0
var _attack_buffer_left: float = 0.0

var _flash_dir: Vector2 = Vector2.ZERO
var _flash_elapsed: float = 0.0
var _flash_cooldown_left: float = 0.0
var _afterimage_timer: float = 0.0
var _step_timer: float = 0.0


func _ready() -> void:
	_validate_input_actions()
	add_to_group("player")
	# NEW (combat): layers from the GDD (2 = Player, mask 1 = World) so every scene agrees.
	collision_layer = 2
	collision_mask = 1
	_ensure_skill_component()
	_ensure_combat_nodes()
	anim.animation_finished.connect(_on_animation_finished)
	anim.frame_changed.connect(_on_anim_frame_changed)
	potion_requested.connect(_use_potion)


# NEW: skills live in a child node so this script stays about movement and combat input.
# If you add a SkillComponent node to player.tscn by hand, this does nothing.
func _ensure_skill_component() -> void:
	if get_node_or_null("SkillComponent") != null:
		return
	var component := SkillComponent.new()
	component.name = "SkillComponent"
	add_child(component)


# NEW: x = seconds remaining, y = total. Read by the touch HUD for the cooldown sweep.
func get_flash_cooldown() -> Vector2:
	return Vector2(_flash_cooldown_left, flash_cooldown)


# Reports every missing action at once, instead of one engine error per frame.
func _validate_input_actions() -> void:
	for action: StringName in REQUIRED_ACTIONS:
		if not InputMap.has_action(action):
			push_error("Player: Input Map is missing action '%s'" % action)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	_flash_cooldown_left = maxf(_flash_cooldown_left - delta, 0.0)
	_update_hurt_state(delta)  # NEW (combat)

	if is_dodging:
		_process_flash_step(delta)
		return

	if Input.is_action_just_pressed(ACT_DODGE) and _flash_cooldown_left <= 0.0:
		_start_flash_step()
		return

	if Input.is_action_just_pressed(ACT_POTION):
		potion_requested.emit()  # _use_potion listens; the HUD can listen too
	if Input.is_action_just_pressed(ACT_SKILL1):
		skill_requested.emit(1)  # SkillComponent listens
	if Input.is_action_just_pressed(ACT_SKILL2):
		skill_requested.emit(2)

	# Remember a press that lands mid-swing, and let a held button keep swinging.
	_attack_buffer_left = maxf(_attack_buffer_left - delta, 0.0)
	if Input.is_action_just_pressed(ACT_ATTACK):
		_attack_buffer_left = attack_buffer_time
	if not is_attacking and (_attack_buffer_left > 0.0 or Input.is_action_pressed(ACT_ATTACK)):
		_attack_buffer_left = 0.0
		_attack()

	if is_attacking:
		# Keep walking (slower) while swinging; facing and animation stay on the swing.
		var swing_dir: Vector2 = Input.get_vector(ACT_LEFT, ACT_RIGHT, ACT_UP, ACT_DOWN, STICK_DEADZONE)
		velocity = swing_dir * speed * attack_move_scale + _knockback  # NEW (combat): a hit can still shove Rowan
		move_and_slide()
		return

	var dir: Vector2 = Input.get_vector(ACT_LEFT, ACT_RIGHT, ACT_UP, ACT_DOWN, STICK_DEADZONE)
	velocity = dir * speed + _knockback
	move_and_slide()

	if dir != Vector2.ZERO:
		_update_facing(dir)
		anim.play("walk_" + facing)
		# Real speed, not input: pressing into a wall should not make footsteps.
		if get_real_velocity().length() > 20.0:
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = STEP_INTERVAL
				AudioManager.play_footstep(footstep_surface)
	else:
		_step_timer = 0.0  # the first step sounds at once when walking resumes
		_play_idle()


func _update_facing(dir: Vector2) -> void:
	facing_vector = dir.normalized()
	if absf(dir.x) > absf(dir.y):
		facing = "right"
		anim.flip_h = dir.x < 0.0   # flip for left
	else:
		facing = "down" if dir.y > 0.0 else "up"
		anim.flip_h = false


func _play_idle() -> void:
	match facing:
		"right":
			anim.play("idle_right")
		"up":
			anim.play("idle_up")
		_:
			anim.play("idle_down")


func _attack() -> void:
	is_attacking = true
	_update_facing(_aim_direction())
	anim.play("attack_" + facing)
	AudioManager.play_sfx(&"sword_swing")


# Auto-aim: nearest node in the "enemies" group within range, else keep facing.
# Enemies must call add_to_group("enemies") once they exist.
func _aim_direction() -> Vector2:
	var nearest: Node2D = null
	var nearest_dist: float = aim_range
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node2D = node as Node2D
		if enemy == null:
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist < nearest_dist:
			nearest_dist = dist
			nearest = enemy
	if nearest != null:
		return global_position.direction_to(nearest.global_position)
	return facing_vector


func _start_flash_step() -> void:
	var dir: Vector2 = Input.get_vector(ACT_LEFT, ACT_RIGHT, ACT_UP, ACT_DOWN, STICK_DEADZONE)
	_flash_dir = dir.normalized() if dir != Vector2.ZERO else facing_vector
	_update_facing(_flash_dir)
	is_attacking = false  # a flash step cancels an attack swing
	attack_hitbox.deactivate()  # NEW (combat)
	is_dodging = true
	is_invulnerable = true
	_flash_elapsed = 0.0
	_afterimage_timer = 0.0
	_flash_cooldown_left = flash_cooldown
	# No dedicated art: a fast, tinted walk cycle plus afterimages sells the effect.
	anim.speed_scale = 2.0
	anim.modulate = flash_tint
	anim.play("walk_" + facing)
	_spawn_afterimage()  # one ghost at the start point
	AudioManager.play_sfx(&"dodge")
	dodged.emit()


func _process_flash_step(delta: float) -> void:
	_flash_elapsed += delta
	if _flash_elapsed >= flash_invulnerable_time:
		is_invulnerable = false

	_afterimage_timer -= delta
	if _afterimage_timer <= 0.0:
		_afterimage_timer = afterimage_interval
		_spawn_afterimage()

	velocity = _flash_dir * flash_speed
	move_and_slide()
	if _flash_elapsed >= flash_duration:
		_end_flash_step()


func _end_flash_step() -> void:
	is_dodging = false
	is_invulnerable = false
	anim.speed_scale = 1.0
	anim.modulate = Color.WHITE


# Copies the current frame into a throwaway Sprite2D that fades out. It is added
# to the parent (not the player) so it stays where it was spawned instead of
# following Rowan.
func _spawn_afterimage() -> void:
	var frames: SpriteFrames = anim.sprite_frames
	if frames == null:
		return
	var tex: Texture2D = frames.get_frame_texture(anim.animation, anim.frame)
	if tex == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.centered = anim.centered
	ghost.offset = anim.offset
	ghost.flip_h = anim.flip_h
	ghost.global_position = anim.global_position
	ghost.global_scale = anim.global_scale
	ghost.modulate = flash_tint
	ghost.z_index = z_index - 1  # draw behind the player
	get_parent().add_child(ghost)
	var tween: Tween = ghost.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, afterimage_fade)
	tween.tween_callback(ghost.queue_free)


func die() -> void:
	# Call this from anywhere: player.die()
	if is_dead:
		return
	is_dead = true
	attack_hitbox.deactivate()  # NEW (combat)
	hurtbox.enabled = false
	player_died.emit()
	_end_flash_step()
	velocity = Vector2.ZERO
	anim.flip_h = false
	anim.play("dying_animation")


func _on_animation_finished() -> void:
	if anim.animation.begins_with("attack_"):
		is_attacking = false
		attack_hitbox.deactivate()  # NEW (combat)


# ==== NEW (combat) ==================================================================

# Components are created in code so player.tscn needs no edits. If you add nodes called
# HealthComponent, Hurtbox or AttackHitbox in the editor, those are used instead.
func _ensure_combat_nodes() -> void:
	health = get_node_or_null("HealthComponent") as HealthComponent
	if health == null:
		health = HealthComponent.new()
		health.name = "HealthComponent"
		health.max_health = max_health
		add_child(health)
	hurtbox = get_node_or_null("Hurtbox") as Hurtbox
	if hurtbox == null:
		hurtbox = Hurtbox.new()
		hurtbox.name = "Hurtbox"
		hurtbox.collision_layer = 2  # Player layer; enemy hitboxes look for it
		hurtbox.collision_mask = 0
		hurtbox.position = Vector2(0.0, 2.0)
		hurtbox.add_child(_make_circle(6.0))
		add_child(hurtbox)
	attack_hitbox = get_node_or_null("AttackHitbox") as Hitbox
	if attack_hitbox == null:
		attack_hitbox = Hitbox.new()
		attack_hitbox.name = "AttackHitbox"
		attack_hitbox.collision_layer = 0
		attack_hitbox.collision_mask = 4  # layer 3: enemy hurtboxes
		attack_hitbox.add_child(_make_circle(attack_radius))
		add_child(attack_hitbox)
	attack_hitbox.damage = attack_damage
	attack_hitbox.knockback = attack_knockback
	health.died.connect(die)
	hurtbox.hit_received.connect(_on_hit_received)


func _make_circle(radius: float) -> CollisionShape2D:
	var shape := CircleShape2D.new()
	shape.radius = radius
	var node := CollisionShape2D.new()
	node.shape = shape
	return node


# The swing only hurts during the middle of the attack animation (frames 34%-67%),
# so the hit lands when the blade visibly passes through the target.
func _on_anim_frame_changed() -> void:
	if not anim.animation.begins_with("attack_"):
		return
	var count: int = anim.sprite_frames.get_frame_count(anim.animation)
	var first: int = int(floor(count * 0.34))
	var last: int = int(ceil(count * 0.67))
	if anim.frame >= first and anim.frame <= last:
		attack_hitbox.position = facing_vector * attack_reach + Vector2(0.0, 2.0)
		attack_hitbox.damage = attack_damage
		attack_hitbox.activate()
	else:
		attack_hitbox.deactivate()


func _on_hit_received(damage: float, source_position: Vector2, knockback: float, _stun_time: float) -> void:
	if is_dead or is_invulnerable or _hurt_invuln_left > 0.0:
		return  # Flash Step i-frames and the post-hit grace window both dodge the hit
	var final_damage: float = maxf(1.0, damage - armor_defense)
	_hurt_invuln_left = hurt_invulnerable_time
	var away: Vector2 = (global_position - source_position).normalized()
	_knockback = (away if away != Vector2.ZERO else -facing_vector) * knockback
	FloatingText.spawn_number(self, global_position + Vector2(0.0, -18.0), str(int(round(final_damage))), Color(1.0, 0.45, 0.4))
	health.take_damage(final_damage, source_position)
	# A lower, longer grunt on the killing blow (health is already dead after take_damage).
	AudioManager.play_sfx(&"player_hurt", 0.0, 0.75 if health.is_dead else 1.0)


# Counts the grace window down, fades the knockback and blinks Rowan while he is protected.
func _update_hurt_state(delta: float) -> void:
	_hurt_invuln_left = maxf(_hurt_invuln_left - delta, 0.0)
	_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)
	if not is_dodging:  # Flash Step owns the tint while it runs
		var blink: bool = _hurt_invuln_left > 0.0 and int(_hurt_invuln_left * 20.0) % 2 == 0
		anim.modulate = Color(1.0, 0.6, 0.6, 0.55) if blink else Color.WHITE


func _use_potion() -> void:
	if is_dead or potion_count <= 0 or health.current_health >= health.max_health:
		return
	potion_count -= 1
	var gained: float = health.heal(potion_heal)
	AudioManager.play_sfx(&"potion_drink")
	FloatingText.spawn_number(self, global_position + Vector2(0.0, -18.0), "+%d" % int(gained), Color(0.55, 1.0, 0.65))
	potions_changed.emit(potion_count)


# Back on their feet with full health (mission retry, test arena reset).
func revive() -> void:
	is_dead = false
	is_attacking = false
	_knockback = Vector2.ZERO
	_hurt_invuln_left = 1.0
	health.reset()
	hurtbox.enabled = true
	anim.speed_scale = 1.0
	anim.modulate = Color.WHITE
	_play_idle()
