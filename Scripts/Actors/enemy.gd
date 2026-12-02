class_name Enemy
extends CharacterBody2D
## One script drives every enemy; EnemyStats (a data resource) supplies the numbers and art.
## A small state machine keeps behaviour predictable and fair: every attack is telegraphed.
##   DORMANT -> CHASE -> WINDUP -> STRIKE -> RECOVERY -> CHASE ...   (HURT can interrupt, DEAD is final)

signal died(enemy: Enemy, xp: int, gold: int)

enum State { DORMANT, CHASE, WINDUP, STRIKE, RECOVERY, HURT, DEAD }

const KNOCKBACK_DECAY: float = 900.0
const ENGAGE_MARGIN: float = 8.0   # start winding up a little before the swing could connect

# Which sound plays for which moment, per enemy id (EnemyStats.id). Keys: aggro (woken by an
# ambush), windup (telegraph), strike (the swing lands), impact (it is hit), death.
# Enemies not listed here (bandits, captain, warlord, Corvin) use HUMANOID_SOUNDS.
const SOUND_PROFILES: Dictionary[StringName, Dictionary] = {
	&"goblin_raider": {"aggro": &"goblin_aggro", "windup": &"goblin_attack", "impact": &"hit_flesh", "death": &"goblin_death"},
	# No yelp in the pack and Enemy_death sounds human, so a wolf dies with a long, low growl.
	&"forest_wolf": {"aggro": &"wolf_growl", "windup": &"wolf_growl", "impact": &"hit_flesh", "death": &"wolf_growl", "death_pitch": 0.7},
	# The skeleton's moan plays when it starts rising (see SkeletonWarrior.activate), not here.
	&"skeleton_warrior": {"windup": &"skeleton_attack", "impact": &"hit_armor", "death": &"skeleton_death"},
	&"frost_golem": {"windup": &"skeleton_attack", "strike": &"hit_armor", "impact": &"hit_armor", "death": &"skeleton_death", "death_pitch": 0.6},
}
const HUMANOID_SOUNDS: Dictionary = {"strike": &"sword_swing", "impact": &"hit_flesh", "death": &"player_hurt", "death_pitch": 0.8}

@export var stats: EnemyStats
@export var start_active: bool = true  # ambush zones turn this off and call activate() later

@onready var _anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _hitbox: Hitbox = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D

var state: State = State.DORMANT
var facing: String = "down"

var _target: Node2D
var _state_time: float = 0.0
var _state_duration: float = 0.0
var _cooldown_left: float = 0.0
var _attack_dir: Vector2 = Vector2.DOWN
var _knockback: Vector2 = Vector2.ZERO
var _health_bar: EnemyHealthBar
var _side_view: bool = false  # one right-facing strip for every direction; flip_h shows "left"
# Per-instance difficulty (set by apply_difficulty). EnemyStats is a shared resource, so it must
# never be edited at runtime: the multipliers live here instead.
var damage_mult: float = 1.0
var _speed_mult: float = 1.0


func _ready() -> void:
	if stats == null:
		push_error("Enemy '%s' has no EnemyStats assigned." % name)
		set_physics_process(false)
		return
	_anim.sprite_frames = EnemyAnimations.build(stats)
	_side_view = stats.art_layout == &"skeleton"
	if _side_view:
		_anim.offset = Vector2(0.0, -9.0)  # feet at the body circle; cell is 64x37, feet on the bottom
	_health.max_health = stats.max_health
	_health.reset()
	_hitbox.damage = stats.damage
	_hitbox.knockback = stats.knockback_force
	_health.damaged.connect(_on_damaged)
	_health.died.connect(_on_died)
	_hurtbox.hit_received.connect(_on_hit_received)
	_anim.animation_finished.connect(_on_animation_finished)
	_anim.frame_changed.connect(_on_frame_changed)

	_health_bar = EnemyHealthBar.new()
	_health_bar.position = Vector2(0.0, -stats.health_bar_offset)
	add_child(_health_bar)

	add_to_group("enemies")  # the player's auto-aim and the skills look this group up
	if start_active:
		_set_state(State.CHASE)
		_play("idle")
	else:
		visible = false
		_hurtbox.enabled = false
		_set_state(State.DORMANT)


