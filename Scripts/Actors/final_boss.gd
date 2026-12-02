class_name FinalBoss
extends Enemy
## The Level 8 final boss (Jarl Rimeheart). Normal Enemy behaviour (chase, telegraphed swipe)
## plus a ground STOMP every few seconds: he stops, the sprite tints while the stomp animation
## winds up, then a ring around him damages everything close. Rolling through it (i-frames) or
## stepping out of the ring avoids it. The stomp reuses the base chase hook (_process_chase),
## the same way BanditCaptain's charge does, so hurt/death/knockback stay in enemy.gd.

const STOMP_INTERVAL: float = 7.0
const STOMP_DAMAGE: float = 34.0
const STOMP_RADIUS: float = 46.0
const STOMP_TRIGGER_RANGE: float = 70.0  # only stomps when the player is this close
const STOMP_HIT_TIME: float = 0.6        # seconds into the animation when the ground is hit
const STOMP_ACTIVE_TIME: float = 0.25
const STOMP_TOTAL_TIME: float = 1.1
const DEATH_FADE: float = 0.9

var _stomping: bool = false
var _stomp_time: float = 0.0
var _stomp_hit_done: bool = false
var _stomp_cooldown: float = STOMP_INTERVAL
var _normal_shape: Shape2D
var _stomp_shape: CircleShape2D


func _ready() -> void:
	super._ready()
	_normal_shape = _hitbox_shape.shape
	_stomp_shape = CircleShape2D.new()
	_stomp_shape.radius = STOMP_RADIUS


func _physics_process(delta: float) -> void:
	if state == State.CHASE and not _stomping:
		_stomp_cooldown = maxf(_stomp_cooldown - delta, 0.0)
	# A hit that staggers him (HURT) or death cancels the stomp cleanly.
	if _stomping and state != State.CHASE:
		_end_stomp()
	super._physics_process(delta)


func _process_chase() -> Vector2:
	if _stomping:
		_update_stomp(get_physics_process_delta_time())
		return Vector2.ZERO
	if _stomp_cooldown <= 0.0 and _target_alive():
		var to_target: Vector2 = _target.global_position - global_position
		if to_target.length() <= STOMP_TRIGGER_RANGE:
			_begin_stomp(to_target)
			return Vector2.ZERO
	return super._process_chase()


func _begin_stomp(to_target: Vector2) -> void:
	_stomping = true
	_stomp_time = 0.0
	_stomp_hit_done = false
	_face(to_target)
	_anim.speed_scale = 1.0
	_anim.play("stomp_" + facing)
	_anim.modulate = Color(1.3, 0.8, 0.75)  # telegraph tint
	AudioManager.play_sfx(&"skeleton_attack", 0.0, 0.6)  # a low warning growl


func _update_stomp(delta: float) -> void:
	_stomp_time += delta
	if not _stomp_hit_done and _stomp_time >= STOMP_HIT_TIME:
		_stomp_hit_done = true
		_anim.modulate = Color.WHITE
		_hitbox_shape.shape = _stomp_shape
		_hitbox.damage = STOMP_DAMAGE * damage_mult
		_hitbox.position = Vector2(0.0, 4.0)
		_hitbox.activate()
		ShockwaveRing.spawn(get_parent(), global_position + Vector2(0.0, 6.0), STOMP_RADIUS)
		AudioManager.play_sfx(&"hit_armor", 3.0, 0.5)
	elif _stomp_hit_done and _hitbox.active and _stomp_time >= STOMP_HIT_TIME + STOMP_ACTIVE_TIME:
		_hitbox.deactivate()
	if _stomp_time >= STOMP_TOTAL_TIME:
		_end_stomp()
		_play("idle")


func _end_stomp() -> void:
	if not _stomping:
		return
	_stomping = false
	_stomp_cooldown = STOMP_INTERVAL
	_hitbox.deactivate()
	_hitbox_shape.shape = _normal_shape
	_hitbox.damage = scaled_damage()  # back to the normal swipe damage
	_anim.speed_scale = 1.0
	_anim.modulate = Color.WHITE


func _on_died() -> void:
	_end_stomp()
	super._on_died()
	# The sheet has no death animation, so he keels over with a tween instead.
	var tween: Tween = create_tween()
	tween.tween_property(_anim, "modulate", Color(1.6, 0.5, 0.5), 0.3)
	tween.tween_property(_anim, "modulate:a", 0.0, DEATH_FADE)
	tween.parallel().tween_property(_anim, "scale", _anim.scale * Vector2(1.0, 0.6), DEATH_FADE)
	tween.tween_callback(queue_free)