# Called down from the level (through its AmbushZone) before the fight starts. Safe after _ready:
# it re-applies the values _ready copied from EnemyStats.
func apply_difficulty(health_mult: float, new_damage_mult: float, speed_mult: float) -> void:
	if stats == null:
		return
	damage_mult = new_damage_mult
	_speed_mult = speed_mult
	_health.max_health = stats.max_health * health_mult
	_health.reset()
	_hitbox.damage = scaled_damage()


# The normal swing damage after difficulty scaling (BanditCaptain also uses it after a charge).
func scaled_damage() -> float:
	return stats.damage * damage_mult


# Called by an ambush zone (or by hand) to wake a dormant enemy.
func activate() -> void:
	if state != State.DORMANT:
		return
	visible = true
	_hurtbox.enabled = true
	_play_sound(&"aggro")
	_set_state(State.CHASE)


func _physics_process(delta: float) -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_state_time += delta
	_find_target()

	var move: Vector2 = Vector2.ZERO
	match state:
		State.CHASE:
			move = _process_chase()
		State.WINDUP:
			# Backstop: if the animation ever stalls, the strike still happens on time.
			if _state_time >= stats.windup_time + 0.15:
				_set_state(State.STRIKE)
		State.STRIKE:
			if _state_time >= 0.4:
				_set_state(State.RECOVERY)
		State.HURT:
			if _state_time >= _state_duration:
				_set_state(State.CHASE)
	_knockback = _knockback.move_toward(Vector2.ZERO, KNOCKBACK_DECAY * delta)
	velocity = move + _knockback
	move_and_slide()


func _find_target() -> void:
	if _target == null or not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as Node2D


func _target_alive() -> bool:
	return _target != null and not bool(_target.get("is_dead"))


func _process_chase() -> Vector2:
	if not _target_alive():
		_play("idle")
		return Vector2.ZERO
	var to_target: Vector2 = _target.global_position - global_position
	_face(to_target)
	var engage: float = stats.attack_range + ENGAGE_MARGIN
	if to_target.length() > engage:
		_play("run")
		return to_target.normalized() * stats.move_speed * _speed_mult
	_play("idle")
	if _cooldown_left <= 0.0:
		_attack_dir = to_target.normalized()  # locked now, so a well-timed dodge avoids the swing
		_set_state(State.WINDUP)
	return Vector2.ZERO


func _set_state(new_state: State) -> void:
	if state == State.STRIKE:
		_hitbox.deactivate()
	state = new_state
	_state_time = 0.0
	match new_state:
		State.WINDUP:
			_face(_attack_dir)
			# Attack sheet frames before strike_first_frame are the anticipation, so stretch them over windup_time.
			var base_fps: float = _anim.sprite_frames.get_animation_speed("attack_" + facing)
			_anim.speed_scale = (float(stats.strike_first_frame) / stats.windup_time) / base_fps
			_anim.play("attack_" + facing)
			_anim.modulate = Color(1.25, 0.85, 0.8)  # telegraph tint
			_play_sound(&"windup")  # the audible warning matters as much as the tint for dodging
		State.STRIKE:
			_anim.speed_scale = 1.0
			_anim.modulate = Color.WHITE
			_hitbox.position = _attack_dir * stats.attack_range + Vector2(0.0, 2.0)
			_hitbox.activate()
			_play_sound(&"strike")
		State.RECOVERY:
			_anim.speed_scale = 1.0
		State.CHASE:
			_anim.speed_scale = 1.0
			_anim.modulate = Color.WHITE
		State.HURT:
			_anim.speed_scale = 1.0
			_anim.modulate = Color.WHITE
			_play("hurt")


func _on_frame_changed() -> void:
	if not _anim.animation.begins_with("attack_"):
		return
	if state == State.WINDUP and _anim.frame >= stats.strike_first_frame:
		_set_state(State.STRIKE)
	elif state == State.STRIKE and _anim.frame > stats.strike_last_frame:
		_set_state(State.RECOVERY)


func _on_animation_finished() -> void:
	var finished: String = _anim.animation
	if finished.begins_with("attack_") and state in [State.RECOVERY, State.STRIKE, State.WINDUP]:
		_cooldown_left = stats.cooldown
		_set_state(State.CHASE)
	elif finished.begins_with("death_"):
		var tween: Tween = create_tween()
		tween.tween_property(self, "modulate:a", 0.0, 0.5).set_delay(0.6)
		tween.tween_callback(queue_free)


# ---- taking damage -------------------------------------------------------------------

# Public so skills and anything else can hurt an enemy directly.
func take_damage(amount: float, source_position: Vector2 = Vector2.ZERO) -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	_health.take_damage(amount, source_position)


# Shield Bash and similar: interrupts a wind-up and holds the enemy still.
func stun(seconds: float) -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	_state_duration = seconds
	_set_state(State.HURT)


func _on_hit_received(damage: float, source_position: Vector2, knockback: float, stun_time: float) -> void:
	if state == State.DEAD or state == State.DORMANT:
		return
	var away: Vector2 = (global_position - source_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.DOWN
	_knockback = away * knockback
	take_damage(damage, source_position)
	if stun_time > 0.0:
		stun(stun_time)


func _on_damaged(amount: float, _source_position: Vector2) -> void:
	_health_bar.show_ratio(_health.ratio())
	_play_sound(&"impact")
	FloatingText.spawn_number(self, global_position + Vector2(0.0, -16.0), str(int(round(amount))), Color(1.0, 0.95, 0.7))
	_flash()
	# A swing in progress cannot be interrupted by a normal hit ("super armor"), which keeps
	# attacks readable; a Shield Bash stun does interrupt (see stun()).
	if state != State.STRIKE and state != State.DEAD and _health.current_health > 0.0:
		_state_duration = stats.hurt_time
		_set_state(State.HURT)


func _on_died() -> void:
	_set_state(State.DEAD)
	remove_from_group("enemies")
	_hitbox.deactivate()
	_hurtbox.enabled = false
	_body_shape.set_deferred("disabled", true)
	velocity = Vector2.ZERO
	_play_sound(&"death")
	var gold: int = randi_range(stats.gold_min, stats.gold_max)
	FloatingText.spawn(self, global_position + Vector2(0.0, -26.0), "+%d XP" % stats.xp_reward, Color(0.6, 0.9, 1.0))
	_play("death")
	died.emit(self, stats.xp_reward, gold)


func _flash() -> void:
	_anim.modulate = Color(2.5, 2.5, 2.5)
	var tween: Tween = create_tween()
	tween.tween_property(_anim, "modulate", Color.WHITE, 0.12)


# ---- animation helpers ---------------------------------------------------------------

func _face(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return
	if absf(direction.x) > absf(direction.y):
		facing = "right" if direction.x > 0.0 else "left"
	else:
		facing = "down" if direction.y > 0.0 else "up"
	if _side_view and (facing == "left" or facing == "right"):
		_anim.flip_h = facing == "left"


func _play(action: String) -> void:
	var anim_name: String = "%s_%s" % [action, facing]
	if _anim.animation != anim_name or not _anim.is_playing():
		_anim.play(anim_name)


# ---- sound helper --------------------------------------------------------------------

func _play_sound(moment: StringName) -> void:
	if stats == null:
		return
	var profile: Dictionary = SOUND_PROFILES.get(stats.id, HUMANOID_SOUNDS)
	var sound: StringName = profile.get(moment, &"")
	if sound == &"":
		return
	var pitch: float = float(profile.get("death_pitch", 1.0)) if moment == &"death" else 1.0
	AudioManager.play_sfx(sound, 0.0, pitch)
